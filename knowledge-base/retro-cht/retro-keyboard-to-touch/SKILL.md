---
name: retro-keyboard-to-touch
description: 把「鍵盤操作」的老遊戲 / SDL C 引擎移植到 Android / 觸控的方法論。核心是不重寫輸入，讀引擎每畫面的 keymap 動態渲染 context-aware 觸控控制，手指事件合成 SDLK_* 餵回原事件迴圈。觸發：「把老遊戲移植到 Android」「設計觸控 UI / on-screen 控制」「鍵盤遊戲改觸控」「keyboard game → touch」「SDL2 android-project 移植」「openkb / King's Bounty / CRPG 手機版」「UX 設計畫面 / 觸控覆蓋層」。
---

# 鍵盤老遊戲 → 觸控 / Android 移植

這是 port，不是打包：輸入模型、生命週期、存檔路徑、資產載入都要改。桌面打包見 `knowledge-base/retro-cht/mac-app-cross-pack/SKILL.md`。

## 不重寫輸入，讓引擎告訴你能按什麼

老 SDL 遊戲幾乎都用每個畫面一張 keymap / context 表描述當下有效的按鍵，再 `KB_event()` / `SDL_WaitEvent` 等輸入。

```
進畫面 → 讀「當前 keymap 的有效鍵清單」→ 只渲染這畫面真的能按的觸控控制
手指點控制 → 合成 SDL_KEYDOWN(SDLK_*) → 餵進原本的事件迴圈 → 引擎主流程零改動
```

- 不造輸入狀態機，只做「手指 → 鍵碼」的翻譯。
- 不全畫面塞按鈕。畫面切換時控制列跟著換：選單浮 A–E、地圖浮方向鍵、Y/N 浮兩顆。
- 先統計實際用鍵：`grep -rhoE "SDLK_[A-Za-z0-9_]+" src/*.c | sort | uniq -c | sort -rn`。

## 設計先行

觸控手感決定成敗，UI 先於 code：列輸入、定控制方案、每個代表畫面一張視覺稿，簽核後才進實作。

- 視覺稿用 SVG（GitHub 直接渲染、中文清楚），不用 ASCII art。寫無相依的純文字 SVG 產生器，改設計重跑。中文 `font-family` 帶 CJK fallback。
- 預覽：`rsvg-convert -w 1180 x.svg -o x.png`，肉眼查重疊。文件用 `![](mockups/xx.svg)` 嵌入。

## 控制方案（拇指優先，少用的收進選單）

| 控制 | 對應鍵 | 位置 / 時機 |
|---|---|---|
| 虛擬 D-pad（+滑動） | ↑↓←→ | 左下；移動、清單上下、走位 |
| A / B 主鈕 | Enter·Space / ESC | 右下；D-pad + A/B 可跑完所有「方向+確認」型畫面 |
| 情境快捷列 | 該畫面字母選項（讀 keymap） | 隨畫面浮現，如 `[A 接任務][B 租船]` |
| 直接點選單那一行 | 送該行字母 | 文字清單畫面；情境列是顯式備援 |
| 數字步進器 `[−] 12 [+]` | 0–9 + Enter | 數量輸入時才出現 |
| 原生 IME | 文字 | 命名等；`SDL_StartTextInput()` 吃 `SDL_TEXTINPUT`，不自製鍵盤 |
| ☰ 系統選單 | F-keys、存退、讀檔 | 右上 |
| 清單捲動 ▲▼ | PageUp/Down | 長清單旁 |

兩種手感讓玩家切：點擊模式（選單）與手把模式（地圖、戰鬥，D-pad + A/B 放大），可依畫面型態自動偏好。

## 踩雷（多半真機才炸）

1. 存檔路徑：Android 的 cwd / APK 唯讀。存檔走 `SDL_AndroidGetInternalStoragePath()` / `getFilesDir()`。相對 cwd 寫檔會靜默失敗（與 `retro-game-playtest` 的唯讀 cwd 存檔失敗同源）。
2. 資產：`data/`、字型 atlas 打包進 APK `assets/`，用 `SDL_RWops`（SDL android 轉走 AAssetManager）直讀，或首次啟動解到內部儲存。不假設檔案在 cwd。
3. 生命週期：pause/resume（來電、切背景）會丟 `SDL_APP_WILLENTERBACKGROUND` 等，GL context 可能失效要重建。每條離開路徑都存檔。
4. 人體工學：目標 ≥48dp；控制半透明（約 60%），長按可暫時淡出；支援左右手對調；避開瀏海與手勢條（WindowInsets）；橫向為主。
5. 觸控轉合成鍵：在 SDL 事件層把 touch 轉成 `SDL_KEYDOWN/UP`，用 `SDL_PushEvent` 塞回原事件佇列，不繞過引擎。按下與放開都送（有些引擎吃 keyup）。
6. D-pad 要支援按住重複觸發（repeat），否則地圖一步一點。
7. headless 測不到觸控，要真機或 emulator 實測（CI 綠不等於可玩）。

## 分期（feature branch）

1. 界面設計與 SVG 視覺稿，簽核後合 main 當 milestone（`--no-ff` + tag）。
2. SDL2 android-project 骨架、NDK build 全 C 源、assets 打包，先跑起來看到畫面。
3. 觸控覆蓋層：D-pad + A/B + ☰。
4. 情境快捷列（讀 keymap）與直接點選單項目。
5. 數字步進器、命名 IME、存檔路徑。
6. 手感打磨（透明度、左右手、portrait/landscape、repeat）與真機實測。

## Reference

- openkb-cht（御封戰將 / King's Bounty Android port）：`docs/android/ui-design.md`、`docs/android/mockups/*.svg`、`gen_mockups.py`。
- 相關 skill（皆在 `knowledge-base/retro-cht/`）：`retro-game-remake`、`retro-game-playtest`、`classic-mac-c-game-sdl-port`。
