---
name: cocomo-estimate
description: 用經典 COCOMO Basic SLOC 模型反推專案用傳統方式要投入的人力，再對照 2026 AI-agent 工具棧的實際投入，產出「三數字並陳」開發成本估算章節。觸發：「開發成本估算」「人力評估」「工時統計」「COCOMO」「KLOC」「PM 人月」「AI vs 傳統人力差距」「這專案要做多久」「估個 baseline」「逆向漢化工時估算」「給 PM 看的 estimate」。也適用於對既有 repo 補做 COCOMO 章節（如 README 末段 ship 紀錄）。使用者只說「估一下這專案」「給我算個 baseline」也套用。
---

# COCOMO 開發成本估算（含 2026 AI 校正）

把 repo 的工程規模換算成「傳統方式人月」「單人無 AI 人月」「2026 AI-agent 實測」三個數字並陳。立場：不誇大壓縮倍率，揭露 COCOMO 的系統性偏差。

## 公式（Boehm 1981 教科書值）

```
工作量 PM = a · KLOC^b
工期 TDEV = c · PM^d
並行人數   = PM / TDEV
```

| 模式 | a | b | c | d | 對應 |
|---|---|---|---|---|---|
| Organic 有機 | 2.4 | 1.05 | 2.5 | 0.38 | 一般應用、小團隊、熟領域 |
| Semi-detached 半嵌入 | 3.0 | 1.12 | 2.5 | 0.35 | 中等複雜度、混合熟悉度 |
| Embedded 嵌入 | 3.6 | 1.20 | 2.5 | 0.32 | 緊約束、高複雜度、新領域、PE 逆向、kernel、嵌入式 |

## 選模式

- 黑箱反推、PE 二進位 hex patch、自訂格式逆向、kernel、硬即時：Embedded。
- 跨多模組、與既有大型系統整合、部分新技術：Semi-detached。
- 一般 web / CLI / script / 已知技術棧：Organic。

漢化、翻譯、混合型專案不整個塞一個模式，拆 sub-project 各算 COCOMO 再加總 PM：

| Sub-project | 模式 | 理由 |
|---|---|---|
| Source patches（C++ widget / font / palette） | Embedded | 緊約束、跨 mod、widget 重排有相依 |
| 翻譯本身（YAML / `.nam` 音譯） | Organic | 大量機械重複、低複雜度 |
| 工具 + 文件 + 驗證（Py / PS / Sh / Markdown） | Semi-detached | 混合熟悉度、跨平台 |

## SLOC 統計

- 算入：`*.py *.ps1 *.sh *.bat *.cmd`、`*.cpp *.h *.hpp`、`*.c *.go *.rs *.js *.ts`。一次性分析腳本也算，它是真實工時的載體。
- 不算入：翻譯 YAML、Markdown 文件（單獨列出，不代入 COCOMO）、`*.nam`、生成的字型 PNG 與二進位、vendor / 第三方碼。

```bash
# 去空行 + 去純註解行
find <repo> -name "*.py" -o -name "*.ps1" -o -name "*.sh" -o -name "*.cpp" -o -name "*.h" \
  | xargs grep -v -E '^\s*$|^\s*(#|//|/\*|\*)' \
  | wc -l
```

## 三數字並陳

永遠列三個數字，不只給「AI agent X 小時」（像吹牛）。壓縮倍率 A/C 與 B/C 都列。

| 視角 | 人力 | 說明 |
|---|---|---|
| COCOMO 教科書（純 SLOC math） | A 人月 | 1980s-2000s 團隊全生命週期等效，視為傳統人力合理上界 |
| 資深工程師單幹、無 AI、校正 overhead 後 | B 人月 | 拔掉團隊 overhead 的單人現實落點 |
| 2026 實測（AI agent + 人主導測試） | C 人月 | wall-clock 加真實 session 紀錄 |

## 系統性偏差（必須揭露）

- 低估：SLOC 抓不到「0 行卻最燒時間」的工作：讀反組譯、反推自訂格式文法、bug 獵殺、palette 配色、逐張點陣圖目視驗證、翻譯譯名一致性、跨 mod widget 重排撞牆 debug。逆向與漢化是低 SLOC、每行高心智成本。
- 高估：COCOMO 校準自 1980-2000 年代團隊全生命週期開發新應用，內含 team meeting、spec doc、QA cycle、regression test、PM 流程 overhead。單人加大量拋棄式腳本沒有這層。
- 兩者部分相抵，COCOMO 數字當合理上界，不當實際工時。

## 2026 校正

- wall-clock 量法：first commit 到 ship 的 wall-clock days；標註人實際投入小時（不含 idle、睡覺、其他工作）；人小時 ÷ 22 工作日 ÷ 8 小時/天 = 人月。
- 互動 session 量法（claude code）：從 transcript 抓 first message 到 last response 的 elapsed time，不算 idle（>30 min gap）；算 user 真實 reply 數 × 每 reply 平均思考時間。
- 給範圍不給單點（如 0.25-0.5 人月，不是 0.4）。

## 章節模板

標題「開發成本估算（COCOMO SLOC 模型）」，依序含：

1. 一句方法說明：`PM = a · KLOC^b` 反推傳統方式人力，對照 2026 AI-agent 工具棧實際投入。
2. 實測 SLOC 表（類別、檔數、有效碼行）：各 sub-project 一列、程式碼小計，另列不計入的翻譯資產與文件行數。
3. COCOMO Basic 結果表（取程式碼 KLOC）：模式、PM、工期、並行人數、人年。列 Organic、Semi-detached 與採用模式（標「採用」）。
4. 方法論註解四點：為何選該模式；為何 KLOC 取該值而非只算交付物（辯護一次性分析腳本是工時載體）；低估與高估兩偏差；2026 現實校正（wall-clock 區間、人投入小時與人月、AI agent 做了什麼、相對單人無 AI 的壓縮倍率）。
5. 結論三數字表，加一句對比：COCOMO 按行數的人年是「用 1990s 方式硬幹的等效規模」，2026 工具棧實際壓到 M 週、N 人月以內，差距約 N 倍。
6. 末註：SLOC 由哪些副檔名去空行去純註解行統計；係數採教科書 Basic 值（Organic / Semi / Embedded：a 為 2.4 / 3.0 / 3.6，b 為 1.05 / 1.12 / 1.20）。

## 校準案例

pg-cht（Panzer General 繁中化，2026-05）：

- 工作性質：PE 二進位逆向、RLEi 自訂格式反推、數十處 hex patch。
- SLOC 6.18 KLOC（含 5006 行一次性分析腳本），單一 Embedded 模式。
- 三數字：32 PM（教科書）、4-9 PM（單人無 AI）、0.25-0.5 PM（2026 實測 2 週）。壓縮倍率 30-60 倍。

## 寫完後檢查

請對方自己讀一遍三數字：

- COCOMO 數字大到不可思議（如 >100 PM）：SLOC 統計可能納入太多 vendor code。
- 2026 實測小到沒人會信（如 <0.1 PM）：可能漏算 idle、regression、review。

目標是給讀者 ballpark，不是給 PM 合約報價。

## 不要做

- 把翻譯 YAML 算進 SLOC（會虛胖）。
- 只給 2026 實測數字而不列 COCOMO baseline。
- 不揭露低估、高估偏差。
- 用單點數字而非區間。
- 把 wall-clock 直接當人月（沒扣 idle）。

## 參考

- Boehm, B. (1981). *Software Engineering Economics*. Prentice-Hall。COCOMO 原典。
- Boehm, B. et al. (2000). *Software Cost Estimation with COCOMO II*。含 cost driver 修正。
- pg-cht、openxcom-cht 各自 README 的開發成本章節。
- 本機文件 `feedback_estimate_2026_tools.md`（user 偏好：2026 工具棧 baseline、扣 3 層加速、spike 1hr 優先於空口報數）。
