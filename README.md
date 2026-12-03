# my_skill

<p align="center">
  <img src="assets/family-all.png" alt="wicanr2 一家四口 像素/十字繡風格家庭合照" width="440">
</p>

<p align="center">
  <img src="assets/me-bro.png" alt="我跟哥哥" width="220">
  <img src="assets/me-bro-sis.png" alt="我跟哥哥妹妹" width="220">
  <img src="assets/bro-sis.png" alt="哥哥妹妹" width="220">
</p>

<p align="center">
  <em>wicanr2 一家 — 像素 / 十字繡風格家庭合照</em>
</p>

---

個人的 Claude Code／Codex 技能、工作規則與知識庫，內容與客戶專案無關。每個技能一個資料夾，內含 `SKILL.md`。逐輪變更記在 [WORKLOG.md](WORKLOG.md)。

## 技能

| 技能 | 用途 |
|---|---|
| [`reverse-engineer-retro-game-remake`](reverse-engineer-retro-game-remake/SKILL.md) | 逆向復古遊戲並做 clean-room remake 的主流程：證據、規格、實作、同狀態驗證。附專案範本 |
| [`re-retro-cht-rulebook`](skills/re-retro-cht-rulebook/SKILL.md) | 復古遊戲逆向、中文化、試玩與打包的路由，依任務選一份知識文件 |
| [`reverse-engineer-pc-engine`](skills/reverse-engineer-pc-engine/SKILL.md) | PC Engine／TurboGrafx-16 逆向：HuC6280、MPR、VDC、VCE 與可除錯模擬器 |
| [`retro-argos-cht-debug`](skills/retro-argos-cht-debug/SKILL.md) | AGOS／ScummVM 老遊戲繁中 patch 的除錯與驗證 |
| [`retro-game-cht-package`](skills/retro-game-cht-package/SKILL.md) | 中文化專案打包成 AppImage、Windows zip、macOS `.app` |
| [`osxcross-macos-cross-build`](skills/osxcross-macos-cross-build/SKILL.md) | 沒有 Mac 時在 Linux Docker 交叉編 macOS universal binary，並做靜態驗收 |
| [`humanizer-zh-tw`](skills/humanizer-zh-tw/SKILL.md) | 繁體中文與英文文件的自然行文修訂，保留事實與術語 |
| [`proposal-writer`](skills/proposal-writer/SKILL.md) | 多 agent 分章撰寫長篇計畫書，含文獻驗證與 docx 產出 |
| [`first-principles-tech-notes`](skills/first-principles-tech-notes/SKILL.md) | 建立第一性原理、附手繪 SVG 的技術知識庫 repo |
| [`grill-me`](skills/grill-me/SKILL.md)、[`grilling`](skills/grilling/SKILL.md) | 重大決定前的訪談：先查事實，再逐題請使用者取捨 |
| [`verification-fidelity`](skills/verification-fidelity/SKILL.md) | 宣稱修好之前的驗證自檢 |
| [`dev-setup-bundle`](skills/dev-setup-bundle/SKILL.md) | 打包開發環境與 Claude 對話，換機後用 `claude -r` 接續 |
| [`organize-folder`](skills/organize-folder/SKILL.md) | 把目錄整理成「客戶、類型」兩層，並辨識機密檔 |
| [`english-prompt-coach`](skills/english-prompt-coach/SKILL.md) | 使用者用英文下 prompt 時附修正版與中文解析 |
| [`my-skill-merge`](skills/my-skill-merge/SKILL.md) | 把私有 `~/.claude` 去識別化後同步到本庫，push 前先確認 |

## 規則

| 規則 | 主旨 |
|---|---|
| [`35`](rules/35-background-agent-container-liveness.md) | 背景 agent 與容器的存活判斷與收尾 |
| [`40`](rules/40-learning-loop.md) | 除錯與探索：先建 pass/fail 訊號，撞牆時停手重想 |
| [`42`](rules/42-reference-fidelity.md) | 指定參考專案時先讀它的設定，逐項照抄 |
| [`45`](rules/45-model-cost-division-of-labor.md) | 模型成本分工 |
| [`50`](rules/50-ubiquitous-language.md) | `CONTEXT.md` 術語表與模組切分 |
| [`61`](rules/61-worklist-as-data-with-verify.md) | 未完成項寫成 JSON，每條掛一個 verify |
| [`62`](rules/62-static-provenance-trace.md) | 靜態溯源：值從哪來，先反向追到源頭 |
| [`63`](rules/63-truth-in-code-not-stale-markers.md) | 狀態以 code 為準，過期斷言直接改 |
| [`64`](rules/64-re-screenshot-oracle.md) | 用已知輸出反推未知資料位置 |
| [`65`](rules/65-verify-against-reference-not-internal-signals.md) | 有 reference 的專案，驗收對 reference 實測 |
| [`66`](rules/66-localization-tsv-source-of-truth.md) | 可翻譯文字的單一來源是 UTF-8 TSV |
| [`67`](rules/67-publish-gate-for-restricted-sources.md) | 受限素材的公開發表閘門 |
| [`80`](rules/80-retro-cht-readme-polish.md) | 復古 remake／中文化 README |
| [`81`](rules/81-retro-cjk-hires-canvas.md) | CJK 中文化拉高內部畫布 |
| [`82`](rules/82-cross-platform-port-verification.md) | 跨平台移植驗證 |
| [`83`](rules/83-retro-completeness-over-roi.md) | 素材抽取以完整性優先 |
| [`84`](rules/84-scummvm-talkie-cht-fusion.md) | ScummVM／AGOS talkie 版字幕融合 |
| [`85`](rules/85-retro-remake-licensing.md) | remake 授權一律 RRSAL-1.0 |
| [`86`](rules/86-proposal-writing.md) | 研究與技術計畫書 |
| [`90`](rules/90-plain-language.md) | 白話與去 AI 味 |
| [`92`](rules/92-technical-report-structure.md) | 技術報告的結構與不確定性表述 |
| [`93`](rules/93-promo-video-original-assets.md) | 推廣片使用原版素材的界線 |
| [`94`](rules/94-github-pages-doc-style.md) | 技術文件網站版面 |

## 知識庫

按需載入，不整批預讀。復古遊戲相關文件由 [`re-retro-cht-rulebook`](skills/re-retro-cht-rulebook/SKILL.md) 選入口。

| 目錄 | 內容 |
|---|---|
| [`knowledge-base/re-methodology/`](knowledge-base/re-methodology/) | remake 契約、生命週期、對拍稽核、版號與交付、compiler runtime 辨識 |
| [`knowledge-base/retro/`](knowledge-base/retro/) | IDA、DOSBox、Borland、Mega Drive、PC Engine 的逆向知識，以及 RRSAL-1.0 全文 |
| [`knowledge-base/retro-cht/`](knowledge-base/retro-cht/) | 中文化、字型、試玩、打包與個別遊戲的專項 |
| [`knowledge-base/workflows/`](knowledge-base/workflows/) | [ASan 抓崩潰](knowledge-base/workflows/asan-native-crash-hunting.md)、[批次在地化](knowledge-base/workflows/batch-subagent-localization.md)、[Kimi PPTD 簡報](knowledge-base/workflows/kimi-pptd-deck-authoring.md)、容器內 [chrome-headless](knowledge-base/workflows/chrome-headless.sh) |

## Personas

| Persona | 風格 |
|---|---|
| [`hermes-research-collaborator`](personas/hermes-research-collaborator.md) | 研究協作者：誠實面對不確定，區分推測與證據 |
| [`patient-technical-teacher`](personas/patient-technical-teacher.md) | 技術老師：由直覺到細節，不預設先備知識 |

## 安裝

```bash
git clone https://github.com/wicanr2/my_skill.git
cp -R my_skill/skills/<技能> ~/.claude/skills/     # Codex 用 ~/.codex/skills/
```

- 只要單一技能時，複製該資料夾即可。`reverse-engineer-retro-game-remake` 在儲存庫根目錄。
- `re-retro-cht-rulebook` 與部分技能用儲存庫內的路徑引用 `rules/` 與 `knowledge-base/`，請保留整個 clone。
- 範例指令多在 Docker 內執行。

## 授權

[`humanizer-zh-tw`](skills/humanizer-zh-tw/LICENSE) 承接上游 MIT 授權，`grilling` 與 `grill-me` 的來源見各自的 `THIRD-PARTY-NOTICES.md`。復古 remake 專案使用的 RRSAL-1.0 見 [`rrsal-1.0.md`](knowledge-base/retro/rrsal-1.0.md)。
