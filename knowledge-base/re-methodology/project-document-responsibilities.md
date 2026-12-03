# 專案文件職責與工作歷程

同一項資訊只設一個權威位置。專案已有等價且明確的檔名時沿用，不另建同義副本。

| 文件 | 保存內容 | 不應保存 |
|---|---|---|
| `README.md` | 專案用途、穩定入口、安裝／執行方式、現況摘要、正式交付連結 | 逐輪命令、日期 checkpoint、失敗嘗試、commit 流水帳 |
| `CONTEXT.md` | 有日期的目前真相、有效決策、限制、最近交接與現行證據入口 | 完整歷史、已失效待辦、每輪操作細節 |
| `WORKLIST.md` | 可執行工作、狀態、完成條件、下一閘門 | 長篇研究、完整命令輸出、已結束工作的逐日敘事 |
| `WORKLOG.md` | 按時間追加的工作歷程、命令摘要、結果、失敗分類、commit／push 與清理狀態 | 取代目前狀態，或把舊結論冒充現況 |
| `RESEARCH-LOG.md`／日期化研究檔 | 單一問題的輸入雜湊、工具版本、位址空間、證據、推論等級與可重現步驟 | 一般開發流水帳、沒有證據層級的猜測 |

## 寫入規則

1. 記錄「這一輪做了什麼」時更新唯一 `WORKLOG.md`，不存在才建立。README 只新增一個穩定連結，不複製歷程內容。
2. 每筆歷程至少含日期、目標、實際變更、驗證與結果、未完成事項，適用時加 commit／push、Docker 容器與暫存產物清理狀態。不貼無界完整 log，連結證據檔。
3. 新證據推翻舊結論時，在工作歷程或研究檔追加勘誤與理由，同時修正 `CONTEXT.md`、`WORKLIST.md`、README 現況摘要與程式註解中的現行斷言。保留錯誤形成原因，不讓舊說留在現況入口。
4. README 過長時先移出歷程、研究細節與舊版本說明，不用摺疊區塊掩蓋職責混亂。
5. `HANDOFF.md` 只是短期接手摘要。交接完成後，時間線由 `WORKLOG.md` 保存，目前真相由 `CONTEXT.md` 保存。

## 研究工作區與中間產物目錄

技能 `reverse-engineer-retro-game-remake` 要求建立可寫研究工作區但未指定名稱，結果每個工作階段自創一個，現行專案出現 `re/`＋`scratch_re/`＋`work/`、`workplace/`、`research/` 互不相容，且同一專案內有多個同義目錄。

- 可寫研究工作區一律命名 `workplace/`，位於專案根目錄，保存 dump、反組譯輸出、實驗腳本、暫存轉檔與其他中間產物。原始輸入不放此處，維持唯讀。
- 專案已有等價且明確的目錄（如 `research/`）就沿用，不新建同義副本。在既有專案動工前先 `ls` 專案根目錄確認，不憑預設值建立。
- `dist/`、`build/`、`extracted/`、`work/` 只保存中間產物，不得成為現行交付入口。正式交付一律在 `dist-all/`，契約見 `retro-remake-dist-all-output.md`。
- 新增任何專案根目錄層級的資料夾前，先確認現有目錄無法承載該用途，理由寫進 `WORKLOG.md`。

## 與 remake 技能五本台帳的對應

技能要求 `WORKLOG`、`RESEARCH-LOG`、`REMAKE-PLAN`、`VERIFICATION-MATRIX`、`HANDOFF`，上表用 `README`、`CONTEXT`、`WORKLIST`、`WORKLOG`、`RESEARCH-LOG`。兩套疊加會讓一個專案生出七個職責重疊的文件。同一職責只保留一個檔案：

| 技能台帳 | 本表對應 | 處置 |
|---|---|---|
| `WORKLOG.md` | `WORKLOG.md` | 相同，直接沿用 |
| `RESEARCH-LOG.md` | `RESEARCH-LOG.md` | 相同，直接沿用 |
| `REMAKE-PLAN.md` | `WORKLIST.md` | 職責重疊，專案已有 `WORKLIST.md` 就不建 `REMAKE-PLAN.md` |
| `HANDOFF.md` | `CONTEXT.md` | `HANDOFF.md` 只是短期接手摘要，目前真相仍由 `CONTEXT.md` 保存 |
| `VERIFICATION-MATRIX.md` | 無對應 | 保留，這是驗收矩陣，與上述任一檔不重疊 |

複製 `assets/project-template/` 時只取專案尚未擁有的檔案，不整包覆蓋既有文件。
