# 證據與逆向工作流程

## 證據階梯

| 等級 | 可接受的依據 | 用詞 |
|---|---|---|
| Proven | 指令／資料位址加 consumer、byte diff、原版實跑 | 「是」「已驗證」 |
| Strong inference | 獨立的 schema、數值、consumer 互相吻合 | `strong inference` |
| Hypothesis | 只有一類證據的合理 pattern | 「可能」「候選」 |
| Unknown | 證據矛盾或缺乏 | `unknown` |

舊筆記寫「verified」不能升級斷言，重驗它引用的證據。

## binary 入口流程

1. 對 executable 取雜湊並解析 header，判斷是 native executable、overlay、bytecode 或 loader。
2. 匯出 strings、functions、disassembly、relocations 與反編譯輸出。
3. 以獨特的 UI 字串、magic constant、表基底、interrupt、檔名與存檔 offset 作為子系統的錨點。
4. 同時追 caller 與 consumer，把函式邊界與資料流寫進同一份研究筆記。
5. 高影響結論用第二個反組譯器或直接 byte 解碼交叉驗證。

MZ real mode 用推導，不預設：

```text
file_offset = (segment - analysis_load_base) * 16 + offset + header_paragraphs * 16
```

用至少三個已知字串從 raw binary 讀回，驗證公式。

## 位址與控制流檢查

下列情形不信任反編譯輸出：

- 輸出行數遠超函式 bytes；
- unreachable-block 警告很多；
- indirect jump 沒有還原出 case；
- switch 後面有 code gap；
- far-call 的 segment 與 loader base 不同；
- 宣稱的 call site 在 raw 指令中找不到；
- 函式跨越不合理的遠距位址範圍，或某 block 跳回更早的函式本體。Watcom 可能把 tail／cold chunk 放得很遠，IDA 也可能合併或誤判歸屬，處理步驟見 `toolchain-and-runtime-fingerprints.md`。

jump-table 的 word 直接解碼。Ghidra 只列 references 不會修復 decompiler p-code，要寫 `JumpTable` override。沒有 16-bit Hex-Rays 時，IDA 仍可能是更強的 code-discovery oracle。

自動 offset 掃描在 base＋stride＋index 與玩家可見 consumer 閉合前維持 `candidate`。相同的 `+offset` 出現在無關結構不是證據，先重建 memory operand 的暫存器來源。

## 未知資料欄位

逐 record：

1. 命名前先保留 raw 欄位。
2. dump 全部值與分布。
3. 比較跨表同名或同 sprite 的 records。
4. 追 loader 寫入 runtime 結構的位置。
5. 追每個有意義的 consumer：公式、分支、顯示字串、存檔寫入。
6. 證據穩定後才改名，parser、測試、文件與 runtime 接線一併更新。

已解出但沒複製進 remake runtime 的欄位，仍是實作 bug。

## 動態實驗

優先用邊界注入，不用長輸入腳本：

- 寫入 counter 的 `limit-1` 與 `limit`，再做一個動作；
- 把 encounter countdown 設為 1；
- 複製存檔並只改一個欄位；
- 固定 RNG seed 與狀態；
- 擷取前後的 bytes、畫面與 log。

用相鄰值區分 off-by-one。原版資料保持不變，從副本或可寫 overlay 執行。

## 研究結案

研究筆記含下列項目才能結案：問題與先前的歧義、工具／版本與輸入雜湊、確切位址／offset 證據、行為解釋、remake 對應、驗證方法、剩餘不確定性。結案後搜尋整個 repository 的過期宣稱，更新 worklist 這個單一真相來源。
