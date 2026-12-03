---
name: retro-game-playtest
description: 老遊戲 remake／移植的「正常玩家路徑」實機驗證（game tester）。專治 headless CI 全綠但玩家一開就壞：預設視角錯、存檔寫不進唯讀目錄、視窗縮放偏移、dump 時機遮住真相。觸發：「game tester」「實機驗證」「能不能玩」「進去就壞／卡住／沒畫面／不存檔」「驗證 remake 可玩性」「老遊戲測試」，或剛打包完老遊戲要驗收。配套 retro-game-remake、rules/81（CJK 畫布）、rules/80（README）。
---

# retro-game-playtest：老遊戲 remake 實機可玩性驗證

## 核心

headless `--frames 0` dump 會 PASS，玩家真的開來玩卻可能整個壞掉。ctest／CI 綠不等於可玩。必須走玩家真的會走的路徑，看玩家真的會看到的畫面。

案例（火龍之戰 remake，2026-06）：CI 37/37 與四平台 headless smoke 全綠，玩家開 AppImage 卻遇到三件事，headless dump 都測不到：

1. 預設是俯視彩格，不是第一人稱 3D（`fp_mode` 預設 false）。
2. 離開不存檔：存檔路徑相對於唯讀 cwd，且關窗 `SDL_QUIT` 直接 break，沒有 autosave。
3. 畫面偏移（視窗 logical-size）。

這是 `knowledge-base/retro-cht/retro-game-remake/SKILL.md` 踩雷第 1 條「debug hook 遮住真 bug」的延伸。

## headless 測不到的 bug 類別

1. **預設狀態錯**：預設視角、模式、難度與玩家期待不符。headless 用顯式旗標（`--fp`）繞過了預設。
2. **唯讀 cwd 存檔失敗**：AppImage（squashfs）、macOS `.app`、Android assets 的 cwd 是唯讀掛載。要存到使用者可寫目錄：XDG、APPDATA、App Support、`getFilesDir`。
3. **離開不存檔**：只有某條離開路徑 autosave（F10／Esc），關窗（`SDL_QUIT`）與 Q 直接 break。每條離開路徑都要存。
4. **真實視窗與 headless dummy 不同**：`SDL_RenderSetLogicalSize`、letterbox、縮放偏移只在真實視窗出現。要 xvfb 加真窗截圖，或 non-headless dump。
5. **dump 時機**：plain `--dump` 常抓按鍵套用前的早幀，誤判移動卡住或誤判正常。用 `--dump-frame N`（按鍵之後的幀）。
6. **測錯對象**：只測 `build/` binary，沒測實際打包產物（AppImage／zip／.app）在它自己的執行環境（cwd、相對路徑、bundled 字型／dll）。
7. **平台分歧**：只在 Linux 驗會漏。御封戰將（2026-06）：
   - `KB_errlog` 在 Linux 印 stderr，在 Windows 卻彈 `MessageBox` 阻斷玩家。
   - 設定相對模組路徑 `data/free/` 撞上引擎自動前綴 `datadir=data`，變成 `data/data/free/`，Win／Mac 全檔讀不到、解析回 NULL、連鎖崩潰。AppImage 用絕對路徑（`buf2[0]=='/'`）跳過前綴而倖免。
   - macOS CI binary 預設 arm64-only（macos-14 runner），Intel Mac 跑不起來，需 universal build。

## 跨平台移植驗證

「Linux native 重現不出」不等於不可重現。

- 先在目標平台自己重現，不先向使用者要 backtrace。Windows 在容器內用 Wine（作法見 `rules/82`）。Mac 無機器時靠 CI macOS runner 或程式碼推理加 Wine 旁證。
- 一個變體正常（AppImage／絕對路徑）、其他不正常（Win／Mac／相對路徑）時，先比對路徑構造差異，不假設同份 config 到處能用。
- verbose flag 一兼兩用：出貨預設靜默（resolve 失敗等噪音從 `errlog` 改 `debuglog`），診斷時開（`KB_VERBOSE=1`）印出字面路徑，一眼看到 `data\data/free/`。
- 定位 Windows 崩潰：mingw PE 帶 DWARF，`addr2line -e openkb.exe <fault VMA>` 直接給 `file:line`。Wine page fault 訊息給 `at address 0x14002A051`，PE 預設 base `0x140000000`。
- NULL 防護打最底層共用葉節點：根因 `KB_strlist_ind(NULL)` 一處 deref，修它一個保護所有呼叫端。資料缺失要一路 NULL-safe 回退到內建預設（`bounty.c` 表）或上游模組。
- Wine 下 `xdotool` 合成鍵常送不進 SDL app（事件轉譯）。改用引擎層證據判定：`FAILED TO OPEN=0`、模組數、`page fault=0`、log 進度。

## 方法

1. 驅動正常玩家路徑（非 debug hook、非顯式繞過旗標）：title、新遊戲、建角、進遊戲（看預設視角）、移動／轉向、踩事件、存檔、關窗離開、重開讀檔還原、戰鬥、物品／角色表、結局。用真實鍵序（`--keys`）加最小必要旗標。
2. 擷取玩家真的會看到的畫面（PNG）：
   - 一般狀態：引擎自身 `--dump`，配 `--dump-frame N`。
   - 偏移、縮放、真窗類：`xvfb-run` 跑 non-headless 加真窗截圖，或 non-headless `--dump`（經真實 renderer／logical-size）。
3. 判讀：目視每張截圖（視角、偏移、亂碼、文字、怪物），加機械檢查（存檔檔案落地且非空、讀檔還原隊伍與座標、全程不崩、退碼 0）。

### harness

火龍之戰版 `opendw_remake/tools/verify/game_tester.sh` 產出截圖藝廊與機械 PASS／FAIL。目視判讀由人或 agent 讀 PNG 完成。用 agent 當 game tester：派 sub-agent 跑 harness、逐張讀截圖比對期待視覺清單並回報問題。

```bash
run(){ DWR_SAVE_DIR=<可寫> SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy "$BIN" --bundle "$B" --mute "$@"; }
# 01 title / 02 建角 / 03 進遊戲預設視角 / 04 移動後 / 05 存檔落地 / 06 讀檔還原 / 07 戰鬥 / 08 物品欄 / 09 結局
# 05: rm save; run --keys S; [ -s "$SAVE" ] || FAIL "存檔壞"
# 06: run --load "$SAVE"; grep "load applied" || FAIL "讀檔壞"
# 04: cmp 03 04 相同則 FAIL「移動卡住」，且務必 --dump-frame 抓按鍵後幀，否則假性相同
```

### 判讀 checklist

- 進遊戲：第一人稱透視走廊（地板、天花、側牆收斂），不是俯視格盤或大地圖。
- 移動後：視角與牆面改變。撞牆則露出邊界但仍正常渲染。
- 文字：不截斷、不亂碼、CJK 銳利。
- 存檔：離開後檔案落在可寫目錄且非空，重開「繼續」回到原隊伍與座標。
- 戰鬥：怪物立繪、指令列、戰報。
- UI：無偏移、無黑邊吃掉內容，縮放後文字仍對齊像素層。

抓到的 bug 修完後重跑 game tester（不是只重跑 ctest），截圖確認再 commit。新發現的 bug 類別補進本 skill。

## [HARD] 自毀型流程

有些畫面按錯鍵就把遊戲弄死：年齡或密碼驗證答錯被踢出、dialog 選錯導致存檔覆寫或退出。對這種流程用 headless 盲注定時按鍵（xdotool 送 Return／字母）極脆弱，時序差一格就選到錯項。LSL1 年齡驗證繁中化曾撞十幾輪，Return 一按到年齡選單就選 under-15 被踢黑屏。

- 測前先問：被測畫面會不會 self-destruct on wrong input？會就不用盲注定時按鍵。
- 出路 (a)：找非破壞性入口（存檔直接進目標房、debug 換場、跳過該畫面的旗標）。
- 出路 (b)，更好：讓功能本身繞過破壞路徑，例如要略過驗證就直接跳門後房間，不模擬答對每題（見 `knowledge-base/retro-cht/retro-avg-taiwanese-localization/` 增量六）。
- 必須經過時，合成鍵注入優先於玩家真實鍵，且在畫面真正就緒（非片頭／過場）時才送。每步截圖確認狀態再送下一鍵。
- 自毀畫面難測常是「該換繞過方案」的信號，對應 `rules/40`。

## 來源

- 火龍之戰繁中 remake（2026-06）：玩家實機回報卡大地圖、沒 3D、不存檔，CI 全綠，據此萃取 game-tester 方法與 `game_tester.sh`。
- 御封戰將（openkb）繁中（2026-06）：GitHub issue 回報 Windows／macOS 選角後 `Critical Error: Unable to resolve DAT_*` 並閃退，Linux（native free／full）正常。三層根因（Windows MessageBox、NULL deref、相對路徑雙 data）只有 Wine、`KB_VERBOSE`、`addr2line` 才挖到。
