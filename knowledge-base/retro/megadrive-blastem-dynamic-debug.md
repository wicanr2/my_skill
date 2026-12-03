# Mega Drive 動態除錯：BlastEm GDB stub 實務

動態除錯只回答「執行時實際發生什麼」。靜態問題（某段碼的執行條件、表的內容、欄位語意）用 IDA 處理，不用動態手段重做。靜態架構與表的形式看 `megadrive-architecture-re.md`。

數值（位址、SP 區間、case 編號）取自《Might and Magic II》Mega Drive 版（MM2）實測，換一片要重量。工具腳本 `tools/md_trace.sh`、`tools/md_town_route.py` 在 `~/cht/mm2`。

## 工具

固定版環境 `mm2-blastem:0.6.3-pre-732f5689d438`（`docker/blastem/`）：

    md-trace <rom> --break 0xADDR:名稱 [--break …] \
        [--keys "wait:8;key:l;wait:4;key:Up;wait:1.1;shot:x"] \
        [--timeline "key:Return;wait:1;key:Down"] \
        [--ignore-d0 0,1,9,c] [--arg-str N] [--skip N] [--max-hits N] \
        [--exit-after 秒] [--log /out/trace.txt]

- 每次命中記錄中斷點名稱、PC、回傳位址（誰呼叫的）、d0–d2。`--arg-str N` 把第 N 個堆疊參數當字串指標讀出。靜態只知道「有 39 個呼叫端」，回傳位址才知道「站在旅店裡跑的是第幾個」。
- `--keys` 是真實時間推進的按鍵腳本（背景執行緒），支援 `key:`、`wait:`、`shot:`。`--timeline` 是命中驅動。中斷點很稀疏時只能用 `--keys`，命中驅動的腳本會停在第一格。
- `shot:` 是驗收面：零命中時，它分辨「這段程式沒被執行」與「按鍵腳本沒走到那個畫面」。每一個結論都要配一張截圖。
- 從 host 跑：`tools/md_trace.sh /out/trace.txt --break ... --keys "..."`。
- 要自己寫 RSP 互動時 import `/usr/local/bin/rsp.py` 的 `Rsp`。

跑法（Xvfb 必須先起來，ROM 要複製成短的 ASCII 檔名）：

```bash
docker run --rm --network none --memory 2g --cpus 2 --pids-limit 512 \
  --log-opt max-size=10m --log-opt max-file=3 \
  -u "$(id -u):$(id -g)" -e HOME=/work/home -e SDL_AUDIODRIVER=dummy \
  --entrypoint sh -v "$PWD/workplace/genesis:/rom:ro" \
  -v "$PWD/workplace/genesis/out:/out" \
  mm2-blastem:0.6.3-pre-732f5689d438 -c '
mkdir -p /work/home; Xvfb :99 -screen 0 640x480x24 -nolisten tcp & sleep 1
export DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1
cp "/rom/<ROM 檔名>" /work/rom.md
python3 -u /usr/local/bin/md-trace /work/rom.md --break 0xB620:選曲 --max-hits 20'
```

## 送鍵：三個獨立的坑，症狀都是「按了沒反應」而畫面正常

1. 一律走 XTEST，不加 `--window`。`xdotool key --window <id>` 是 XSendEvent 合成事件，BlastEm 的手把輸入收不到。UI 熱鍵（`m` 錄 VGM）收得到，所以「VGM 錄得到」不能證明按鍵有效。
2. 按住時間要落在窄區間。`xdotool key` 的按下與放開幾乎同時，遊戲每幀只 poll 一次會漏掉。按 ≥0.15 秒又會被選單當長按重複觸發，勾選被切兩次等於沒按。實測 0.08 秒穩定。
3. 按鍵對應看 `/opt/blastem/default.cfg`。方向鍵＝十字鍵、`Return`＝Start、`a`/`s`/`d`＝A/B/C、`m`＝VGM 開關。`z` 是 `ui.sms_pause`，不是 A 鈕，按下去是模擬器層暫停，後面整串腳本失準。MM2 的確認鍵是 C 鈕（`d`），不是 Start。

判準：送 `Down` 看選單游標有沒有移動，而且只移動一格。

## 導航：用狀態檔，不用計時堆

停在中斷點時模擬器時間是凍結的，按鍵腳本靠計時推進，命中越多漂移越大，同一份腳本在有無中斷點時會走到不同畫面。

- 路徑只走一次，用 `key:grave`（`ui.save_state`）存成狀態檔（`blastem_run.sh` 會把 `/out/blastem-state/` 同步回來），之後每次追蹤用 `key:l` 載回。開機到城鎮從 75 秒降到 9 秒，且可重現。
- 狀態檔與 SRAM 在 `$HOME/.local/share/blastem/<ROM 名>/`，容器跑完要同步回 host。
- 城鎮走法用 `tools/md_town_route.py`：從 DOS 版 `MAP.DAT` 的牆位元（每格四個方向各一個位元）BFS 算最短路，直接輸出按鍵腳本。MM2 兩個平台共用地圖佈局，六個設施入口座標吻合。
- 每幀都呼叫的查詢型 case 用 `--ignore-d0` 濾掉，否則每次停下都是一輪 RSP 往返，模擬被拖慢到按鍵腳本失準，log 也被淹掉。

## 四個會靜默失敗的地方

1. 第一次 `cont()` 要等 8 秒以上（開機到第一個中斷點）。逾時設 5 秒會在第一次放棄，看起來像「中斷點沒命中」。
2. 放行要送合法封包 `$c#63`，裸的 `c` 位元組會被 stub 忽略，模擬器一直停著。
3. stub 不回應 raw `0x03` 非同步中斷，送了永遠等不到回覆。放行之後停不下來，只能等下一個中斷點命中。要讀的狀態都在放行前讀完。
4. BlastEm 原生除錯器 `-d` 在容器裡不能用：它靠 `termhelper` 另開終端機視窗，headless 環境會靜默地不進除錯器。一律用 `-D`（GDB stub）。

## [HARD] 不改 ROM

原因與 MM2 的完整性檢查（`sub_BFC28`）見 `megadrive-architecture-re.md` §6。

「改一個位元組會怎樣」的實驗用 `--poke 位址=長字` 改模擬器記憶體，在進入點停著時寫並自動回讀驗證（`M` 封包位址算錯照樣回 `OK`）。MM2 實測把涵蓋範圍內的長字 +1：累加值剛好 +1、走死迴圈、截圖全黑，三層互相獨立。

## 回報紀律

- 「有輸出」不等於「有在跑」，宣稱「跑起來了」要有截圖或中斷點命中當證據。停機時 VGM 照樣有輸出的例子見 `megadrive-architecture-re.md` §6。
- 零命中之前先做正對照，見 `megadrive-architecture-re.md` §5。
- 分開寫「觀察到什麼」與「推論什麼」，並標推論等級（`已證實`／`強推論`／`假說`／`未知`）。觀察附中斷點命中的原始行。
- 推不出來就說推不出來並說明卡在哪，不用「聽起來像」「看起來像」補結論。音樂與場景對照一律用反組譯推，不用人耳。
- 專案進度（哪些 case、呼叫端、位址已解掉）讀 `~/cht/mm2/docs/research/md-re-status.md`，不放知識庫。

## 長路徑用 `md-walk`，不要盲打

- 沒有一個按鍵在兩種狀態下都安全：`d`（C）有對話框時是「確認」，沒有對話框時是「開啟指令選單」，選單一開後續方向鍵全變成選單導航。指令選單不是按 `s` 關掉，要選到最後一項 `Cancel`。
- 判斷狀態用堆疊指標，不去 RAM 找旗標：那一帶本身就是堆疊，逐位元組差分會找到一堆「完美」的假旗標。各狀態的 SP 區間每片不同，先實測再寫進該專案文件（mm2 的在 `~/cht/mm2/docs/research/md-re-status.md` 與 `tools/`）。
- SP 給的是深度不是語意：圖片事件與旅店登記提示可能同一段，盲送確認在前者安全、在後者等於答「是」。只在純文字訊息那一段自動確認，其餘停下來報 SP。
- 路線要閉迴路：每步用隊伍座標與朝向核對期望值，對不上當場停。起點差一格，整條路線就會走進別的設施。
- `md-walk`／`md-ram-diff` 靠 vblank 中斷點當單步，模擬器多半凍著，按住手把要用模擬幀數算，真實時間按住 0.08 秒等於零幀。`md-trace` 相反（模擬器多半在跑），用真實秒數。
