# 復古遊戲 `.PAK` 容器與定長文字解碼

更新：2026-08-27。來源案例：Rich2 專案受版控的格式規格、解析器與真實資料測試。適用：同副檔名多種實際格式、word 位移表、RLE 定長文字、非破壞性回填。

## 副檔名不是格式

`.PAK` 常只是「封包」的產品慣例名。解析前先以檔頭、算術不變量與 consumer 分族，不把第一個成功的 parser 套到所有 `.PAK`。分類記錄輸入雜湊、樣本集合與反例，「某副檔名多數如此」不升格成 magic。Rich2 至少兩族：

1. `0xFD` 開頭的 7-byte 容器，payload 再帶 16 個 little-endian word 位移。
2. 無外層檔頭、從檔案位移 0 起算的 32-bit little-endian 位移目錄圖片封包。

## A 族：`0xFD` 容器與 word 區段表

經多檔交叉驗證的外層形狀：

```text
offset 0      byte       0xFD
offset 1..2   uint16 LE  kind／分類欄位；語意未知時保留 raw
offset 3..4   uint16 LE  0
offset 5..6   uint16 LE  payload byte length
offset 7..    bytes      payload
```

硬判準是 `file_size == 7 + declared_payload_length`。不用熵猜是否壓縮，也不因 kind 值不同拆成不同 magic。

payload 常從 16 個 `uint16 LE` 位移開始，單位是 **word**，byte offset 等於 `value * 2`。解析：

- 讀取單調遞增、非零且不超過 payload 長度的有效前綴。
- 第一項通常等於表尾，但不寫死。不同內容可在表後留 padding。
- 表列區段起點。末一有效值小於 payload 長度時，把 payload length 補作終界。
- 非遞增或越界後的槽可能是製作工具遺留的 stale bytes，不清零、不自動修復。

這四條要用多個真實檔案驗證。只在「末項剛好等於長度」的樣本上測試，會安靜地漏掉末段資料。

## B 族：32-bit 位移目錄圖片封包

無外層 magic：

```text
dir[0]       uint32 LE   目錄 byte 長度，同時是第一筆資料起點
dir[1..n]    uint32 LE   各筆資料起點
dir[n+1]     uint32 LE   最後一筆終點／檔案長度
unused slots             可能補 0
```

槽數候選為 `dir[0] / 4`，第 i 筆範圍是 `[dir[i], dir[i+1])`。驗證至少包含：

- `dir[0]` 可被 4 整除，且容納要求的項目數加哨兵。
- 每一對起訖嚴格遞增、位於目錄之後且不超過檔案。
- 每筆內層解碼後長度等於預期 `width * height`。
- 用 atlas／contact sheet 人眼確認，不以「長度正確」冒充畫面正確。

多餘的零槽只標預留／未知，不憑槽數宣稱有被刪除的內容。

## RLE 與定長文字

Rich2 類型的內層 RLE 以 run header 的最高位分流：

```text
header & 0x80 != 0   literal run，長度 = (header & 0x7F) + 1
header & 0x80 == 0   repeat run，長度 = header + 1，下一 byte 為重複值
```

文字區段先有 `uint16 LE run_count`，解壓後是固定 20-byte 記錄陣列。每筆內容以 `0x0D` 結束，之後空白補滿。恰好填滿 20 bytes 的記錄可以沒有 terminator。

最危險的誤讀是把 literal run header 當字串長度前綴：未壓縮短句上每筆都看似成立，遇到 repeat run 才錯位，仍可能輸出可讀文字。驗收同時要求：

- 解壓總長是 record size 的整數倍。
- 多個獨立檔案得到一致的 record count／stride。
- run_count 與完整輸入消耗吻合。
- 已知索引能對上原程式 consumer、畫面與另一獨立資產。
- 編回後重新解碼，uncompressed records 逐 byte 相同。

文字中的 `@N`、`~N`、`#N` 類序列可能是動畫／版面腳本，不是可翻譯標點。沿原程式 consumer 證實後才命名。翻譯保留順序、值域、byte parity 與欄寬。

## 非破壞性回填

改寫目標區段，不重建整份容器：

1. 保存外層未知 kind、表尾 stale bytes、padding 與非目標區段原文。
2. 只替換目標區段，必要時補到 word-aligned 偶數長度。
3. 只調整有效前綴中位於目標區段之後的位移。
4. 更新 payload length。
5. 驗證非目標 byte 區域不變、重載成功、文字／像素解碼內容符合預期。

原壓縮器與 remake encoder 可能產生不同但等價的 RLE。除非目標是 byte-identical 壓縮流，round-trip 判準是解壓內容一致與非目標 bytes 不變，不是整檔雜湊相同。

## 停止線

- 外層欄位語意未知但 parser 不依賴它時，保留 raw，不深挖命名。
- decoder 通過全樣本長度、完整消耗、跨檔錨點、視覺檢查與回填重載後收線。
- 新的玩家功能依賴未知控制碼、未用槽或 kind 欄位時，才重開窄 RE 任務。
- 專案特定索引、角色文字、圖像內容與原始 bytes 留在專案證據，不複製進共用知識庫。
