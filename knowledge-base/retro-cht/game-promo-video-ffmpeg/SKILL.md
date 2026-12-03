---
name: game-promo-video-ffmpeg
description: 用 ffmpeg + ImageMagick（全 docker、無剪輯軟體、LLM 驅動）把老遊戲／remake／中文化專案的截圖與遊戲音樂合成 60–75 秒推廣短片 / trailer。含 ffmpeg zoompan 幀數爆炸、CPU 控制、MIDI+SoundFont 離線抽樂（fluidsynth）、滑鼠驅動遊戲改靜態截圖、docker 字型／ImageMagick policy 等地雷。觸發：「做推廣片/trailer/宣傳片」「把截圖+配樂合成影片」「ffmpeg 做投影片」「Ken Burns」「遊戲介紹影片」「promo video」「影片 CPU 跑太兇/卡住」「抽遊戲配樂當 BGM」。配樂用原版真實素材的 [HARD] 見 rules/93。
---

# 腳本化遊戲推廣片合成

全程 docker、可重跑、可 CI，LLM 看算繪幀迭代。配樂與畫面必須用原版真實素材，[HARD] 在 `rules/93-promo-video-original-assets.md`。pipeline 總覽見各專案 `docs/llm-promo-video-pipeline.md`（u1-cht 起源）。

## 三段 pipeline

1. 擷取：截圖、錄影、音樂。
2. 素材：標題卡、字幕卡，程序生成。
3. ffmpeg 合成：投影片、字幕、轉場、配樂。

每段一支腳本，輸入輸出是檔案。設計 token（色票、字體、母題）放 `make.sh` 最上面，換遊戲只改那幾行。

## 地雷

### 1. [HARD] zoompan 幀數爆炸

- 症狀：合成卡數分鐘，CPU 100%，容器不結束，output 空白。6 秒一段曾燒滿 CPU 8 分鐘。
- 真因：`-loop 1 -t $S -i img` 加 `fps=$FPS,...,zoompan=...:d=$((FPS*S))`。`fps`（或 `-loop 1 -t`）先產生 `FPS*S` 個輸入幀，zoompan 的 `d` 是「每個輸入幀」輸出 d 幀，總計 `(FPS*S)²`，6 秒 25fps 約 22500 幀。
- 預設修法：不用 zoompan，靜態圖加淡入淡出。

  ```bash
  ffmpeg -y -loop 1 -i "$IMG" -t "$S" -r $FPS \
    -vf "fade=t=in:st=0:d=0.5,fade=t=out:st=$(awk "BEGIN{print $S-0.5}"):d=0.5,format=yuv420p" \
    -threads 2 -c:v libx264 -preset veryfast -pix_fmt yuv420p "$OUT"
  ```

- 要動態才用 zoompan：餵單一輸入幀，`d` 為總幀數，用 `-frames:v` 收。不放前置 `fps`，不在 `-i` 前用 `-t` 限輸入。

  ```bash
  ffmpeg -y -loop 1 -i "$IMG" \
    -vf "zoompan=z='min(zoom+0.0006,1.06)':d=$((FPS*S)):s=${W}x${H}:fps=$FPS,fade=...,format=yuv420p" \
    -frames:v $((FPS*S)) -threads 2 -c:v libx264 -preset veryfast "$OUT"
  ```

- 先用靜態版確認流程通，再決定要不要動態。

### 2. CPU 控制

- `docker run --cpus=2`；ffmpeg 全加 `-preset veryfast -threads 2`。
- 預建工具 image，不每次 apt：Dockerfile 裝 `ffmpeg imagemagick fonts-noto-cjk fluidsynth`。
- `timeout` 包住 `docker run`，用 `--name <專用前綴>-…`，跑壞只停自己的容器。

### 3. 配樂取得

MIDI + SoundFont 的遊戲（如 Ebiten/Go 引擎）不 live 錄：Ebiten 非 SDL，沒有 `SDL_AUDIODRIVER=disk`，xvfb 又沒音效卡。離線抽加 fluidsynth 算，可重現、音色一致：

1. 用引擎自己的 reader 把曲目 XMI/MIDI 抽成標準 `.mid`。例：`xmi.ReadMidiFromCache(cache,"music.lbx",idx)` 接 `smf.WriteFile("x.mid")`。先找標題曲 index，如 MoM 的 `SongTitle=104`。
2. 用遊戲實際載入的同一顆 SoundFont（`TimGM6mb.sf2` 等）：`fluidsynth -ni -F title.wav sf.sf2 title.mid`（容器內 `apt install fluidsynth`）。

SDL 遊戲錄實機：`SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=cap.raw ./game`，再 `ffmpeg -f s16le -ar 44100 -ac 2 -i cap.raw out.wav`。兩個雷：

- `SDL_DISKAUDIODELAY=0` 是全速輸出、非即時：55s wall-clock 可灌出數小時、數 GB 的音訊。錄完掃描整段找有聲窗（逐 30s 跑 `ffmpeg volumedetect` 看 `mean_volume`，不假設音樂在前 N 秒；實例：前 80s 全 -91dB，音樂在 7900s 之後），截 60–75s 當 BGM，再刪大檔。
- 音樂驅動要明確指定，否則靜音：headless 預設可能選 null MIDI，只有稀疏 sfx。ScummVM AGOS 要 `-e adlib --music-volume=255`。

驗證：`ffmpeg -i x.wav -af volumedetect -f null /dev/null`，`mean_volume` / `max_volume` 非靜音、無 clipping、時長對。其餘查證見 rules/93。

### 4. 截圖

- 先用專案既有截圖庫（中文化專案的 `docs/img/` 通常有 20+ 張），夠就不重錄。
- 鍵盤驅動遊戲：`xdotool key` 編排可錄 live。滑鼠驅動（選單、法術書、城市畫面）：xdotool 點座標脆，改靜態截圖加 Ken Burns / fade。要新截圖就加極簡 render harness（SHOT/第 N 幀存 PNG）。
- 截圖保留遊戲原色，只在合成時加金框。

### 5. docker 內字型與 ImageMagick policy

- `fonts-noto-cjk` 只有 Regular / Bold 的 `.ttc`，沒有 Medium/SemiBold。用前 `ls` 確認路徑，否則 `convert` 報 `unable to read font`，整段無輸出。
- ImageMagick 預設 policy 可能擋 `@`/URL 讀檔：`sed -i 's/rights="none" pattern="@\*"/rights="read" pattern="@*"/' /etc/ImageMagick-6/policy.xml`（只讀本地檔仍安全）。
- 中文字幕用襯線（Noto Serif CJK）較有質感，西方奇幻尤其（黑體有手遊味）。

### 6. 配樂比影片短，`-shortest` 砍掉結尾卡

- 症狀：影片加內容撐到 50 秒以上後，`ffprobe` 的視訊、音訊長度都變成配樂長度，結尾卡不見。
- 真因：舊寫法 `[1:a]atrim=0:$DUR ... -shortest` 的 `atrim` 無法把 44 秒音樂延長到 51 秒，`-shortest` 以較短的音軌為準，連影片尾端一起截掉。
- 修法：先 `aloop=loop=-1:size=<大數>` 無限循環配樂，再 `atrim=0:$DUR`，拿掉 `-shortest`。改完用 `ffprobe -select_streams v/a` 確認兩者等於分鏡總長。

## 合成骨架

- 字型：`/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc`（標題）、`NotoSerifCJK-Regular.ttc`（字幕）。解析度 `W=1280; H=720; FPS=25`。
- 截圖頁：截圖 `-resize x576` 加 3px 金框置中，底部 `-draw "rectangle 0,640 ${W},720"` 填 `#000000aa` 做字幕條。
- concat 與鋪配樂：

```bash
ffmpeg -y -f concat -safe 0 -i list.txt -threads 2 -c:v libx264 -preset veryfast -pix_fmt yuv420p silent.mp4
DUR=$(ffprobe -v error -show_entries format=duration -of csv=p=0 silent.mp4); FO=$(awk "BEGIN{print $DUR-3}")
ffmpeg -y -i silent.mp4 -i /music/title.wav \
  -filter_complex "[1:a]aloop=loop=-1:size=2000000000,atrim=0:$DUR,afade=t=in:st=0:d=2,afade=t=out:st=$FO:d=3[a]" \
  -map 0:v -map "[a]" -threads 2 -c:v libx264 -preset veryfast -c:a aac -b:a 192k -movflags +faststart promo.mp4
```

- 跑法（限 2 核）：

```bash
timeout 1800 docker run --rm --network none --cpus=2 --memory 4g --pids-limit 256 \
  --log-opt max-size=10m --log-opt max-file=3 -u "$(id -u):$(id -g)" \
  -v $PWD/img:/shots:ro -v $PWD/music:/music:ro -v $PWD/out:/out \
  -v $PWD/tools:/tools:ro game-video:1 bash /tools/make_promo.sh      # 工具 image：docker build -t game-video:1 docker/video
```

## 迭代與節奏

- 合成後 `ffmpeg -ss <t> -i promo.mp4 -frames:v 1 f.png` 抽 3–4 幀讀圖，查標題糊否、字幕被裁、配色、黑邊（滿版 vs 中央小圖）、節奏。深底上的暗紅副標常偏暗，改鎏金或米白。
- 前段慢（標題 6s），亮點段 6–8s/張，結尾留長音，整片 60–75s。
- 標題鎏金浮雕三層（暗金陰影、主金、高光），不用螢光黃。配樂淡入 2s、淡出 3s。

## 片內版面變化

單一「漸層底 + 置中小截圖 + 底部字幕」重複 12 段會很單調。準備 5–6 種版面輪流用：

- 分幕配色：依敘事段落換背景（intro 紫、問題暗紅、解法青綠、展示、結尾金），同一 `bg()` 吃 `theme` 參數。
- 滿版截圖 `slide_full`（`-resize WxH^ -extent` 填滿加下三分之一字幕條）與框內截圖 `slide_frame`（金框置中）交替。
- 大引號對白卡 `dcard`：左對齊、巨型半透明引號、場景標，與置中標題卡 `card` 明顯不同。可附英文原文小字（中文大、英文小灰）。
- 前後對比 `split_ba`：左右分割（中文 | 英文，中間金色 F8 與 ◀▶），適合「切換」類功能。
- 一兩段 Ken Burns 穿插在靜態之間（單幀安全法，見地雷 1）。

驗收：抽 4 幀做 montage，四格長得都一樣就回去換版面、配色。

## 片間差異：每片一個 theme

鐵則：設計 token 不沿用上一部片的。開拍前從遊戲本身萃取，產出這部片專屬的 `theme.sh`。

| Token | 來源 | 萃取法 |
|---|---|---|
| 背景漸層兩端色 | 實機截圖的 dominant colors | `convert shot.png -resize 100x100 -colors 8 -depth 8 -format %c histogram:info:- \| sort -rn`，取像素數多且最暗者為深端，次暗為淺端 |
| accent 色（標題、框線） | 遊戲 UI / logo 強調色 | 同上取飽和度最高者，或吸 logo 主色 |
| 文字色 | 截圖中的字幕或亮色 | 取最亮的非白色，確保對比夠 |
| 標題字體 | 文類與時代 | 西方奇幻 Serif；科幻、賽博 Sans 或等寬；日系、童話 圓體；軍事 heavy Bold；喜劇 Serif 加傾斜註記 |
| 版面母題 | 遊戲 UI 元素 | 羊皮紙捲軸、魔法陣、軍規檔案框線、CRT 掃描線、石雕邊框，用 IM 畫進 `bg()` / `card()` |
| 節奏 | 文類 | 喜劇 4–5s 快切加對白卡；史詩 7–8s 長鏡頭；恐怖變速（長靜加短突） |
| 轉場 dip 色 | 主題色 | dip-to-color 用背景深端色，不一定過黑 |

`theme.sh` 由合成腳本 `source`：`THEME_NAME`（錨定決策，如「羊皮紙與墨水」）、`BG_DEEP`、`BG_LITE`、`ACCENT`、`TEXT`、`DIM`、`FONT_TITLE`、`FONT_BODY`、`PACE_CARD`、`PACE_CLIP`、`MOTIF`。

敘事骨架選一個與上一部不同的：

| 骨架 | 結構 | 適合 |
|---|---|---|
| A 工程敘事 | 問題、解法、證據、CTA | 中文化、修復類（Simon 用過） |
| B 世界觀巡禮 | 場景輪播加一句世界觀 | 畫面美、地圖大 |
| C 對白精選輯 | 對白卡為主、截圖為輔 | 喜劇、文字冒險 |
| D 前後對照 | 原版與新版 split 或交替 | remake、HD 化、漢化 |
| E live 混剪 | 實機錄影為主角、字卡穿插 | 有 x11grab 錄影 |

差異化驗收：

- 開拍前寫下與上一部片至少 3 項差異（配色來源、母題、節奏、敘事骨架任選）。
- 完成後新舊兩部各抽 4 幀 montage 並排看，認不出是兩部不同的片就失敗，回去換 theme。
- 反例：MoM（深紫鎏金）之後 Simon 沿用紫金模板，被使用者點名「千篇一律」。Simon 該用羊皮紙暖木色、快切、對白卡為主（骨架 C/E）。

## 來源

- 魔法師西蒙（Simon）CD×Floppy 融合繁中推廣片 2026-07：多版面破除單調；SDL `disk` 錄原版 AdLib 音樂（`-e adlib`）。
- 工作魔法大帝（Master of Magic）繁中推廣片 2026-06-28：zoompan 燒 8 分鐘 CPU，改靜態 + fade；配樂用 `music.lbx` XMI #104 + `TimGM6mb.sf2` 以 fluidsynth 離線算。
- 相關：`rules/93-promo-video-original-assets.md`、u1-cht `docs/llm-promo-video-pipeline.md`、`knowledge-base/retro-cht/retro-game-playtest`。
