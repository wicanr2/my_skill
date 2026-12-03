# 專案術語與模組慣例

## CONTEXT.md

- 每個 repo 根目錄放 `CONTEXT.md`：正式術語加一行定義。格式：`Term — definition. _Avoid_: forbidden synonyms`。
- 命名與寫文件優先用其中的詞。新概念先進 `CONTEXT.md` 再用。
- 重大設計決策寫 `docs/adr/NNNN-decision.md`，不寫在 `CONTEXT.md`。
- 模糊或重疊的詞列在末尾「Flagged ambiguities」。
- 既有 repo 沒有 `CONTEXT.md` 時，第一次跨領域對話前先擬草稿請使用者確認。

## 模組

- 依功能垂直切（`features/order/`），不依 `controllers/`、`services/`、`repositories/` 橫切。
- adapter 只放在與外部系統的交界。
- 不為「未來可能替換」提早抽象。只轉發參數的 class 直接拿掉。
- 重構訊號：介面和實作差不多大；一個 feature 散在三個以上目錄；改一個行為要動五個以上檔案。
