# Borland Turbo C++ 16-bit DOS runtime helper patterns

更新：2026-08-27。適用：已由檔內字串、FLIRT 或多組 codegen idiom 確認為 Borland Turbo C++ 16-bit 家族後，分流算術、huge pointer 與 near／far 轉接 helper。

## 使用停止線

- 先確認 compiler family。不套用到僅因年代相近的 Microsoft C、Watcom、Turbo Pascal 或純組語模組。
- 輸入雜湊、完整 callee bytes、至少三個 caller 與成功／失敗 consumer 的通用要求見 `knowledge-base/re-methodology/compiler-runtime-helper-triage.md`。
- 本頁的 mnemonic 形狀是候選 pattern，不是可跨 binary 改名的 byte signature。位址、寄存器分配與內部 entry 隨版本、模型與最佳化改變。
- 證實 helper 只屬 RTL 且沒有玩家狀態 side effect 後停止，不在 remake 逐行移植。繼續追 caller 的 operand 寬度、符號與結果 consumer。

## 工具鏈正對照

- 高價值證據：連續內嵌的 `Turbo C++ - Copyright 1990 Borland Intl.` 類字串、啟動 ABI、多組互相一致的 helper。
- `1990` 只證明 RTL 年份，不單獨證明精確產品版本。
- IDA 檔頭的 compiler guess 與直接字串衝突時，以 binary 直接證據為準。

16-bit large-model 常見形狀：

- far 函數 `push bp; mov bp,sp`，第一參數在 `[bp+6]`。
- near 函數第一參數在 `[bp+4]`。
- `retf N`／`retn N` 的 `N` 是 callee 清除的參數 bytes，不是 local size。
- 大量 far call 是記憶體模型訊號，不是 compiler 版本訊號。

## 32-bit 算術 helper

| 類型 | 候選形狀 | 升格條件或注意 |
|---|---|---|
| 乘法 | 兩個 32-bit 數拆成 16-bit halves，多次 `mul`，交叉項加入高 word，回傳低 32 bit | 三個 caller 確認輸入寄存器配對與回傳 pair，才標 `u32_mul_low` |
| 除法／餘數 | 多個小 entry 先把 mode 設成 0–3，共用一個 32 次 shift／rotate／subtract 主體 | mode bit 0 常選 signed／unsigned 前處理，bit 1 常選 quotient／remainder；除數為零分支可通往 RTL divide-error consumer，要追到實際錯誤處理才定案；IDA 可能只建出部分 entry，落在函數間的 wrapper 不是 dead code |
| 位移 | 以 `count < 16`／`count >= 16` 分流 | 左移：低 word 高位移入高 word；算術右移：高 word 用 `sar`，大位移保留符號；邏輯右移：高 word 用 `shr`，大位移清零新高 word |

caller 的 call 收攝為單一 typed operation，仍保留原始位址與 signedness 證據，不用「大數運算」取代寬度。

## huge pointer helper

正規化核心：

```text
segment += offset >> 4
offset  &= 0x000f
```

32-bit 偏移跨過 64 KiB 時，segment 以 `0x1000` 為單位增減。常見家族：

- 正規化後比較兩個 far／huge pointer。
- pointer 加／減 32-bit 偏移，結果由寄存器 pair 回傳。
- 對記憶體中 `{offset, segment}` 四個 bytes 原地加減偏移。

這些形狀只證明指標算術，不證明資料型別。型別要從 loader write、caller 的基址來源與後續 consumer 另行證明。

## near-to-far 轉接與 IDA 邊界陷阱

候選片段：

```asm
pop  reg
push cs
push reg
; fall through into a far helper body
```

它把 near return address 擴成 far return frame。IDA 可能把它分成獨立函式並報 stack-analysis failure。驗證步驟：

1. 保留 wrapper 與直落 callee 的連續 bytes。
2. 追一個 near caller 進入前後的 SP 淨變化。
3. 追一個直接 far caller 到同一主體。
4. 兩邊回傳寄存器與 side effect 一致後，附加「near-to-far bridge」語意。不重畫函數邊界或改名取代原始定位證據。

## 負對照與重開條件

下列不因與 RTL 相鄰就併入 compiler helper：

- DOS interrupt／callback 安裝與還原。
- VGA、PIT、PIC、DMA、Sound Blaster、AdLib 或其他驅動模組。
- LZEXE 解包 stub、overlay entry、far-pointer dispatch table。
- 顯示、音效、壓縮、圖形搬移與自製資產工具。

新 binary 的 helper 若 calling convention 不同、改變遊戲全域狀態，或失敗臂通往玩家可見行為，立即重開分類，不沿用本頁的 RTL 結論。
