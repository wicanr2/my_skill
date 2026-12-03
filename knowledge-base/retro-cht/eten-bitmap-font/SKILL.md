---
name: eten-bitmap-font
description: 老遊戲繁中化的點陣字形來源：以倚天中文系統(ETEN 3.53)原生點陣字為首選，並涵蓋把 TTF/TTC 烘成小點陣的做法。涵蓋 stdfont.15/spcfont.15/ascfont/STD.24x(ETUNPACK 壓縮)的檔案格式、Big5 分區索引公式、與專案自訂碼表(cht_codec)對接、字模尺寸與排版格解耦。觸發：「用倚天字形/ETEN 字型」「老遊戲中文化要原味 DOS 點陣字」「16×15 / 24×24 CJK 點陣字來源」「stdfont.15 / spcfont.15 / STD.24M 怎麼解」「Big5 點陣字抽字烘 fnt」「標點變成別的字型/fallback」「TTF/TTC 烘成點陣字」「字烘出來糊掉/黏連/破碎」「點陣字要調多大字級/閾值」「這個字型能不能用在遊戲裡」。retro CJK 中文化的字形預設來源：16×15 與 24×24 都優先用倚天，不用 WQY/TTF rasterize。
---

# 倚天點陣字(ETEN)當 retro 中文化字形來源

倚天原生點陣是為 12-24px 手工調的，比 TTF rasterize(縮小會糊、筆劃比例不對)更接近 1990s DOS 中文遊戲的樣子。

## 檔案格式(ETEN 3.53 光碟，已實測)

| 檔案 | 內容 | 尺寸 | stride | 字數 | 狀態 |
|---|---|---|---|---|---|
| `STDFONT.15` | 漢字區 | 16×15 | 30 B | 13094 | 裸格式 |
| `SPCFONT.15` | 全形符號/標點 | 16×15 | 30 B | 408 | 裸格式 |
| `SPCFSUPP.15` | 符號補充 | 16×15 | 30 B | 365 | 裸格式 |
| `ASCFONT.15` / `.24` | ASCII 半形 | 8×15 / 16×24 | 15 / 48 B | 256 | 裸格式 |
| `STD.24M/K/L/R/B/S` | 24 點漢字，六種字體(明/楷/隸/圓/黑/宋) | 24×24 | 72 B | 13094 | ETUNPACK 壓縮，需解 |

點陣佈局：每列 `(W+7)/8` bytes，MSB-first，由上而下。`stride = rowBytes × H`。

### Big5 分區索引(非線性)

```python
def raw(hi, lo):                       # Big5 → 線性序號
    return (hi-0xA1)*157 + ((lo-0x40) if lo < 0x7F else (lo-0x62))

LAST_SPC    = raw(0xA3,0xBF)           # 符號區尾 = 407
BASE_A440   = raw(0xA4,0x40)           # 漢字區起點
LAST_COMMON = raw(0xC6,0x7E)           # 常用字尾
BASE_C940   = raw(0xC9,0x40)           # 次常用起點
N_COMMON    = 5401

r = raw(hi, lo)
if   r <= LAST_SPC:    idx = r;                             font = SPCFONT   # 符號區
elif r <= LAST_COMMON: idx = r - BASE_A440;                 font = STDFONT   # 常用字
else:                  idx = N_COMMON + (r - BASE_C940);    font = STDFONT   # 次常用
```

驗證 oracle：`STDFONT.15` 的 `idx=0` 必須是「一」(一條橫線)，「中」(A4A4)、「猴」(B555) dump 成 ASCII art 必須可辨識。先過這關再往下做，否則整批字整體偏移(症狀：有字但都不對)。

### 雷
- `STDFONT` 只有漢字(從 A440「一」起)，不含 A140-A3BF 的全形標點。只帶 STDFONT 烘字，`，。！？「」『』（）《》～` 全落到 fallback 字型。一定要一起帶 `SPCFONT.15`。MI2 實測 2430 字：漏帶時 19 字 fallback，帶了只剩 `嘞 嗬 酞` 3 字(0.12%)。
- Python `big5` codec 對不上的字要手動映射。`～` U+FF5E vs U+301C 有歧義，`ch.encode('big5')` 丟例外：`MANUAL_BIG5 = {"～": b"\xa1\xe3"}`。
- Big5 沒有的字(簡體字、罕用字)才用 TTF(WQY)烘同尺寸補。fallback 數量是品質指標：大批字掉進 fallback，先懷疑索引公式或漏帶 SPCFONT。

## 與專案自訂碼表對接

倚天字型以 Big5 排列，中文化專案的 `.fnt` 常以自訂碼表排列(如 `cht_codec`：字按出現順序連續配碼位)。兩者是不同碼空間，必須逐字轉換：

```
碼表的字(Unicode) → encode Big5 → 倚天 idx → 取 glyph → 寫進該字在自訂碼表碼位對應的 offset
```

絕不可用 `bytes([lead,trail]).decode('gb2312'/'big5')` 反推字元(把自訂碼位當標準編碼解讀)，整批會錯位成亂碼。

## 字模尺寸與排版格解耦

- 排版格寬固定為原版邏輯字寬(SCUMM ZH_CHN `kCJKLogicalWidth = 12`)，斷行與游標推進一律用它。換任何字模都不破版、不疊字。
- 字模在格內置中：`ox = (cellW - glyphW)/2`、`oy = (cellH - glyphH)/2`(`cellW = 12 × multiplier`)。24×24 時 ox/oy=0，16×15 時各 +4。

| 字模 | 畫布 | 佔畫面 | 觀感 |
|---|---|---|---|
| 12×12 | 320 | 3.75% | 原版基準(糊) |
| 24×24 | 640 (2×) | 3.75% | 與原版同大、細節 2× |
| 16×15 | 640 (2×) | 2.5% | 比原版小 1/3，原味 DOS 點陣 |

要「和原版一樣大又清晰」選 24×24，要「原汁原味 DOS 點陣」選 16×15。不要把 16×15 硬放大成 24(非整數倍放大點陣字必醜)。畫布策略見 `rules/81-retro-cjk-hires-canvas.md`。

### 15 點只有一種字體
倚天光碟的 15 點只有 `STDFONT.15`(明體、偏細)，六種字體只在 24 點。想要 16×15 的粗體：
1. 程式 embolden(推薦)：每列與左移一格 OR，筆劃水平膨脹 1px。複雜字仍保持原生手工結構。
2. 把 24 點黑體縮到 16×15(較差)：`Image.BOX` 加閾值二值化，thr≈0.45 最均衡(0.35 太黏、0.55 筆劃斷裂)。簡單字(妳/我/得)可，筆劃多的字(鬱/體/幫/覺)黏連成塊。
   - 根因：24×24 有 576 格，16×15 只有 240 格，少 58% 資訊量。原生 15 點是人工簡化重排筆劃，機器縮放只能硬砍像素。
   - 通則：手工小尺寸優於大尺寸機器縮小。縮放後別再加粗。

## 非倚天字體：TTF/TTC 烘成小點陣

通用腳本 `build_ttf_font.py`：`TTF=… INDEX=0 SIZE=24 PT=21 THRESH=180`。TTF 走 Unicode 渲染，不需 Big5 索引轉換，也無 Big5 缺字問題。

1. 為該尺寸設計的點陣字優於向量字縮放：同樣粗黑體，倚天黑體清楚，華康超圓體整片黏死。
2. [HARD] 鏤空/漸層裝飾字體二值化必死：海報體「半天水」、新潮體「波浪」的鏤空變孔洞，成破碎雜點。是字體本質不適合，不要調參。
3. 字級 `PT` 與閾值 `THRESH` 一起調，方向相反：粗字體字級調小、閾值調高，讓筆劃間留出間隙。華康少女 24×24：`pt23/thr110` 糊成一片，`pt21/thr180` 清爽可讀。

- [雷] TTC 要選等寬 face：`ImageFont.truetype(p,size,index=i).getname()` 確認。用 `DFGirlW7-B5`，不用比例式 `DFPGirlW7-B5`，否則字寬不一、排版歪。
- [雷] 有些字型檔 FreeType 渲染不了：徵兆是 `getname()` 回 `(None,None)` 且連 latin `A` 都是 0 個亮點(換 Big5 碼點一樣)。檔案格式異常，先用 fontforge 轉檔。一次渲染測試即可判斷，不要當編碼問題深挖。
- 適配性：筆劃均勻實心的字體(明體/黑體/圓體)適合 24×24。圓潤粗筆劃(少女體/超圓體)24×24 勉強、16×15 必糊。裝飾鏤空(海報/波浪)與篆書只能當標題。

## ETUNPACK(24 點字型的壓縮殼)

`STD.24M/K/L/R/B/S` 是 `ETUNPACK V1.00` 壓縮檔，解開後 `13094 × 72 = 942,768` bytes(同樣的 Big5 分區索引)。解壓器 `etunpack.py`(純 Python，約 3 秒)。格式從光碟內 `FILES/ETUNPACK.EXE`(MSC 6.0，未加殼)反組譯還原，以 dosbox 跑原版 EXE 當 oracle 交叉驗證到 byte-identical。

- 檔頭：`0x00` magic `"ETUNPACK V1.00"`；`0x10` u32LE = 目錄位置(0x20)；`0x14` u32LE = 碼流起點(0x40)。目錄項 `+0x04` 為 12-byte 輸出檔名；`+0x12`/`+0x13` 為差分還原的起訖「列」。
- 碼流：三棵靜態 Huffman 樹(樹形描述在前：每 symbol 給 5 bits 碼長 L，L>0 再給 L bits 碼)。每字 72 bytes，第 `i` 個 byte 用第 `i mod 3` 棵樹解碼，把 24×24 的三個 byte column 分開建模。
- 還原：列間 XOR 差分，`for i in range(start*3, end*3): g[i+3] ^= g[i]`。位元序 MSB-first。無 LZ/RLE，純 Huffman 加列預測(657KB → 942KB，5.57 bits/byte)。
- [雷] header 的 `0x12/0x14/0x16` 是 XOR 差分套用的列數(明/圓/黑=22、楷/宋=20、隸=18)，對應該字體實際字面高度，不是壓縮參數。
- [雷] `STD.24L`(隸書)這份 ISO 的資料本身是壞的：碼流在第 12,665 字用完，尾端 430 字是垃圾(原版 EXE 讀過 EOF 拿 buffer 殘值充數)。其餘五種正常，實務用明體 `STD.24M`。

## 接到 SCI0 引擎的三個 advance(KQ1)

同一引擎內不同路徑需要不同的 advance 與繪法，混用會出現「選單字被削掉右邊」或「狀態列字被裁掉上下」：

| 路徑 | advance | 繪法 | 原因 |
|---|---|---|---|
| 選單(低解析) | 16 | `drawBig5Char` 寫 visual buffer | `drawBig5Char` 依 width 參數裁切，傳比 16 小的值會削掉右邊。highlight 的 invert 走 visual buffer，只寫 display 的路徑會黑底黑字 |
| 對白(hi-res，該遊戲吃得下 upscale 時) | glyph 寬的一半 | 直寫 display buffer | 24px glyph 填滿 `2×12` 的 display cell，邊到邊密排 |
| 狀態列(高度被遊戲寫死) | 8 | 16×15 glyph 1:1 寫 display | 狀態列只有 10 script rows(20 display rows)，24px hi-res glyph 一定溢出被裁 |

- [HARD] 量測與繪製用同一個 gate：`getCharWidth()` 回哪個 advance、`draw()` 走哪條路徑、`getHeight()` 回哪個行高，由同一個條件式決定(KQ1 用 `useHiRes()` 與 `compactTextActive()` 兩個旗標)。任一處不一致，`GetLongest` 算的斷行與實際畫的不同，文字溢出對話框，症狀完全像「譯文太長」。
- [雷] `_big5Height` 是繪製高度，不是行高：載入後 clamp 到 scratch buffer 的列數上限(`kBig5GlyphMaxH`)。否則字型檔宣稱更高就溢出堆疊，arm64 的 `-fstack-protector-strong` 在第一次繪字就 abort，Linux 上靜默跑過(macOS CI 才爆)。

## 標題疊圖用倚天

標題疊圖若用 TTF rasterize，會與遊戲內文字不同調。KQ1 兩軌的中文標題都取 `STDFONT.15` 逐字點陣，加一圈描邊與頂緣高光，量化成引擎索引色寫進 `.ovl`。描邊色看底色挑：藍底(AGI 標題)用黑描邊，黑底(SCI 標題)用暗紅配金字。`.ovl` 格式見 `retro-avg-taiwanese-localization` 增量二。
