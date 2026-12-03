---
name: re-retro-cht-rulebook
description: 路由復古遊戲逆向、clean-room remake、中文化、原版素材解析、正常玩家路徑驗證與跨平台交付所需的 my_skill 規則及按需知識。當任務涉及老遊戲 RE、DOS／PC-98／主機 ROM、ScummVM、CJK 點陣字、README、打包、試玩或推廣片時使用；本技能只選入口，不取代主方法論。
---

# 復古遊戲按需路由

本技能只做路由，路徑以儲存庫根目錄為基準。不要預讀整個 `knowledge-base/retro-cht/`；每個子任務選一份主入口，
只有真正跨領域時才再加一份專項。

## Remake 主流程

主技能是 [`reverse-engineer-retro-game-remake`](../../reverse-engineer-retro-game-remake/SKILL.md)，
條文以 [`retro-remake-contract`](../../knowledge-base/re-methodology/retro-remake-contract.md) 為準，
完整生命週期見 [`retro-remake-end-to-end-playbook`](../../knowledge-base/re-methodology/retro-remake-end-to-end-playbook.md)。
所有新 clean-room remake 依序讀：

0. [`retro-remake-source-selection-and-byte-signatures`](../../knowledge-base/retro/retro-remake-source-selection-and-byte-signatures.md)：
   多個平台版本時先挑「邏輯能靜態讀成規則」的當來源，其餘當交叉 oracle；規則釘位元組簽章。
1. [`compiler-runtime-helper-fingerprints`](../../knowledge-base/retro/compiler-runtime-helper-fingerprints.md)：
   先把 compiler／linker／runtime helper 與產品碼分開。
2. [`retro-remake-spec-gated-workflow`](../../knowledge-base/retro/retro-remake-spec-gated-workflow.md)：
   強制 RE 證據 → `READY` spec → implement → 同狀態驗證。
3. `knowledge-base/retro-cht/retro-game-remake/` 只在 Ultima、FM Towns、多版本 theme、
   Heineman opcode 或 Genesis 圖形案例命中時載入，不再充當第二份通用流程。

## 通用規則

| 任務 | 讀取 |
|---|---|
| 靜態值／欄位／公式溯源 | [`62`](../../rules/62-static-provenance-trace.md) |
| 截圖、錄影或另一版本反推未知資料 | [`64`](../../rules/64-re-screenshot-oracle.md) |
| 查實作現況、避免舊 worklist 重開工作 | [`63`](../../rules/63-truth-in-code-not-stale-markers.md) |
| 對原版驗證完成宣稱 | [`65`](../../rules/65-verify-against-reference-not-internal-signals.md) |
| README 建立或大改 | [`80`](../../rules/80-retro-cht-readme-polish.md) |
| 選授權條款、寫 LICENSE、發行包要不要帶條款 | [`85`](../../rules/85-retro-remake-licensing.md)（已定案 RRSAL-1.0，全文範本 `knowledge-base/retro/rrsal-1.0.md`） |
| CJK 畫布、字型與文字安全區 | [`81`](../../rules/81-retro-cjk-hires-canvas.md) |
| 跨平台移植與封包驗證 | [`82`](../../rules/82-cross-platform-port-verification.md) |
| 素材與功能完整性 | [`83`](../../rules/83-retro-completeness-over-roi.md) |
| ScummVM／AGOS talkie 字幕融合 | [`84`](../../rules/84-scummvm-talkie-cht-fusion.md) |
| 推廣片原版音樂／音效界線 | [`93`](../../rules/93-promo-video-original-assets.md) |

| 本地化文字的單一來源 | [`66`](../../rules/66-localization-tsv-source-of-truth.md) |
| 指定參考專案時照抄其實測設定 | [`42`](../../rules/42-reference-fidelity.md) |

## remake 專題

| 任務 | 讀取 |
|---|---|
| 玩法忠實度稽核 | [`retro-remake-gameplay-parity-audit`](../../knowledge-base/re-methodology/retro-remake-gameplay-parity-audit.md) |
| 戰術畫面固定骨架對拍 | [`retro-remake-tactical-parity`](../../knowledge-base/re-methodology/retro-remake-tactical-parity.md) |
| 反組譯驅動的 GUI 還原 | [`retro-gui-restoration`](../../knowledge-base/re-methodology/retro-gui-restoration.md) |
| 舊 spec 的 unknown 已解出，要回填 | [`re-resolution-backlinks`](../../knowledge-base/re-methodology/re-resolution-backlinks.md) |
| `.PAK` 等多種容器共用副檔名 | [`retro-pak-container-decoding`](../../knowledge-base/re-methodology/retro-pak-container-decoding.md) |
| 標準硬體與 Win16 時序 | [`retro-platform-spec-first`](../../knowledge-base/re-methodology/retro-platform-spec-first.md) |
| remake README | [`retro-remake-readme-standard`](../../knowledge-base/re-methodology/retro-remake-readme-standard.md) |
| README、CONTEXT、WORKLIST、WORKLOG 分工 | [`project-document-responsibilities`](../../knowledge-base/re-methodology/project-document-responsibilities.md) |
| 版號、tag、Release | [`retro-remake-release-versioning`](../../knowledge-base/re-methodology/retro-remake-release-versioning.md) |
| `dist-all/` 交付目錄 | [`retro-remake-dist-all-output`](../../knowledge-base/re-methodology/retro-remake-dist-all-output.md) |
| RPG remake 配樂提示詞 | [`compose-rpg-remake-music`](../../knowledge-base/retro-cht/compose-rpg-remake-music/SKILL.md) |

## 平台與工具

| 觸發 | 按需入口 |
|---|---|
| 標準 DOS timer、DAC、PIT、DMA 或平台 API | [`retro-hardware-spec-first`](../../knowledge-base/retro-cht/retro-hardware-spec-first/SKILL.md) |
| IDA 9.4／IDAPython／`.i64` | [`ida-pro-9.4`](../../knowledge-base/retro/ida-pro-9.4.md) |
| Ghidra 只作交叉驗證或專案明確指定 | [`ghidra-headless-dos-re`](../../knowledge-base/retro-cht/ghidra-headless-dos-re/SKILL.md) |
| Borland C++ Win16 NE runtime helper | [`borland-win16-rtl-helpers`](../../knowledge-base/retro/borland-win16-rtl-helpers.md) |
| Borland overlay／Turbo Pascal | [`borland-tpov-overlay-re`](../../knowledge-base/retro/borland-tpov-overlay-re.md) |
| 未知 compiler 的 helper 分流 | [`compiler-runtime-helper-triage`](../../knowledge-base/re-methodology/compiler-runtime-helper-triage.md) |
| Borland Turbo C++／Turbo Pascal、Microsoft BASIC、Watcom runtime | [`turbo-cpp`](../../knowledge-base/re-methodology/borland-turbo-cpp-16-runtime-patterns.md)、[`turbo-pascal`](../../knowledge-base/re-methodology/borland-turbo-pascal-runtime-patterns.md)、[`ms-basic`](../../knowledge-base/re-methodology/microsoft-basic-runtime-patterns.md)、[`watcom`](../../knowledge-base/re-methodology/watcom-stack-runtime-patterns.md) |
| Borland 除錯符號、PC-98 | [`reverse-engineer-borland-dos-pc98`](../../knowledge-base/retro-cht/reverse-engineer-borland-dos-pc98/SKILL.md) |
| PC-98 Golden Box 介面 | [`research-pc98-golden-box-ui`](../../knowledge-base/retro-cht/research-pc98-golden-box-ui/SKILL.md) |
| IDA Docker 非 root 長期作業 | [`ida-pro-docker-hygiene`](../../knowledge-base/re-methodology/ida-pro-docker-hygiene.md) |
| PC Engine／HuC6280（方法論用 skill [`reverse-engineer-pc-engine`](../reverse-engineer-pc-engine/SKILL.md)） | [`pce-huc6280-re-toolkit`](../../knowledge-base/retro/pce-huc6280-re-toolkit.md) |
| Mega Drive／Genesis ROM | [`megadrive-re-toolkit`](../../knowledge-base/retro-cht/megadrive-re-toolkit/SKILL.md) |
| Mega Drive 架構、位址圖、找寫入者 | [`megadrive-architecture-re`](../../knowledge-base/retro/megadrive-architecture-re.md) |
| Mega Drive 動態除錯 | [`megadrive-blastem-dynamic-debug`](../../knowledge-base/retro/megadrive-blastem-dynamic-debug.md) |
| Mega Drive 音樂擷取 | [`megadrive-vgm-music-extraction`](../../knowledge-base/retro/megadrive-vgm-music-extraction.md) |
| PC Engine 圖形／音樂 | [`pce-graphics-vram-re`](../../knowledge-base/retro/pce-graphics-vram-re.md)、[`pce-psg-music-extraction`](../../knowledge-base/retro/pce-psg-music-extraction.md) |
| Heineman 引擎（火龍之戰、Bard's Tale 血脈）opcode | [`dragon-wars-bardstale-opcode-re`](../../knowledge-base/retro/dragon-wars-bardstale-opcode-re.md) |
| 非 ScummVM 的 C 遊戲移植 | [`classic-mac-c-game-sdl-port`](../../knowledge-base/retro-cht/classic-mac-c-game-sdl-port/SKILL.md) |
| DOSBox 原版 oracle（優先 dosgolem） | [`dosbox-game-configs`](../../knowledge-base/retro/dosbox-game-configs.md) |

已有 IDA Pro 專用 image 時，IDA 是主要資料庫；Ghidra、Capstone、objdump 只作交叉驗證。
平台公開規格足夠時，不把 BIOS、DOS TSR 或逐週期硬體時序繼續當遊戲 RE。

## 中文化、試玩與交付

| 觸發 | 按需入口 |
|---|---|
| AGOS／Waxworks 繁中除錯 | [`retro-argos-cht-debug`](../retro-argos-cht-debug/SKILL.md) |
| 三平台封包 | [`retro-game-cht-package`](../retro-game-cht-package/SKILL.md) |
| 大量對白逐則在地化 | [`batch-subagent-localization`](../../knowledge-base/workflows/batch-subagent-localization.md) |
| 開發成本估算 | [`cocomo-estimate`](../../knowledge-base/retro-cht/cocomo-estimate/SKILL.md) |
| ScummVM SCI | [`scummvm-sci-cht-localization`](../../knowledge-base/retro-cht/scummvm-sci-cht-localization/SKILL.md) |
| AGI、AVG、台灣用語在地化 | [`retro-avg-taiwanese-localization`](../../knowledge-base/retro-cht/retro-avg-taiwanese-localization/SKILL.md) |
| 字模索引反查文字 | [`glyph-index-text-recovery`](../../knowledge-base/retro-cht/glyph-index-text-recovery/SKILL.md) |
| 倚天點陣字 | [`eten-bitmap-font`](../../knowledge-base/retro-cht/eten-bitmap-font/SKILL.md) |
| 正常玩家路徑與存讀檔 | [`retro-game-playtest`](../../knowledge-base/retro-cht/retro-game-playtest/SKILL.md) |
| ESC／F10／離開存檔語意 | [`esc-cancel-f10-quit-autosave`](../../knowledge-base/retro-cht/esc-cancel-f10-quit-autosave/SKILL.md) |
| 翻譯掛勾涉及比較、查找、存檔 | [`localization-display-semantic-isolation`](../../knowledge-base/retro-cht/localization-display-semantic-isolation/SKILL.md) |
| Windows zip／.bat 的 CP950、BOM、UTF-8 旗標 | [`cjk-package-encoding`](../../knowledge-base/retro-cht/cjk-package-encoding/SKILL.md) |
| 鍵盤介面改觸控 | [`retro-keyboard-to-touch`](../../knowledge-base/retro-cht/retro-keyboard-to-touch/SKILL.md) |
| macOS App／DMG（無 Mac 先用 skill `osxcross-macos-cross-build`） | [`mac-app-cross-pack`](../../knowledge-base/retro-cht/mac-app-cross-pack/SKILL.md) |
| 推廣片 | [`game-promo-video-ffmpeg`](../../knowledge-base/retro-cht/game-promo-video-ffmpeg/SKILL.md) |

特定遊戲只載入 `knowledge-base/retro-cht/<對應遊戲>/SKILL.md`。例：DGDS 三作用 [`rise-of-the-dragon-cht`](../../knowledge-base/retro-cht/rise-of-the-dragon-cht/SKILL.md)，Conquests of the Longbow 用 [`conquests-longbow-cht`](../../knowledge-base/retro-cht/conquests-longbow-cht/SKILL.md)，火龍之戰用 [`dragon-wars-cht-remake`](../../knowledge-base/retro-cht/dragon-wars-cht-remake/SKILL.md)。無法唯一對應時先搜尋
frontmatter；不要維護容易過期的固定數量清單。
