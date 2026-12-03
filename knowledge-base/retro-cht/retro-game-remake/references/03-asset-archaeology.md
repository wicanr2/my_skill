# 03 · 美術／音訊考古（FM Towns 等）

FM Towns 日版（1990 前後）常彩色重畫加 CD 音樂，是素材富礦。先確認該作哪些版本存在，不硬補不存在的版本。

## FM Towns 圖檔 `.TIF`

- GRAPH/*.TIF 是 FillOrder=2（LSB-first 位元反轉）的 TIFF。
- header 謊報尺寸，實際資料自 offset 512 起。
- sprite 用偶數 nibble（= index×2），8 色調色盤。
- 標準 TIFF 解碼器會解錯，要自寫（套 bit-reverse 表）。

## FM Towns 音樂與音效

從合集 CD 映像（`.cue`／`.img`）與執行檔抽。

- **CDDA**：CD 上的 audio track（合集常 U1／U2／U3 共用）。用 cue 的 MSF 算 byte offset（sector 2352B）切 raw PCM，轉 WAV 再 ogg。哪軌對應哪場景要靠 RE exe 或 emulator 觀測加影片比對，短軌常是標題或 jingle。
- **CDDA 觸發**：protected-mode（RUN386／MetaWare）程式經 INT 93h（CD-BIOS）反射呼叫。`0x93` 是傳給「模擬 real-mode INT」服務的 data 參數，不是字面 `int 0x93` 指令，全檔搜 `CD 93` 只會中 Shift-JIS 文字。播放鏈：場景 id → 表 → bgm_idx → MSF 表 → CD 音軌。觸發點在標題與結局函式（引用 `*TITLE*.TIF` 與結局文字）。
- **遊玩音樂是 EUP**：FM Towns EUPHONY 序列，`/SOUND/*.EUP` 加 `*.FMB` 音色庫，檔名即場景（MAP／TOWN／DUNGEON／OSIRO）。算繪用 `gzaffin/eupmini`（EUPPlayer，作者 Hayasaka）：`eupplay -o out.wav X.EUP`。
  - 新 g++ 的 build patch：每個 `.hpp` 補 `#include <cstdint>`；`mapTrack_toChannel` 前加 `if(ch>=0)` 跳過未用軌（0xff，否則 assert）。
  - 遊戲 EUP 常缺 header 欄位：`0x6E2` 寫 FMB 名、`0x6D4` 寫 `fm_midi_ch=00 01 02 03 04 05`，FM 裝置才會監聽。
  - 已知：eupmini 的 FM 合成對某些純 FM 檔輸出靜音（U2 如此；含 PCM 的 WANDER 正常）。最可靠是改用 emulator（Tsugaru）逐場景錄音。
- **音效 `.SND`**：RF5C68 PCM，8-bit sign-magnitude（bit7=符號，0x00 與 0x80 皆靜音）。標頭 0x20B（名@0、PCM 長度@0x0c），PCM@0x20。轉 signed16 WAV。取樣率不在標頭明欄，預設試 8000Hz 再耳驗。

## ISO9660 手抽（容器無 isoinfo／pycdlib）

track01 = MODE1/2352，每 sector 取 offset 16 起 2048B 組成 ISO，再解 PVD@sector16、root dir record@offset156，遞迴走目錄。

## tileset

- 多平台 tileset 做成可切換（G 鍵循環），參考 u3-cht 的具名 tileset 清單。
- 引擎 tileset 用水平 strip，由 strip 高度推 tile size：16=EGA、32=FM Towns。32×32 sprite 用原生尺寸不縮。
- 版權音訊與美術一律在 build/ 下 gitignore，不入公開包（見 `06-packaging.md`）。
