# Mega Drive 音樂擷取：從 ROM 產生逐首、可重現的 VGM／WAV

建立於 2026-08-13。來源：MM2 Mega Drive 版（`~/cht/mm2`）的實作與 vgmrips wiki。標「本機實測」的在這台機器上驗過，其餘標來源。

擷取分三環：觸發（逐首、可重現地讓某一首播出來，最難）、記錄（模擬器寫 VGM，且能在無 X 的容器自動開關）、轉檔（VGM 是暫存器寫入的時間序列，要另外合成）。不用「錄一段長的再切」：切點、循環點與淡出要手工判斷，重跑得不到同一份輸出。

## 1. 觸發

觸發點是「某個位址加一個值」，兩種驅動家族的判斷與 MM2 位址表見 `megadrive-architecture-re.md` §2。

- 傳編號的驅動：先掃 `move.b #imm,($A0xxxx).l`，再掃 `movea.l #$A00000,aN` 之後的 `move.b dM,$XX(aN)`，寫入值是變數的那一筆是曲目編號。
- 串流的驅動：寫 68k 那個「要播哪一首」的 RAM 變數，值是 ROM 絕對指標。MM2 是 `$FFCB62`（`-$37B0(a5)`），寫成任一個曲目位址，下一次 vblank 就淡出舊曲、換播新曲。

[HARD] 寫執行時記憶體，不改 ROM（原因見 architecture §6）。headless 環境用 GDB remote stub：

	?                     → S05，停在進入點（MM2 PC = 0x200）
	Z0,<vblank 音樂管理>,2 → 下中斷點（MM2 6cb02）
	c → 命中 → M <要播哪一首>,4:<曲目位址> → 連壓 40 幀
	m <正在播>,4          → 趁還停著驗證真的切過去（MM2 $FFCB5E）
	z0,<位址>,2 → $c#63   → 放行，這時才送錄音熱鍵

MM2 每幀把音量減 2，從 `$B0` 降到 `$58` 要 44 幀，壓不夠換曲不會完成。停在中斷點時模擬器不處理視窗事件，熱鍵送不進去，要先移除中斷點。stub 的其他坑見 `megadrive-blastem-dynamic-debug.md`。

## 2. 記錄：BlastEm 是唯一實用選項，但沒有 CLI

- 0.6.2 正式版錄不了 VGM，要 0.6.3 以上的 nightly（vgmrips wiki）。症狀是按 `m` 沒反應。
- 開關是熱鍵 `m`，按一次開、再按一次關。沒有命令列旗標，沒有 headless 模式。
- 輸出位置在 `default.cfg`：本機固定版 `vgm_path` 是 `$HOME`，`vgm_template $ROMNAME/%Y%m%d_%H%M%S.vgm`。
- [HARD] 關掉模擬器之前一定要再按一次 `m` 收尾。直接關會讓 VGM 的 EOF offset 沒寫進去，`vgm_ptch` 修不回來，那份錄音就廢了。
- ROM 檔名太長或含非 ASCII 會讓建檔失敗。容器裡一律把 ROM 複製成短的 ASCII 檔名。
- headless 化是 Xvfb 加 xdotool，與跑 DOSBox 當 oracle 同一套：起 `Xvfb :99`、跑模擬器、`xdotool key m`、等、`xdotool key m`、關。時間軸寫成參數，不寫死在腳本裡。

[HARD] 「VGM 錄得到」不能證明按鍵有效，原因與送鍵規則見 `megadrive-blastem-dynamic-debug.md`「送鍵」。

[HARD] 不要寫自己的 `blastem.cfg`。使用者設定檔整份取代內建 `default.cfg`，不是合併。只為設 `vgm_path` 寫兩行進 `~/.config/blastem/blastem.cfg`，會把整個 `bindings` 區塊蓋掉，`m ui.vgm_log` 失去綁定。症狀是模擬器正常跑、截圖正常、就是不產生 VGM，與「版本不支援」一模一樣。內建預設本來就是 `vgm_path $HOME`，把 `HOME` 指到可寫目錄就夠。真的要改設定時，複製 `default.cfg` 再改。

### 容器內的權限與相依坑（本機實測）

| 症狀 | 真因 | 修法 |
|---|---|---|
| `cp: cannot create regular file ...: Permission denied`，像 ROM 掛載錯 | `WORKDIR` 建的目錄是 root 的，`-u $(id -u)` 寫不進去。非 root 的 Xvfb 也建不出 `/tmp/.X11-unix` | `RUN mkdir -p /work /tmp/.X11-unix && chmod 1777` |
| BlastEm 啟動後隨即結束，像 ROM 載入失敗 | 它用 `fc-match` 找預設字型畫選單，找不到印 `Failed to find default font path` 後退出 | `fontconfig` 與 `fonts-dejavu-core` 兩個都要裝 |
| SDL 初始化直接失敗 | 沒有音效裝置 | `SDL_AUDIODRIVER=dummy`。VGM 取的是晶片模擬的暫存器寫入，dummy 不影響內容 |
| Xvfb 下畫面或 GL 出錯 | 沒有硬體 GL | `LIBGL_ALWAYS_SOFTWARE=1` |

替代路線：MAME 的 VGM mod（vgmrips wiki 有頁面）。MAME 可 `-video none -sound none` 真 headless，有 Lua（`-autoboot_script`）可腳本化「跑到第 N 幀、寫記憶體、開始記錄」。代價是自己維護 patched MAME，且 MD 驅動時脈精準度不如 BlastEm。先試 BlastEm，它的音訊精準度是社群公認基準。

## 3. 轉檔：VGM → WAV

轉檔就是重跑一次晶片模擬。用 ValleyBell 的 [libvgm](https://github.com/ValleyBell/libvgm) 的 `vgm2wav`（cmake 自己編，Debian 沒有套件）。版本要釘死，換晶片模擬版本會換音色。

	cmake -S . -B build -DCMAKE_BUILD_TYPE=Release \
	      -DBUILD_TESTS=OFF -DBUILD_PLAYER=OFF -DBUILD_VGM2WAV=ON
	cmake --build build --target vgm2wav      # 產物在 build/bin/vgm2wav
	vgm2wav --samplerate 48000 --loops 1 in.vgm out.wav

[HARD] `vgm2wav` 的輸出不是標準 PCM WAV。它寫 WAVE_FORMAT_EXTENSIBLE（格式碼 `0xFFFE`、`fmt` 區塊 40 bytes），取樣資料是 16-bit LE PCM，但很多解碼器只認格式碼 1：

- Python `wave`：`unknown format: 65534`
- Ebiten `audio/wav`：`wav: format must be linear PCM`

檔案聽起來完全正常，會被誤判成下游程式的 bug。修法是只重寫檔頭（44 bytes 標準檔頭加原封不動的 `data` 區塊），取樣點不動。真正的格式碼在 EXTENSIBLE 的 SubFormat GUID 前兩個位元組，要讀那裡確認是 PCM(1) 不是浮點(3)，浮點只改檔頭騙不過去。

## 4. 每首要保存的中介資料

- ROM 檔名與 SHA-256
- 模擬器名稱與版本（nightly 記 commit）
- 觸發步驟（記憶體位址與值，或按鍵時間軸）
- VGM 的 SHA-256、WAV 的 SHA-256
- 取樣率、聲道數、位元深度
- 錄製長度與循環點

沒有觸發步驟，下一輪要重猜。沒有雜湊，無法判斷重跑有沒有漂移。

## 5. 權利邊界

ROM、VGM、WAV 都是原版衍生物，不進版控、不進公開釋出包。公開的只能是「怎麼從自己合法持有的 ROM 產生這些檔案」的腳本與說明。網路曲庫（vgmrips、bandcamp 原聲帶）可以當交叉參考核對曲目數與曲名，不能下載來冒充自己的可重現輸出，授權狀態也不同。

## 6. 驗收：每一段都要有獨立的量測面（本機實測）

| 環節 | 判準 |
|---|---|
| 模擬器在跑、按鍵進得去、腳本走到目標畫面 | 見 `megadrive-blastem-dynamic-debug.md`「送鍵」「工具」的 `shot:` |
| VGM 是真的 | magic `Vgm `、YM2612 7670453 Hz／SN76489 3579545 Hz（NTSC MD）、總取樣數換算的秒數等於 timeline 給的秒數 |
| VGM 有內容 | 統計 `0x52`／`0x53`（YM2612 兩個埠）與 `0x50`（SN76489）的寫入筆數，不能是 0 |
| WAV 不是靜音 | 峰值與 RMS，且分段算 RMS，只錄到片頭的話後段是 0 |
| 下游吃得下 | 用目標程式自己的解碼器跑一次，不用別的播放器代替 |
