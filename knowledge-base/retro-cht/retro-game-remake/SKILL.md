---
name: retro-game-remake
description: Ultima、FM Towns、多版本素材與舊 C／SDL2 remake 的歷史案例庫。任務需要 u2／u3／u6-cht、opendw、FM Towns 素材、跨版本 theme、Heineman opcode 或 Genesis 圖形案例時按需使用。通用流程由 re-retro-cht-rulebook 路由。
---

# 老遊戲逆向 + 乾淨重製（階層式案例庫）

通用流程不在本檔。新 remake 先讀 `knowledge-base/retro/retro-remake-spec-gated-workflow.md` 與 `knowledge-base/retro/compiler-runtime-helper-fingerprints.md`，依序完成 RE、`READY` spec、implement、同狀態驗證。做某階段時才讀 `references/` 對應檔。

## 核心策略

- IDA 資料庫為主、Ghidra 交叉驗證，只當行為 oracle，不照抄 runtime 殼。
- 破解原版資料格式（地圖、對話、存檔、sprite）。
- 手寫乾淨 SDL2 C 引擎，原版資料檔由玩家自備，不散布。

## 七階段

| 階段 | 做什麼 | 細節檔 |
|---|---|---|
| 1. 反編當 oracle | 辨識 compiler／runtime helper；IDA 追 xref／資料流，Ghidra／Capstone 交叉驗證 | `references/01-decompile-oracle.md` |
| 2. 破解資料格式 | 地圖、實體、對話、存檔；DOSBox 差分驗證 | `references/02-data-formats.md` |
| 3. 美術／音訊考古 | 各版本 tileset／sprite、FM Towns TIF、CD 音樂、音效 | `references/03-asset-archaeology.md` |
| 4. 乾淨引擎 + 中文化 | deep modules 垂直切片；CJK 雙層渲染；UTF-8 覆蓋層翻譯 | `references/04-engine-localization.md` |
| 5. 驗證 | headless 確定性回歸；可破關鏈；正常玩法可達性 | `references/05-verification.md` |
| 6. 打包 | 引擎／資料分離；AppImage、Windows、Mac CI、Android APK | `references/06-packaging.md` |
| 7. 攻略／文件 | README 作穩定入口；研究、spec、驗證與 WORKLOG 分檔 | 現行 README rule |

## 進階

- 多版本素材考古、遊戲中 Theme 切換、多輪 RE 證據停止線：`references/07-multiversion-assets-and-themes.md`。
- Genesis／Mega Drive ROM 圖形（4bpp tile、sprite column-major、CRAM 9-bit BGR `0xF111` 特徵、算繪掃描定位、KB 已知 offset 表）：`references/08-genesis-rom-graphics.md`。
- 多 agent 並行與存活性：rule `35-background-agent-container-liveness`。
- 鍵盤老遊戲轉觸控／Android：skill `retro-keyboard-to-touch`，配 `retro-game-playtest`。

## 踩雷索引

| 雷 | 對策 | 細節 |
|---|---|---|
| debug hook 遮住真 bug：回歸全 PASS 但玩家不能正常玩 | 另驗無 debug 的正常玩家路徑；世界可達性用 flood-fill 連通分量 | `references/05-verification.md`、`knowledge-base/retro-cht/retro-game-playtest/SKILL.md` |
| 反編 auto-analysis 進不了遊戲主碼 | 用線索常數跳進去 | `references/01-decompile-oracle.md` |
| 打包只帶 demo 子集、帶測試角色存檔、版權資料入庫 | 帶全部資料；不帶存檔；引擎與版權資料分離 | `references/06-packaging.md` |
| headless 寫回 `player_save` 覆寫 fixture | 預設不寫回，顯式 `--save` 才寫 | `references/05-verification.md` |
| FM Towns：TIF 是 FillOrder=2；CDDA 經 RUN386 反射呼叫；遊玩音樂是 EUP；`.SND` 是 sign-magnitude PCM | 見細節檔 | `references/03-asset-archaeology.md` |

## 姊妹專案

`u2-cht`（Ultima II，本 skill 主要來源）、`u3-cht`（Ultima III）、`u6-cht`（Ultima VI）、`opendw`（Dragon Wars）。QB64／BASIC 老遊戲不適用。
