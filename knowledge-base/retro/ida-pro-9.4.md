# IDA Pro 9.4：本機環境與 16-bit DOS 逆向實務

現行能力以 `~/ida_94_official/knowledge-base/ida-94-tools.md` 為準。本檔只保留 16-bit DOS 實務入口。

## 本機環境（`[HARD]` 記住這三行）

```
現行專案：~/ida_94_official
一般 headless：ida-pro-9.4-idapython:locked-v1
歷史 checkpoint：ida-pro-9.4-idapython:py312-v1（只作 archive 災難恢復）
```

不需要 docker compose。專案裡一律包成 `tools/ida.sh`：

```bash
docker run --rm --network none --memory 4g --cpus 2 --pids-limit 256 \
  --log-opt max-size=10m --log-opt max-file=3 -u "$(id -u):$(id -g)" \
  -v "$WORK:/work" -v "$ROOT/tools:/work/tools:ro" -w /work \
  ida-pro-9.4-idapython:locked-v1 idat -A -B WAR.EXE          # 產 .i64 + .asm
```

- `idat` 是 headless，`ida` 是 GUI。`-A` 自動模式，`-B` 批次產出。
- 鎖版 Dockerfile、Ubuntu snapshot、apt versions、hashed wheelhouse 在 `~/ida_94_official/docker/locked/` 與 `docker/locks/`。不得用舊未鎖 Dockerfile 重建現行 image。`idapyswitch` 必須以最終 UID 執行。

## 註記規則

IDA 內可建立導覽別名或型別，但必須另外保留原始函式名、位址、operand、bytes 與位址對照。導覽名稱不當證據。每項語意都帶推論等級與來源。

## 能力矩陣

| 能力 | 狀態 |
|---|---|
| IDAPython（`-S/work/tools/x.py`） | 可用。`locked-v1` 已通過 JSON 與 `.i64` 探針 |
| IDC 腳本（`-S/work/tools/x.idc`） | 可用，任何 image，當退路 |
| Hex-Rays decompiler | 不可用，16-bit real mode 本來就不支援 |
| 產 `.asm` / `.i64` | 可用 |

## IDAPython

優先寫 IDAPython，不寫 IDC。`~/cht/civ1/tools/ida/` 有三十幾支 `export_*.py` 可抄形狀。

### 靜默失敗

IDAPython 在壞 image 上沒有錯誤訊息、stdout、stderr、輸出檔，rc=1（`ida-pro-9.4-ver3:latest` 實測），與「腳本寫錯」「路徑打錯」無法區分。下「IDAPython 在這個環境不能用」的結論前，先換一顆 image 做正對照。

兩個獨立根因，要分開修：

1. 基底 image 沒有 `libpython3.12.so`（Ubuntu 24.04 的套件名是 `libpython3.12t64`），IDAPython 載不起來。某些基底的 `ida.reg` 還留著主機 Python 3.14 的絕對路徑，指向不存在的 uv 目錄。
2. `idapyswitch` 把選定的 interpreter 寫進 `$HOME/.idapro`，必須以最終執行身分跑。用 root 跑寫進 `/root/.idapro`，之後 `-u 1000:1000` 讀不到，退回同一種靜默失敗。只修根因一，症狀與沒修一樣。

修好的 Dockerfile，`idapyswitch` 那一步必須在 `USER` 之後：

```dockerfile
ARG BASE_IMAGE=<你的 IDA 9.4 基底 image>
FROM ${BASE_IMAGE}
USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends libpython3.12t64 \
    && rm -rf /var/lib/apt/lists/*
RUN install -d -m 0755 -o 1000 -g 1000 /home/ubuntu/.idapro
USER 1000:1000
ENV HOME=/home/ubuntu
RUN /opt/ida-pro-9.4/idapyswitch --force-path \
        /usr/lib/x86_64-linux-gnu/libpython3.12.so.1.0
WORKDIR /work
```

換 image、換機器、換專案都先跑三十秒驗證：一支只做「數函式、寫 JSON」的探針，確認輸出檔存在且欄位對。

### headless 輸出不進 stdout

- `print` 與 `Message()` 在 `idat -A` 底下看不到（IDC 與 IDAPython 都一樣）。腳本一律把結果寫檔，收工前驗檔案存在、非空、schema 對、輸入檔 SHA-256 對。
- exit code 不能當證據：同一種「沒有輸出」的失敗，在不同 image 上分別回 rc=0 與 rc=1。唯一可信的訊號是輸出檔。

IDAPython 骨架，`ida_pro.qexit(0)` 不能省，否則 headless 會掛住：

```python
import json, sys, idautils, ida_auto, ida_pro
ida_auto.auto_wait()                       # 等自動分析跑完，等同 IDC 的 Wait()
with open(sys.argv[1], "w") as f:          # -S"script.py /work/out.json" 的參數
    json.dump({"funcs": len(list(idautils.Functions()))}, f)
ida_pro.qexit(0)
```

## 查資料庫，不 grep `.asm`

`.asm` 是攤平的文字，沒有交叉參考圖。只 grep `.asm` 只能從呼叫端參數順序反推，是間接證據，會推錯（大時代的故事：`word_64944` 被推成「第二方的代表單位」而整條退回。IDA xref 一次問出 `mul word_64944` 出現 14 次、乘的是將領記錄大小 0x21，它是單位 ID）。

```python
import idautils, idc, ida_funcs, ida_name
ea = ida_name.get_name_ea(idc.BADADDR, "word_64944")
for x in idautils.DataRefsTo(ea):          # 只要位址
    print(hex(x), idc.GetDisasm(x), ida_funcs.get_func_name(x))
for xref in idautils.XrefsTo(ea):          # 要讀寫型別，看 xref.type（對 ida_xref 具名常數，不寫死數字）
    print(hex(xref.frm), xref.type, xref.iscode)
```

IDC 的 `XrefType()`：2 = 寫（dr_W），1 = 取址（dr_O），其餘 = 讀。IDC 腳本要 `Wait()` 等自動分析。

### 讀寫判定不自己猜指令語意

| 寫法 | 錯在哪 |
|---|---|
| `strstr(d, "mov " + name + ",")` | IDA 助憶碼後面補的是多個空格，`mov     word_64944, dx` 漏掉 |
| `print_operand(x, 0) == name` | `push` 的第 0 個運算元是來源不是目的，30 個 `push` 全被判成寫 |
| `XrefType()` | 正確，IDA 建庫時已標好 |

先找 API，再考慮自己算。

### 間接寫入抓不到

xref 只涵蓋直接參考。Turbo Pascal／Borland C 常見的 `ptr = &x` 接 `es:[di] = v` 不會出現在 xref。症狀是「讀 74 處、寫 1 處」。寫入數異常少時，先看「取位址」那幾筆，間接寫入從那裡開始。

## 腳本崩掉或連續執行會弄壞 `.i64`（2026-08-02）

坑 1 只發生在 IDC，坑 2 與連續執行對 IDC 與 IDAPython 都成立。

- **IDC 少了 `#include <idc.idc>` 會安靜地 exit 1**：沒有錯誤訊息、沒有輸出檔、stderr 無字。這與「`print` 不進 stdout」不同，那個是 exit 0 沒輸出。看到 exit 1，先檢查 include。
- **崩掉那次會把 `.i64` 留在不可開啟的狀態**，之後任何針對該 `.i64` 的指令都回：

  ```
  Failed to initialize IDA as library (error code 4)
  Check ida.log!
  ```

  這訊息讀起來像授權失效或 image 壞掉，`idat --version` 也會回同族訊息（error code 2）。實際上 `ida.log` 根本不存在，`find / -name ida.log` 找不到。
- **對同一 `.i64` 連續快速開關也會弄壞它**，同樣回 error code 4。for 迴圈 dump 19 個位址約第 5 次開始失敗；不同腳本接連執行也會（`find_dsref` 接 `imm_range`）。對同一 `.i64` 的任何連續執行都當成風險。
- 修法：寫一支一次處理多個目標的腳本（`dump_many.py`，參數 `0x10303:0x18 0x105B4:0x18 …`），把 N 次執行縮成 1 次。也避開每次 `idat` 啟動的固定成本。

判斷是 `.i64` 壞還是環境壞（30 秒）：拿另一個 `.i64` 跑同一支已知可用的腳本。

```sh
tools/ida.sh raw idat -A "-S/work/tools/ida_xref.idc <某符號>" GRTE.EXE.i64
```

- 別的 `.i64` 正常：那個 `.i64` 壞了，刪掉重跑 `analyze`（幾分鐘）。
- 全部都壞：才懷疑 image 或授權。

## 16-bit：線性位址不出現在 `.asm` 文字（2026-08-02）

`byte_6EFAA` 這種符號名來自 IDA 資料庫的線性位址，反組譯文字顯示的是 `segment:offset`。整份 `WAR.EXE.asm`（375 KB 執行檔、1098 函式）沒有任何 5 位十六進位常數：

```sh
grep -oP '\b6[0-9A-F]{4}h\b' WAR.EXE.asm     # 永遠 0 筆
```

零命中與「真的沒人碰」無法區分。查法本身要先做正對照。

- 對整段範圍逐 byte 呼叫 `get_first_dref_to`／`get_next_dref_to`（專案 `tools/ida_range_xref.idc`）。1,416 個位址跑幾秒，掃二十萬條指令的立即數則跑 45 分鐘還沒輸出。
- `ida_xref.idc` 只能查一個具名符號。結構化記憶體通常只有起點有名字，中間的 `base + i*stride + col` 被標成對某個無名位址的參考，查基址查不到。

### 掃立即數：xref 圖看不到的另一半

xref 圖只涵蓋 IDA 認得出來的參考。把位址當純數字算的程式碼（`mov ax, 6EFAAh`，或位址拆成兩次加法）不在圖上，症狀是「這塊記憶體只有存檔讀寫碰過」，通常不是真的。

- 補法：掃全部指令的運算元數值，落在指定範圍就報出（專案 `tools/ida_range_refs.idc`，輸出帶「+偏移」欄判斷是否真的落在結構裡）。
- 慢，要跑幾分鐘。立即數與位址同值也會中，靠偏移欄過濾。

## Turbo Pascal／Borland C 辨識

- Pascal 呼叫慣例：參數由左至右壓棧，被呼叫者清棧（`retn N`），參數順序與 C 直覺相反。
- 巢狀程序：`push bp` 接 `call sub_X`，被呼叫者用 `ss:[di+4]`、`ss:[di+6]` 取回外層的參數。只有一個 `arg_0` 卻在裡面 `ss:[di+n]` 亂取，是巢狀程序，`arg_0` 是外層的 bp。
- 48-bit Real 常數：三個 push（AX／BX／DX）。byte0 = 指數，bytes1-5 = 尾數（低位先、隱含最高位）。值 = `±(mantissa|1<<39)/2^39 × 2^(exp−0x81)`。寄存器形式 AL=exp, AH=m[0], BL=m[1], BH=m[2], DL=m[3], DH=m[4]。
- 相鄰兩個 word 各被 `cmp` 一次是一個 32-bit 比較，不是兩個獨立欄位。
- Graph unit 的呼叫（`PUTIMAGE`／`SETRGBPALETTE`）IDA 會直接認出名字。

## Borland／Turbo Pascal overlay（`.OVR`）

raw overlay 直接載入 IDA 只得到 0–1 個函式（沒有 MZ header、沒有 entry point），症狀與「這個檔案沒有程式碼」相同。entry point 全在 resident 的 `CD 3F` five-byte stub 裡，必須自己種。格式、建庫流程、Borland 除錯符號的接法與六個會產生「自洽但錯」結論的坑，見 `knowledge-base/retro/borland-tpov-overlay-re.md`。

## PKLITE

IDA 9.4 對部分 PKLITE 執行檔會自動解開（實測 `GRT.EXE`／`GRTE.EXE` 可以，`SDFA.EXE` 不行）。解出 0 函式 0 字串是沒解開的徵兆。未打包的檔案直接進 IDA，通常是最大的那個，從它開始最省事。

## headless 批次的靜默陷阱

跑 IDAPython 批次流程時，下列事都不報錯，只讓結果悄悄變錯：

1. **`ida_pro.qexit()` 不儲存資料庫**。`add_func`／改名／加註解只活在那次執行的記憶體。要留下必須顯式 `ida_loader.save_database(ida_loader.get_path(ida_loader.PATH_TYPE_IDB), 0)`。
2. **輸出路徑落在掛載點外被丟棄**。容器裡 `/work/../out/x.json` 是 `/out`，不存在，寫入無聲失敗，目標檔時間戳不動。收工前驗檔案存在、非空、時間戳有更新。
3. **把 `x.bin.i64` 當輸入交給 `idat`，會從 `x.bin` 重新載入並覆蓋資料庫**，先前 seed 的函式全沒。在既有資料庫上做純讀取匯出，就只跑匯出腳本，不帶 loader 參數（`-p8086 -b0` 這類）。
4. **不同腳本產生的 JSON 欄位不一樣**。A 腳本改用 B 腳本重產，下游 join 的鍵可能消失（模組名從 `overlay-25` 變成 `overlay-25.bin`），統計數字安靜地掉一半。分母與判讀分開產生再 join 時，join 失敗只表現成「數字變了」。每次動到匯出流程，拿動之前的計數逐項對照。

### `add_func` 對完好的 prologue 也會失敗

位址已是 code、不屬於任何函式、開頭是 `55 89 e5 83 ec xx`，`ida_funcs.add_func(ea)` 仍可能回 false，因為 IDA 決定不了函式結尾（自動分析沒走到該區域）。先求邊界再建：

```python
bounds = ida_funcs.func_t(ea)
if ida_funcs.find_func_bounds(bounds, ida_funcs.FIND_FUNC_DEFINE) == ida_funcs.FIND_FUNC_OK:
    ida_funcs.add_func(ea, bounds.end_ea)
else:
    ida_funcs.add_func(ea, 下一個已知邊界)
```

IDA 9.4 的 API 位置：`create_insn` 在 `ida_ua`，不在 `ida_bytes`；列舉函式用 `idautils.Functions()`，`idc.Functions` 已不存在。

## 工作紀律

- 每份筆記標「輸入檔 + SHA-256 + IDA 位址」。位址一律寫 IDA database 的 linear address，引用 Ghidra 位址時明講是哪一套。
- `.i64`、`.asm`、解包後的 binary 全部 gitignore。
- 讀任何 `sub_XXXXX` 前先查函式索引（掃 `docs/**/*.md` 抽出所有 `sub_[0-9A-F]+`；大時代的故事：`tools/gen_func_index.py` 產生 `docs/re/00-function-index.md`），避免重讀已解過的函式。
- 不用 `grep -v` 過濾組合語言。濾掉 `mov di, ax`／`add di, ax`／`shl di, 1` 這類看似樣板的行，濾掉的正是索引計算，會把 `旗標[f(x)] = 1` 讀成 `旗標[0] = 1`。要短就用 `sed -n` 取行段。
- 「唯一」「只有一處」沒有全檔掃描佐證就不寫（憑印象寫的「唯一」實際有 6 處）。

## 授權與邊界

- 只做靜態分析、格式保存與互通性研究。不協助破解 DRM、繞過授權、修改付費驗證。
- 例外：老遊戲保存（使用者裁定 2026-09-17）。已停產、發行商不再販售或支援的老遊戲，為了保存、可遊玩性或中文化，可以分析並處理防拷（手冊查表、磁片鑰匙、密碼輸入等），條件：
  - 對象是使用者自備的原版，不取得或散布他人的副本。
  - 優先在執行層處理（模擬器／轉譯層攔截判定、提供查表輔助），不散布改過的原版執行檔，也不散布原版素材。
  - 能照原版流程作答的，保留原版流程，略過只是額外選項。
  - 判定邏輯的位址與證據照常寫進 RE 文件，與其他遊戲邏輯同等對待。
- 例外不涵蓋：仍在販售或有線上驗證的軟體、反作弊、序號產生器、授權伺服器模擬，以及任何非老遊戲的商業軟體。
- license 只唯讀掛載，不出現在 log、截圖或報告裡。
- 不在 container 內執行老遊戲，IDA 只讀檔案。
- 不把 `/home`、SSH agent 或整個 host filesystem 掛進 container。
- 不清理共用主機上別人的 docker 資源，禁止任何 prune 與 rmi。
