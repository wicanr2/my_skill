---
name: reverse-engineer-retro-game-remake
description: Reverse engineer 1980s-1990s games and build clean, cross-platform remakes with evidence-backed behavior, compiler/linker/runtime fingerprinting, decoded legacy assets, localization, deterministic tests, original-versus-remake screenshots, and player-path verification. Use for DOS/MZ or other legacy binaries, Ghidra/IDA analysis, unknown functions or data formats, original toolchain archaeology, clean-room engine rewrites, Traditional Chinese bitmap-font integration, remake parity audits, or handoff/worklist cleanup.
---

# 逆向復古遊戲並重製

原版 executable 是行為 oracle。重新實作型別化、可維護的規則，不照抄反編譯輸出，不散布受著作權保護的遊戲資料。

先讀 `knowledge-base/re-methodology/retro-remake-contract.md`，條文約束所有 remake 任務。完整生命週期（完成狀態、證據契約、垂直切片、對拍、在地化、抽樣完成、授權、封包、推廣片）讀 `knowledge-base/re-methodology/retro-remake-end-to-end-playbook.md`。其中具名遊戲的門檻、位址、常數與授權選擇只是例子。

自己的 remake 授權已定案（2026-09-03）：複製 `assets/project-template/LICENSE`，填 `@…@` 占位符，並讀 `knowledge-base/retro/rrsal-1.0.md`。

## 從證據開始

1. 盤點 executable、資料、平台版本、手冊、存檔、截圖、工具與雜湊。
2. 可寫研究工作區命名 `workplace/`，位於專案根目錄，原版輸入唯讀。先 `ls` 專案根目錄，已有等價目錄就沿用，不新增同義名稱。
3. 台帳取自 `assets/project-template/`，只建專案尚未有等價檔名的。`REMAKE-PLAN.md` 與 `WORKLIST.md`、`HANDOFF.md` 與 `CONTEXT.md` 是同一職責，不建兩個。對照表以 `knowledge-base/re-methodology/project-document-responsibilities.md` 為準。時間序歷程放 `WORKLOG.md`，不累積在 `README.md`。交接檔短到每個 session 開頭可重讀，深入研究用連結。
4. 每項斷言分為 `proven`、`strong inference`、`hypothesis`、`unknown`。`proven` 附位址、byte range、資料 diff、原版截圖或可重現實驗。

分析 binary、jump table、offset、未知欄位或互相衝突的筆記時，讀 [references/evidence-and-re.md](references/evidence-and-re.md)。

## 先辨識工具鏈，再解產品語意

解讀大量未知函式前，先辨識 compiler、linker、executable 格式、runtime／DOS extender、middleware、driver、packer 與自製工具。多個不相關函式共用 callee／prologue、調查原版如何建置、或拿未知函式數當 remake 工作量之前，讀 [references/toolchain-and-runtime-fingerprints.md](references/toolchain-and-runtime-fingerprints.md)。

直接證據判定為 Borland Turbo C++ 16-bit DOS 後，讀 `knowledge-base/re-methodology/borland-turbo-cpp-16-runtime-patterns.md`。其中的 pattern 只是候選，不跨 binary 借名，也不證明精確 compiler 版本。

## 規格閘門與平台規格

- 改變行為、格式、玩家路徑或忠實度的功能，依 contract「逆向範圍」的規格閘門進入實作。實作 executable、未知資料、截圖、存檔或原版試玩衍生的行為前，讀 `knowledge-base/retro/retro-remake-spec-gated-workflow.md`。
- 標準 DOS 硬體或 Win16／Windows API 語意，先讀 `knowledge-base/re-methodology/retro-platform-spec-first.md`。專案 RE 只記遊戲選的值、callsite、資料流與非標準用法，不把平台事實列為里程碑或完成 gate。

## 垂直切片

依序：

1. 解一個真實 asset 或 record 並渲染／dump。
2. 端到端實作一條規則：來源 bytes → typed parser → rule → UI → save round-trip。
3. 在相同狀態、座標、seed 與主題下對照原版。
4. 之後才推廣到整個子系統或批次轉換其餘內容。

分層、在地化、主題處理與 engine 抽出條件讀 [references/remake-architecture.md](references/remake-architecture.md)。

## 驗證

對拍的 oracle 權威順序（dosgolem 與 DOSBox）依 contract。宣稱完成、抽樣、寫 README 對照或交接前，讀 [references/verification-and-handoff.md](references/verification-and-handoff.md)。新寫或大幅改寫 remake README、完成摘要、截圖對照或 release 頁前，讀 `knowledge-base/re-methodology/retro-remake-readme-standard.md`。

## 在地化 UI 版面閘門

舊畫面接上翻譯、CJK 或其他動態文字時，文字版面是獨立的正確性閘門：

1. 每個欄位有明確的邏輯 text-safe rectangle，由可見 panel 或可點擊矩形推導。panel／hit rectangle 與文字 inset 分開，置中文字由同一個整數像素中心計算。
2. 用實際 runtime 字型與渲染尺寸量測。每個欄位決定性地指定溢出策略：單行截斷、固定行數換行加最後省略號、明確設計的較小樣式，或文件化的次級 panel。painter clipping 不算策略。
3. 兩個軸都要有界。只有 `maxWidth` 擋不住換行或高字形進入下一列、slider、control deck 或按鈕，須指定高度、行數、行距與 padding。
4. overlay、post-draw 程式碼、動態狀態文字與按鈕標籤重用同一個有界 helper。晚期直接畫字會繞過原本正確的限制。
5. 回歸檢查含 containment、共用中心、padding，以及最長的實際 CJK 與英文值。再以原生邏輯尺寸與 production scale 擷取正常玩家路徑，幾何測試不證明字形墨跡留在圖內。
6. 目前截圖與已勾選的 worklist 宣稱矛盾時，先修程式與現行宣稱。舊 gallery 或綠色單元測試不算視覺證明。

## 常犯的錯誤結論

- 主題切換整組原子交換已驗證的資產，不顯示半載入的 atlas。
- 保留來源格式與主題身分。不稱 CGA 是較差的 EGA 設定，不稱現代重繪是原版還原。
- 反編譯 C 可能在 16-bit jump table 周圍虛構控制流，見 `references/evidence-and-re.md`。

## 打包與發行配置

交付目錄名稱、職責，以及本機完整版與可公開包的權利界線只定義在 `knowledge-base/re-methodology/retro-remake-dist-all-output.md`。版號格式在 `knowledge-base/re-methodology/retro-remake-release-versioning.md`。建立任何交付目錄前先讀，不憑記憶或既有專案的舊目錄樹推斷版面。
