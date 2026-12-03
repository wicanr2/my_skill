# Watcom DOS stack runtime pattern

## 使用時機

逆向 Watcom 32-bit DOS 程式時，數百個互不相關函式在序言附近出現 `push immediate; call same_target`，先檢查是否為 stack runtime，不列入遊戲事件／AI／renderer 原語。

## 三種機制必須分開

- stack limit／overflow check：計算預期 ESP，與 stack lower limit 比較，失敗時退出。
- page-touch stack probe：以 page size 迴圈逐頁讀寫 stack。
- stack grow／allocator：真正切換／擴張 stack 或呼叫 extender API。

不憑 caller pattern 混稱「stack probe」，必須讀 callee bytes 及失敗 consumer。

## 常見 wrapper pattern

```asm
caller:
    push required_stack_bytes
    call stack_check_wrapper
    push saved_registers...
    sub  esp, local_bytes

wrapper:
    xchg eax,[esp+arg_0]
    call stack_limit_check
    mov  eax,[esp+arg_0]
    retn 4
```

wrapper 以參數槽暫存並復原 EAX，對 caller stack 淨效果為零。傳入常數是編譯器估算的最大 stack demand，可能含保存暫存器、locals 與 outgoing-call 需求，不一定等於後方 `sub esp,N`，不用來推導 local structure 大小。

## 判讀步驟

1. 確認 target 極短、caller 跨越多個無關子系統、call 位於函式入口附近。
2. 直接讀 target 指令，找 prospective ESP、stack bound、SS selector、page-touch loop 或 stack-grow API。
3. 沿失敗臂找 `Stack Overflow`、exit code、exception 或 extender consumer。
4. 抽查至少三個不同 stack-demand 的 caller，確認 frame 在 call 後才配置。
5. 保留原始位址／名稱／bytes，另附 runtime 語意與推論等級，不破壞性改名。
6. 分類後可從玩家功能 unknown 佇列排除所有相同 prologue call，仍須解析 caller 後續真正的 frame allocation 與產品 callee。

## Distant tail chunk／冷區塊 pattern

Watcom 最佳化器可能把罕見分支、switch case、錯誤路徑或共同尾端放到離函式本體很遠的位址，再以跨區塊 jump 返回。通用流程（保留 raw 位址與 bytes、追 predecessor／successor、register provenance、固定匯出契約、候選與升格規則）見 `reverse-engineer-retro-game-remake/references/toolchain-and-runtime-fingerprints.md` 的 "Watcom distant tails and false ownership"。本頁補充：

- 區塊歸屬（控制流是否足以證明 tail 屬於某產品函式）與欄位語意（incoming register state 是否足以證明 `[base+index+offset]` 是目標欄位）是兩個互不替代的問題。
- 只看到 tail 跳回主體時，欄位解讀最高 `strong inference`。base／stride／index 任一環節缺失，維持 `candidate`。
- 警訊：反編譯函式跨越數十萬 bytes、視窗中位址突然跳遠、tail 直接跳回早得多的函式位址、最近符號屬完全無關模組、operand offset 看似正確但附近沒有 record base producer。
- 此 pattern 不只適用 stack runtime。辨識 compiler helper 後，處理 caller 的產品控制流時同樣適用。

### MOO2 導覽案例（不可當通用簽章）

MOO2 固定研究版本中，`Remove_Non_Detected_Ships_ @ 0x5D953` 的 IDA chunk 包含 `0xF4D5E`，該處比較 `[eax+ebx+0x8BB]` 後可跳回 `0x5DC77`。線性位置落在另一個外部符號範圍內，證明「最近符號不等於 owner」。incoming register provenance 閉合前，`+0x8BB` 的玩法語意不靠位移名稱升格。專案雜湊、完整 bytes 與最終證據等級留在 MOO2 專案文件。

## 停止線

remake 使用 Go、Rust 或現代 C++ runtime 時，stack check 本體通常不需移植。證實它沒有遊戲 global side effect 後，分類為 compiler runtime 即停止，不逐一重解每個 caller 的同一 call。callee 有額外 side effect、call 位於函式中段或不同 binary pattern 不符時，重新開啟窄分析。

## 已知案例

FD2 固定版 `0x36CD7→0x36CEA→0x36D07` 是 stack limit／overflow check，不是逐頁 page-touch probe：比較 `ESP-required_stack_bytes` 與 process stack lower limit，SS selector 符合且越界時輸出 `Stack Overflow!` 並以 code 1 退出。專案證據以 FD2 自身雜湊、IDA 位址與受版控直接指令為準，本頁只保存可重用方法。
