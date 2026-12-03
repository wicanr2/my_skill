# 推廣影片：配樂用原版，聲紋查證來源

製作或重出推廣影片，選換配樂、音效，比對音色時用。

> 出處：u1-cht 推廣片（2026-06-28）。用自寫 2-op FM 合成器逼近 FM Towns 音樂，音色不對；原版 CD-DA 早就抽好在 `u7-cht/u2-cht/build/music/track*.ogg`。

## `[HARD]` 用原版實際素材

- 配樂、音效取自原版真實音訊：CD-DA 音軌、用正確模擬器（Tsugaru、openMSX、MAME 等）錄到的晶片輸出、官方 OST。不用自寫合成器、TTS、AI 生成曲。
- 畫面用真實截圖與錄影，不用 mockup。
- 先找已抽出的音軌、錄音、OST；沒有就用模擬器有界錄製；真的找不到才回報由使用者決定，不自行合成頂替。

## `[HARD]` 音訊先查來源與技術訊號

- 來源：真實錄音、模擬器擷取、官方檔可信；自寫合成不可信。
- `ffprobe` 看時長、bitrate、聲道、取樣率。10 KB／53 s 的 ogg 近乎空白；真實 CD-DA 應為數百 KB 到 MB。
- 頻譜：單調方波或三角波是粗糙合成，豐富泛音是真實錄音。查 clipping、雜訊、DC offset。
- 溯源方法見 `62`。

## 著作權

原版音樂多屬他人著作權。本機保存與內部 demo 可用，素材與產出一律 gitignore。影片要公開時，混入前先提醒使用者，由使用者決定是否改用授權曲或自有版本。

製作流程見 kb `retro-cht/game-promo-video-ffmpeg/SKILL.md`，專案細節見各專案 `docs/promo-video-style.md`（若有）。
