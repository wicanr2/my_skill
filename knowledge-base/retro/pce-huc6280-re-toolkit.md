# PC Engine / HuC6280 逆向工具箱

實測來源：`~/cht/nectaris`（PC Engine《Nectaris》remake，2026-08）。以下是可搬到其他 PCE 專案的方法與工具形狀，不含該專案的 ROM 資料或遊戲專屬結論。

## 位址模型

HuC6280 有 8 個 MPR（`MPR0–MPR7`），CPU 看得到 64 KB logical 空間，分成 8 個 8 KB page。每個 page 對應哪個 ROM bank 由 MPR 決定，執行中會變。

- 同一個 CPU logical 位址，在不同時刻對到不同 ROM file offset。任何「位址」都要連 MPR 快照一起記，否則是廢資料。
- `MPR0=$FF` 時 logical `$0000–$1FFF` 是 I/O（VDC `$0000-$0003`、VCE `$0400-$07FF`），不是 ROM。`STA $0003` 不是寫記憶體。
- zero-page operand 不是 `$0000-$00FF`。direct page 有 backing base（實測專案是 `$2000`，要自己取得證據），`LDA $64` 讀的是 `$2064`。不然整條 data flow 會接到錯的位址。
- file offset = `bank * 0x2000 + (logical & 0x1FFF)`，bank 從當下 MPR 取。
- HuCard 的 bank 號可能有洞。384 KB 的卡對到 `$00`–`$1F` 加 `$40`–`$4F`，`bank × 0x2000` 對前 32 個正確，對後 16 個靜靜指到界外，或落在別的資料上反組譯出自洽但完全錯的程式碼。一律走換算函式，反組譯前先確認卡的 bank 佈局。

## 反組譯：不用 IDA 的 `m6502`

IDA stock `m6502` 沒有 HuC6280 專有指令（`TAM`/`TMA`/`TII`/`TDD`/`TIN`/`TIA`/`TAI`/`ST0`/`ST1`/`ST2`），指令邊界會切錯，也不懂 MPR。它只剩「保存 file offset 錨點」的價值。

自己寫 256-entry decoder，opcode 表從固定版本的模擬器原始碼轉錄並記 commit 與 SHA-256：

- Mesen2 `Core/PCE/PceCpu.cpp`：完整 opcode / address-mode 矩陣。
- Mednafen `src/pce_fast/huc6280_ops.inc`：特殊指令行為交叉驗證。

注意：
- block transfer（`TII`/`TDD`/`TIN`/`TIA`/`TAI`）是 7 bytes：opcode + src + dst + len。漏掉它，線性反組譯從那裡開始整段錯位。它是 memset/memcpy 的實作，追資料初始化要認得。
- Mesen 把 `JSR` 的 address mode 標成 `None`（它自己抓 operand），照抄表格會讓所有 `JSR` 反查失效。

### region 而不是全域 mapper

decoder 不猜 mapper。定義 region：`{ROM file offset, CPU logical start, length, MPR 快照, entry seeds, mapping status}`，遞迴只在 region 內追。以下一律保留 unresolved，不寫成「不存在」：direct target 落在 region 外、`JMP (addr)` 間接、`TAM` 改了當前 page、mirror 只有強推論。

## 「這個 byte pattern 是不是指令」的裁決

反查某個 RAM 位址的 writer 時會掃到一堆 operand 命中，可能落在資料區：

| 裁決 | 方法 | 等級 |
|---|---|---|
| CFG 可達 | 在某 region 的 bounded recursive 可達集內 | 已證實（限該 region 與 seeds） |
| linear sweep 對齊 | 從 region 起點線性解碼落在同一邊界 | 強推論 |
| 對齊投票 | 從前方 N 個起點各線性解碼，多數收斂到同一邊界 | 強推論 |
| 未映射 | file offset 不在任何 region | 未知，只標 bank 候選 |

對齊投票對 65xx 特別有效（指令長度 1–3 bytes，會自我同步）：解得越乾淨、控制流越完整（有 `RTS`/`BRA` 收束）越可信。解碼突然變得不合理，通常是後面接了資料表，不是錯位，這是判斷函式在哪結束的訊號。

## 靜態反查與動態 watchpoint 互補

- 靜態 operand 掃描列得出所有 absolute / direct-page 定址的 writer，結構上列不出指標間接的 writer（`STA ($64),Y` 的目的位址執行期才成立）。
- write watchpoint 列得出實際執行的 writer，只涵蓋這次 route 走過的碼。
- 任一方單獨的「沒找到」都不構成「不存在」。順序：先靜態掃（便宜、離線、可重跑）把候選收斂到個位數，再用 watchpoint 裁決未映射的 bank 與指標間接的部分。
- zero-page 位址不適合靜態反查。1-byte operand 誤命中率極高（實測一個 direct-page 位址掃出 953 個候選），直接上動態。

## Mesen2 headless：可腳本化的動態 oracle

固定 `2.1.1`，Docker + Xvfb。`--testRunner --timeout=N --doNotSaveSettings --debug.scriptWindow.allowIoOsAccess=true script.lua rom.pce`。它執行 Lua 前會檢查 `settings.json`，所以要先跑一次 GUI 產生 private HOME 的設定。

Lua API（2.1.1 實測）：

```lua
emu.callbackType            -- exec, read, write
emu.memType.pceMemory       -- CPU 匯流排，watchpoint 用這個
emu.addMemoryCallback(fn, emu.callbackType.write, lo, hi, emu.cpuType.pce, emu.memType.pceMemory)
emu.read(addr, emu.memType.pceMemory, false)   -- 唯讀取樣
emu.getState()              -- cpu.pc, memoryManager.mpr[0..7], vdc.*
emu.setInput({run=true, i=false, ...}, 0)      -- 送控制器輸入，不必動遊戲記憶體
```

probe 的三個設計要點：

1. 命中時一併取樣 direct-page backing 值。只記 PC 只知道「誰寫的」，把指標、索引、長度一起讀出才知道寫去哪、寫多長、從哪來。
2. per-site 上限加另計 skipped。每幀輪詢的 writer 幾秒內塞滿事件配額，罕見的 writer 永遠看不到。site key 要含 context 值，否則同一個 PC 用不同指標執行會被當成同一個 site 濾掉。被略過的筆數要另外計數並寫進輸出，否則「沒記到」會被讀者當成「沒發生」。
3. 能力清單先寫出來。callback 註冊失敗也把 `emu.memType` / `emu.callbackType` 的鍵列進輸出，這樣「這次沒成功」不會被寫成「模擬器不支援」。

`cpu.pc` 是寫入完成後的 PC，回推指令起點要減掉該指令長度。

`JMP (addr)` 的完整 target 表靜態幾乎不可能定界。對該 PC 設 exec callback，配合 context 取樣讀出指標值，列出實際走過的 target，同樣只涵蓋走過的 route。

## Mednafen 的定位

`1.29` 的 `pce` module 做畫面／state oracle（F5 state 可抽 `VDC/VRAM`、`SAT`、`MAIN/BaseRAM`、`CPU/MPR`）與 trace log。Mesen2 做可腳本化的 callback。兩者 frame schedule 不同，做 A/B 要先固定同一 state 的 raw equality，不能因為都到達同一畫面就當成等價。

## 常見的錯誤結論形狀

- 檔案大小能整除某個數就宣稱圖形格式已知。整除只證明 layout「可能」。
- 把 CPU logical 當 ROM file offset，數值剛好相同時最危險。
- 用 decompiler 或自訂函式名當事實。banked code 的 decompiler 會安靜地編造控制流。

## 工具形狀

| 工具 | 職責 |
|---|---|
| `huc6280_disassembler.py` | 256 opcode decoder + region-aware bounded CFG + xref + unresolved |
| `scan_ram_xrefs.py` | 以 CPU logical 位址反查全 ROM producer/consumer，對齊裁決 |
| `mesen2_pce_write_watch_probe.lua` | write/exec watchpoint + context 取樣 + per-site 上限 |
| `mesen2_pce_headless_probe.sh` | 固定 timeout、private HOME、per-script output 收集、產物 hash |
| `rebuild_*_disassembly_kb.py` | 固定 ROM identity、region/anchor 驗證、語意索引合併、私人 bundle |

語意索引（region / anchor / mechanism coverage）版控，反組譯 listing 與 bundle 不版控，因為含大量原版 raw bytes。每個 anchor 存 `file_offset + cpu_logical + MPR + raw_bytes + mnemonic + 語意註記 + 證據等級 + 出處`，重建時用 ROM 驗證 raw bytes 與 decode 結果，不符就 fail-closed。

## 相關

- `knowledge-base/retro/pce-graphics-vram-re.md`：圖形、BAT、色盤，從 VRAM 反推回 ROM。
- `knowledge-base/retro/ida-pro-9.4.md`：IDA 本機環境，PCE 用它只為 file offset 錨點。
- `rules/62-static-provenance-trace.md`：先靜態反追再談動態。
- `rules/65-verify-against-reference-not-internal-signals.md`：測試綠不等於對齊原版。
