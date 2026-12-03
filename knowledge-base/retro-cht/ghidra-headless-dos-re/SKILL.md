---
name: ghidra-headless-dos-re
description: 用 docker 化的 Ghidra headless 反組譯 16 位元 DOS（MZ real mode）老遊戲執行檔的流程、位址換算、跳表 override 修復，以及 decompiler 何時不可信。觸發：「反組譯 DOS 遊戲/老 exe」「Ghidra headless」「16-bit real mode 反組譯」「segment:offset 對不回檔案位移」「analyzeHeadless 跑不起來」「Ghidra 12.x post-script 失敗」「switch 被反編譯成亂碼」「函式反編譯行數暴增」「程式碼區域沒被發現」「MZ 檔載入 Ghidra」。
---

# Ghidra Headless 反組譯 16 位元 DOS 執行檔

來源：Demon's Winter（SSI 1989）引擎逆向，2026-07 實測。適用任何 MS-DOS MZ real mode 執行檔。配 `rules/62`、`retro-game-remake`（反編當 oracle，不照抄）使用。

Ghidra 對 16 位元 real mode 的自動分析會靜默失敗並編造控制流，要用 §3 的修法才可用。它作交叉驗證，主要資料庫是 IDA。

## 1. docker

- `eclipse-temurin:21-jdk-jammy` 加下載 Ghidra release。版本號寫死在 Dockerfile 才可重現。實測 Ghidra 12.1.2 可用。
- 跑分析加 `--user $(id -u):$(id -g)`，否則產出檔屬 root。

Ghidra 12.x 的 API 陷阱：

| 症狀 | 真因 | 解法 |
|---|---|---|
| `.py` post-script 失敗，報 `PyGhidraScriptProvider` | 內建 Jython 被移除 | post-script 改用 Java，零額外相依 |
| `DefinedDataIterator.definedStrings()` 不存在 | API 已改 | `javap` 反查 jar 的當前簽章；正確用法 `byDataInstance(program, Data::hasStringValue)` |

不憑記憶寫 Ghidra script，先 `javap` 或翻該版本的 jar 確認簽章。

## 2. segment:offset 與檔案位移換算

這步錯了會全盤皆錯。

**陷阱一：MZ header 的 CS:IP 不是 Ghidra 的位址。** header 的 entry `CS:IP` 是連結時期相對值，Ghidra 載入時套自己的基準段（實測 `0x1000`）。header 寫 `2037:0009`，Ghidra 裡是 `3037:0009`。反組譯 `entry` 函式，用它的立即值與 SS relocation 落點與 header 值互相印證。

```
file_offset = (segment − load_base_seg) × 16 + offset + hdrpara × 16
```

- `load_base_seg`：Ghidra 的載入基準段，實測 `0x1000`，要自己驗證。
- `hdrpara`：MZ header offset 8 的 uint16，×16 是 header 大小，即 code 在檔案中的起始位移。

```python
import struct
d = open(BIN, 'rb').read()
lastpage, pages, relocs, hdrpara = struct.unpack('<HHHH', d[2:10])
ip, cs = struct.unpack('<HH', d[20:24])
image_size = (pages - 1) * 512 + (lastpage or 512)
# image_size == len(d) 表示無 overlay；小於檔案大小表示有 overlay，要另外處理
```

驗證公式（必做）：挑 3–4 個已知明碼字串，從 `strings.csv` 取 `segment:offset`，套公式算檔案位移，回原始 binary 比對內容。全部吻合才往下走。

```python
off = (seg - 0x1000) * 16 + ofs + hdrpara * 16
assert d[off:off+len(s)] == s
```

**陷阱二：`CALLF` 立即數未重定位。** `disassembly.asm` 裡 `CALLF` 的立即數 segment 是連結期原始值，要 `+0x1000` 才是 Ghidra 顯示的 segment（`CALLF 15be:0263` 指向 `FUN_25be_0263`）。不拿 `CALLF` 目標直接比對 `functions.csv`。near jump／call 顯示的 segment 只是當前段別名。

## 3. 跳表 override：修好 switch 反編譯

1980 年代編譯器的 switch：

```asm
CMP AX,0xf                     ; 邊界檢查
JNC default
XCHG AX,BX                     ; 1-byte 省空間指令，打斷 Ghidra 的資料流追蹤
SHL BX,0x1
JMP word ptr CS:[BX + 0x258f]  ; 跳表在 CS 段內，與程式碼交錯
```

跳表在程式碼段、`XCHG` 打斷資料流、real mode segment 歧義，三者合起來超出 Ghidra 自動分析。後果：

- 跳表後的 case body 落在未處理的間隙，不屬於任何函式，`disassembly.asm` 也不列出。
- decompiler 不報錯，憑殘缺資訊編造看似合理的控制流。

先用 Python 從 binary 讀出跳表，不靠 Ghidra：

```python
base = (SEG - 0x1000) * 16 + HDRPARA * 16
tbl  = base + TABLE_OFFSET
entries = struct.unpack_from(f'<{N}H', d, tbl)   # 同段內 offset，little-endian
```

表合理的判準：項數與 `CMP AX,n` 的 n 吻合，目標都在該段合理的程式碼範圍，多個 case 共用同一目標（default 分支）是正常佈局。

**光加 reference 沒用，要 writeOverride。** 只加 reference 會「看起來成功」：

```java
instr.addOperandReference(0, target, RefType.COMPUTED_JUMP, SourceType.USER_DEFINED);
// disassembly 層級與函式邊界會正確擴大，但 C 輸出幾乎沒變
```

decompiler 走自己的 p-code 層級分析，不看 listing 上的 reference。必須另寫它會讀的覆寫：

```java
import ghidra.program.model.pcode.JumpTable;
new JumpTable(branchAddr, destList, true, 0).writeOverride(function);
```

官方範例：`Ghidra/Features/Decompiler/ghidra_scripts/SwitchOverride.java`（GUI「Override indirect jump destinations」的實作）。

流程：

1. 跳表區域標成 word array（`createData`），避免被當程式碼反組譯。
2. 對間接 `JMP` 依 case 順序加 `COMPUTED_JUMP`／`USER_DEFINED` reference。
3. 觸發 disassembly，讓 code discovery 走進間隙。
4. 重建函式本體（`CreateFunctionCmd`）。
5. `JumpTable.writeOverride()`，沒這步前面全白做。

單一函式實測：反編譯行數 6557 降到 333，unreachable 警告 59 降到 1，憑空捏造的函式呼叫消失，switch／case 結構還原，全檔函式總數 353 增為 361。

## 4. decompiler 何時不可信

來源專案因此造成過三次錯誤斷言，每次都被標成「已驗證」。代表案例：選單 case 0xa 被判為攻擊，讀原始跳表才知 0xa 是檢視、攻擊是 case 5。

- 含跳表的 switch 一律回原始指令讀，跳表用 Python 從 binary 解出。
- 反編譯輸出行數遠大於宣告的 byte 數（1827 bytes 膨脹成 6557 行），或帶大量 `Removing unreachable block` 警告，視為不可信。
- 間隙區用 `objdump -D -b binary -m i386 -Maddr16,data16` 對原始位元組硬解。
- 「某 case 呼叫某函式」這類斷言，搜 `CALLF` 位元組樣式核實（曾發現該 call 全檔只有 2 個命中，都在別處）。
- 「已驗證」標籤本身要存疑，特別是只以反編譯 C 為依據的結論。

## 5. 字串錨定 SOP

1. 從 `strings.csv` 挑語意明確、只可能出現在目標功能裡的字串。
2. 找引用它的函式。
3. 反編譯該函式，通常落在目標子系統中段，再往上下游擴散。

- 實測：一個施法選單的提示字串，一步命中語意完整的施法選單邏輯。
- 沒有專屬字串的功能（RNG、命中計算）用線索常數，做法見 `knowledge-base/retro-cht/retro-game-remake/references/01-decompile-oracle.md`。
- 字串的物理位置洩漏用途：編譯器通常把同一段程式碼用到的字串排在一起。某個 `XXX%d.DAT` 格式字串原被當角色範本檔，但它在 binary 裡緊鄰一段道具敘述文字，據此判定是道具資料。成本是一次 grep 加前後文檢視。

## 6. 自動分析覆蓋夠不夠

- 看函式在 segment 上的分布：大型 segment（通常是遊戲主邏輯）佔函式數絕大多數才算健康。函式集中在幾個小 segment，可能只分析到 runtime。
- decompile 錯誤位址：跳表資料位元組被誤當程式碼位址是正常噪音。位址落在檔案範圍外（如中斷向量表參照）合法，但要確認不是分析走偏。
- 函式邊界判定有輕微非決定性，同一 binary 重跑有幾個函式差異（實測 348–353），不算分析失敗。

## 7. 協調多 agent

- agent 還在跑時量到的中間產物不當結論（export 函式數反覆變動 50、360、120 是迭代暫態）。
- `git add` 指名檔案，不加目錄，否則掃進別人仍在編輯的檔案。
- 協調者對每個 agent 的結論獨立複核一條證據鏈（重讀指令、重算位址）。配 `rules/45`。

## 8. 其他 real mode 工具（2026-07 調查）

| 工具 | 16-bit real mode | 備註 |
|---|---|---|
| Ghidra | 可用，需 §3 跳表 override | 目前最實用 |
| Reko | 支援 MZ relocation 與跳表還原 | 失敗時明確拋例外，不靜默捏造；GPL-2.0，活躍維護 |
| RetDec | 官方只列 32/64-bit | |
| Snowman | 已封存，平坦記憶體假設是架構性的 | |
| dcc（Cifuentes 1994） | 專為 DOS 而生 | 最活躍的 fork 自承多處有 bug |
| radare2／rizin | 反組譯可以，decompiler 不重建控制流 | `rz-ghidra` 只包 Ghidra 的 P-code，無額外價值 |
| IDA Free | 無法自動化：`-B` 批次與 `-S` 腳本被移除，無 IDAPython | 只剩 GUI（實測 9.4） |
| IDA Pro | 程式碼發現與跳表較強；Hex-Rays 對 16-bit x86 沒有 decompiler | 見 `knowledge-base/retro/ida-pro-9.4.md` |

交叉驗證：Reko 獨立找出 373 個函式，與 Ghidra 的 353 個在 11 個主要 segment 中有 10 個吻合（校正基準段後）。兩者都找不到同一個藏在跳表後的函式，那類缺口只能靠外部提供跳表知識（§3）。

## 產出物

`functions.csv`（函式清單）、`strings.csv`（字串錨定索引，最常用）、`disassembly.asm`（逐指令）、`decompiled_all.c`（行為 oracle，先讀 §4 判斷可信度）。反編譯結果只當「原版怎麼算」的真值來源，不照抄成引擎程式碼。

## 對接

`rules/62-static-provenance-trace`、`rules/64-re-screenshot-oracle`（靜態追不動時的第三條路）、`rules/65-verify-against-reference-not-internal-signals`、`retro-game-remake`、`rules/45`（逐函式分析可派工，環境建置與位址公式驗證留給協調者）。
