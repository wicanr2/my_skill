---
name: proposal-writer
description: 用多 agent 分章節分工撰寫 / 精鍊長篇計畫書(國科會送審、技術整合、展會提案),含文獻驗證、技術校正、術語中文化、執行摘要與 docx 產出。
metadata:
  hermes:
    tags: [proposal, research-plan, multi-agent, workflow, docx]
    category: productivity
    related_skills: [humanizer-zh-tw]
---

# Proposal Writer Skill

用 Workflow 工具編排多個角色 agent，分章節撰寫或精鍊一份長篇計畫書，輸出分章 markdown（分工閱讀）與合併 docx（單檔交付）。不適合單段短文、一次性回答。

原則面見 `rules/86-proposal-writing.md`：內容規則 1 至 11（文獻驗證、既有系統欄位對照當前原始碼、中英夾雜、不變量 `inv.1..n`、範圍誠實）與多 agent 規則 12 至 15（一章一檔、檔案為中心、分章並行、卡死續跑）。各 agent prompt 要帶入這些規則。本 skill 是落地工作流。

適用：撰寫、大改、精鍊國科會計畫、技術整合計畫書、展會提案、研究白皮書；需要多輪 review 收斂或多角色分工；已有草稿要重排結構、中文化術語、驗證文獻、提升可讀性。

## Procedure

### 1. 規劃章節骨架
每章一檔：
```
plan/00-introduction.md      前言(摘要+背景+研究問題/假說 H1..Hn+定位)
plan/01-related-work.md      相關工作(文獻綜述+相對 SOTA 的 delta)
plan/02-proposed-approach.md 提案方法(架構+設計,含架構圖)
plan/03-implementation.md    實作(落地工程細節)
plan/04-discussion.md        議題討論(競品+評估協議+ROI+風險+open problems)
plan/05-schedule.md          時程(分工+預算+里程碑)
plan/06-conclusion.md        展望與結論
plan/references.md           參考文獻(IEEE)
plan/terminology.md          Appendix: Terminology
plan/INDEX.md                導覽(閱讀順序+各章摘要)
plan/00-executive-summary.md 執行摘要(給管理層)
```

### 2. 多 agent workflow
- WriteChapters（`parallel`）：每章一 agent，各自 `Read` 來源、抽取重組、`Write` 該章檔。
- Unify（技術文案）：跨章一致性統合（`Edit` 局部）；WebSearch/WebFetch 逐篇驗證文獻，寫 `reference-check.md`；建 `INDEX.md`。
- Review（各領域教授）：依領域各自審查術語譯名、通順、文獻可靠度。
- ExecSummary（中高階主管）：寫執行摘要，站決策者視角做可懂度總檢，寫 `readability-check.md`。
- Refine 迴圈（選用，只在「至少 N 輪」需求時用）：架構師（整合性）、撰稿（`Edit` 補強）、教授（評分與 must-fix），迭代到分數收斂、must-fix 歸零。

骨架見 `references/workflow-skeleton.js`。

### 3. 內容把關（寫進各 agent prompt）
`86` 之外的項目：
- 舊協定欄位不照抄，跨版本會改名。
- 標題用正式名稱，一般讀者看不懂的標題改寫（「一句話」→「核心研究主張 / 計畫概述」，「相對 SOTA 的 delta」→「主要創新與技術特色」）。
- 禁導引式 meta 標籤與受眾、檔案屬性自述，照 `rules/90`。白話自然融入正文，標題中性。
- 既有系統描述分三層：既有後端（無 AI）、介面層（如 MCP，只是工具介面，不賦予思考）、agent（LLM，負責理解與規劃）。思考在 agent、執行在後端、介面只是橋。
- 關鍵概念（架構、創新點）配示意圖：設計師 agent 繪 SVG，配色全書一致，圖說一句點出讀者該看到什麼。多張圖時 docx 用 `python-docx` 逐張以各自圖說文字定位插入。
- 計畫書引導讀者理解，不是研究過程報告：不寫「查過 N 篇文獻 / 精鍊 N round / 答辯 X 行」或查證過程說明，文獻出處進參考文獻表即可。過程蒐證另存 `research-trail` / `reference-check` / `loop-rounds`。
- 參考文獻集中於最後一章，各章正文只用 `[n]` 行內引用，不自附章節文獻清單。
- 不在計畫範圍的延伸主題（reviewer 常導入）移除而非硬留，並修交叉引用（`§N` 指涉、孤兒文獻）。
- 核心術語首見用正式譯名（Final Guard → 最終守護(Final Guard)）。術語表對最核心的不變量與機制逐條展開解釋，不只列名。

### 4. 產出 docx
流程見 `references/build-docx.md`：合併 `plan/*.md`、markdown 轉 HTML、strip `<img>`、LibreOffice 轉 docx、`python-docx` 插架構圖 PNG。

## Pitfalls

- 文獻編號漂移：agent 精鍊時新增文獻會讓編號變動（如 [26]→[38]→[89]），以 `reference-check.md` 為對齊基準。
- 多輪精鍊新增的文獻會混入捏造（假作者、標題張冠李戴、殘缺 DOI）。每次擴增後對新增區段重跑 WebSearch/WebFetch 覆核，捏造者標註或移除，不假設之前查過就沒事。

## Verification
- 各章檔存在且自洽，`INDEX.md` 連結正確。
- `reference-check.md` 每篇有驗證結論。
- docx：章節標題對應 Word Heading 樣式、架構圖已嵌入（`word/media/`）、表格為真表格。
- 全文無未處理的中英夾雜、無術語堆疊段落。
