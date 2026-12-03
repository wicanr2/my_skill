# Microsoft BASIC 16-bit runtime／compiler helper 辨識

更新：2026-08-27。適用：DOS 老遊戲的未具名函式盤點、玩法缺口排除與 remake 收尾。

## 適用範圍

- 編譯後的 Microsoft QuickBASIC／BASIC PDS 類 16-bit MZ 程式。
- 檔案含 `R6000`、`run-time error` 或 Microsoft C 函式序言時，不直接改判為 C 程式。BASIC runtime 本身可能以 Microsoft C 建置，會連入 C runtime 字串與 helper。
- 先用 BASIC 專屬正對照確認工具鏈：`Redo from start`、`Random-number seed (-32768 to 32767)`、`Error NN occurred in module ... at address ...`。字串命中只算候選，再用 SUB 進入／離開序、陣列 helper、執行期錯誤格式或兩個同工具鏈程式的共用 bytes 交叉確認。

## 四種程式碼

1. BASIC 主程式與 SUB：產品規則通常在這裡。
2. BASIC compiler runtime：陣列、字串、浮點、檔案、錯誤、frame 與 stack guard。
3. 連入的裝置／圖形／壓縮 helper：可能是組語或 C，仍直接影響玩家體驗。
4. 未使用 library code、錯誤函式邊界與真正死碼。

「位於 executable 尾端」「大量 caller」「C 式序言」「IDA 名稱是 `sub_`」都不能把第 3 類批次歸入第 2 類。先查 module identity、I/O ports、interrupt、far-pointer table、字串簽章、正常玩家 caller 與 side effect。

## BASIC SUB 的高價值正對照

一個已由產品 binary 全庫配對驗證的常見形狀：

```text
<word descriptor>
mov cx, local_bytes
mov bx, runtime_slots
call far runtime_enter
...
call far runtime_leave
retf parameter_bytes
```

- `CX` 是 local bytes，不把小常數猜成參數數量。
- 參數 word 數由 `retf N / 2` 判斷。
- enter／leave caller 數接近一比一是模組身分的強證據，但要抽查 enter 真的配置、清零並串接 frame，leave 真的解除同一 frame。
- 陣列索引 helper 通常讀 descriptor 的維度、lower／upper bound 與 stride。高頻只是導航線索，逐指令 consumer 才是身分證據。

## Stack guard：不套錯編譯器名稱

Microsoft BASIC runtime 可在共用 frame helper 內計算 prospective SP：

```text
mov ax,sp
sub ax,cx
jb  failure
sub ax,reserve
jb  failure
cmp ax,[stack_lower_limit]
jb  failure
```

這是 stack limit／overflow guard，不是逐頁 page-touch probe。確認時記錄：

- 需求量來自哪個暫存器或參數。
- 固定 reserve。
- stack lower limit 的原始 DGROUP 位址與寫入端。
- failure branch 的錯誤碼／訊息 consumer。
- 至少三個 caller 的 frame 配置時機。

failure consumer 尚未串起時，可確認「prospective SP bound check」的機器行為，但具名為「Microsoft BASIC stack overflow handler」最多是強推論。不套 Watcom `push N; call wrapper; retn 4`，也不套 Borland `@__StackCheck$q4Word` 的 `SI=SP-AX-reserve; retf／runtime error` 名稱。

`mov si,sp`、`mov ax,sp` 或 `sub sp,N` 的單點命中沒有分類力，一般 frame、暫存資料搬移與 interrupt wrapper 都可能含同樣 opcode。先讀完整函式及失敗臂。

## 跨 binary 共用 bytes 的證據上限

同一工具鏈的兩個獨立產品模組若有長段逐 byte 相同，可劃 runtime 候選區。避免：

- 只用 8–16 bytes 的常見序言。
- 忽略 relocation word 造成的假不相同。
- 把共同裝置驅動當 compiler runtime。
- 把沒命中的 runtime 當產品碼。

做法：relocation-aware 正規化，最小連續 window 32 bytes，合併後再以獨立證據抽查每類區段。共同 bytes 只證「共用 library／模組」，不單獨證「對玩家體驗無關」。

## 函式台帳

欄位：輸入（檔名、SHA-256、工具版本、位址空間）、定位（原始 IDA 名稱、linear address、segment:offset、size、bytes SHA）、入口（direct callers、far-pointer／callback／interrupt／overlay entry）、行為（callees、global／port／interrupt side effect、failure consumer）、分類、證據等級與來源。分類值與決策順序見 `knowledge-base/re-methodology/compiler-runtime-helper-triage.md`，`callers=0` 的前置排除見 `knowledge-base/re-methodology/borland-turbo-pascal-runtime-patterns.md`。

RNG、浮點捨入、字串比較、I/O、錯誤與 stack failure 即使屬 compiler runtime，仍可能形成玩家可見契約。

## 停止線

證實 helper 沒有產品 global side effect，且現代 remake runtime 已提供等價安全契約後，可從玩法 unknown 佇列排除，不逐支移植。遊戲規則依賴其 RNG、浮點、字串、錯誤或 I/O 細節時，只重開該 consumer 的窄切片，不盤完整套 RTL。
