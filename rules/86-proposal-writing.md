# 計畫書撰寫

國科會送審、技術整合、展會提案、白皮書。落地流程見 skill `proposal-writer`，docx 產出見其 `references/build-docx.md`。

## 內容

1. 先判斷是工程開發還是學術研究。學術送審要有可否證主張與假說 H1..Hn，各附 reject-H0 判準、效應量 MDE、統計校正（Holm–Bonferroni、power）。展會 demo 是驗證主張的載體。
2. 切分「計畫期可保證」與「規模外 upside」，寫明 open problems 與最大殘餘風險（典型：demo 規模外推生產規模）。單一假說落空不應使整個計畫懸空。
3. 結構：前言、相關工作、提案方法、實作、議題討論、時程、展望與結論、參考文獻、術語。
4. 每個假說配 baseline、量化指標、benchmark、消融。量測前先定判準。
5. [HARD] 每篇文獻用網路驗證 arXiv id／DOI／標題／作者／卷期，不憑記憶。找不到就略過或標「待確認」。
6. [HARD] 既有系統的欄位、API、協定版本對照當前原始碼或 dataschema，落地前 grep 覆核過濾條件。版本演進實例寫在該 repo `CONTEXT.md`。
7. 不中英夾雜：概念首見「中文（英文）」，縮寫首見「中文全名（縮寫）」，程式碼、API、檔名、arXiv id 保留原文。
8. 配執行摘要，非技術決策者 2 到 3 分鐘看懂做什麼、為何現在、怎麼做、要什麼資源、成果與風險。
9. 安全與正確性規則寫成不變量 `inv.1..n`，明示驗證範圍（窮舉規模、PBT 抽樣量、覆蓋率）。
10. ROI 數字標示意或假設，附量化模型與敏感度分析，上界取保守值，實測一出即回填。
11. 架構圖用分層與邊界標註，圖說一句講讀者該看到什麼。

## 多 agent 流程

12. 一章一檔加 `INDEX.md`。分章並行優先；「至少 N 輪」才用 review 迴圈（實測分章 24 分鐘，單檔 50 輪 5 小時）。
13. [HARD] 檔案為中心。agent 各自 Read／Edit，彼此只傳精簡 findings／changelog。撰稿 agent 用 `Edit` 局部改檔並回傳 changelog，不整檔 `Write` 重寫大檔。每輪輸出整份文件會觸發 API hang，踩過三次。
14. 角色：架構師、撰稿、各領域教授、設計師、技術文案、中高階主管。
15. 長背景任務等 harness 通知，不寫 until-loop 哨兵（`35`）。判斷卡死看該 agent 的 jsonl 是否還在長。workflow 卡死用 `resumeFromRunId` 續跑。

## 格式

16. md → docx 流程與 SVG 內嵌 IO abort 的處理見 `skills/proposal-writer/references/build-docx.md`。SVG 轉 PNG 用 `knowledge-base/workflows/chrome-headless.sh`。
17. [HARD] Python 一律在容器內的 uv venv 執行（例如 `ghcr.io/astral-sh/uv:python3.12-bookworm-slim`）。
