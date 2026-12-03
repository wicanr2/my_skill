# Retro CJK：拉高內部畫布，不縮字 (Hi-Res Canvas for CJK)

老遊戲(320×200、640×400 等固定低解析)中文化時，拉高引擎內部畫布，底圖用 nearest-neighbor 放大，中文用 16×16/24×24 點陣畫在放大後的畫布。不把中文字縮小塞原本的小字位。

預設(不再問使用者)：畫布 640×480 或 4:3、CJK 24×24、底圖 crisp 放大。使用者另指定才改。

## 作法

1. 拉高內部畫布常數：找引擎的 `SCREEN_W/H`、`VGABUF_W/H`、`kScreenWidth/Height` 之類改成放大值。
   - 優先 4:3(如 640×480)讓方塊字不被垂直拉伸。或取原解析整數倍(320×200→640×400)讓底圖最乾淨。
   - 640×480 觀感方正，但底圖需 400→480 比例映射。640×400 是乾淨 2× 但非 4:3。
2. 底圖用 nearest-neighbor 放大，不用雙線性(會糊掉 pixel art)。雙線性平滑版(如 1024×768 smooth)做成獨立 patch/選項，與 crisp 並存。
3. 舊版面座標重映射：原始 UI/選單為舊尺寸排版，加 `mapY()`/`mapX()` 比例映射(例 400→480)。寬不變時 X 不動，原尺寸時為 no-op。
4. CJK 走獨立點陣路徑：中文碼點用固定點陣 atlas(16/24)畫在新畫布，ASCII 仍走原字型路徑。UTF-8 在繪字迴圈解碼分流。
5. 變體：引擎已內建 upscale 機制時，不自改畫布常數，直繪 display buffer。例如 ScummVM SCI 的 `GFX_SCREEN_UPSCALED_640x400`：底圖照引擎既有 nearest 放大，CJK 字跳過 logical→display 的 nearest，用 `putPixelOnDisplay` 之類 API 以整數倍直接畫進 display buffer。效果是底圖仍是放大的原畫，中文字銳利。有現成 upscale 咽喉點就站上去，沒有才回到第 1 點。

## 踩雷

- raw 座標 widget(如小地圖 minimap)直接畫在舊座標空間，不要重複套 mapY，單獨處理。
- 滑鼠命中區：點擊座標到達時是新畫布空間，hit-test 也要一起映射。
- SDL2 相容：smooth 版的 `SDL_SetTextureScaleMode`/`SDL_HINT_RENDER_SCALE_QUALITY` 在舊版 SDL2 設定不當會啟動 segfault，要做版本相容判斷。
- 非整數放大即使 nearest 也會出現不均勻 pixel，優先整數倍或固定目標解析。

## 適用

任何固定低解析 retro 引擎的 CJK 中文化：DOS 320×200、SCUMM、1oom(MOO1)、FreeSynd…。

## Reference cases

- freesynd-cht(極道梟雄，FreeSynd GPLv3)：`patches/02-hd-640x480-crisp.patch`(640×480 + nearest + `Menu::mapY` 400→480)、`patches/03-hd-1024x768-smooth.patch`(1024×768 bilinear + SDL2 相容修正)。https://github.com/wicanr2/freesynd-cht
- master-of-orion-1-cht-1oom(銀河霸主，1oom)：320×200→640×480，底圖 pixel-scale，CJK 24×24。
- jones_in_the_fast_lane(人生劇場，ScummVM SCI1 VGA)：變體(作法 5)，細節見 kb `scummvm-sci-cht-localization`。https://github.com/wicanr2/jones_in_the_fast_lane
- 字型烘製 pipeline：`build_cjk_font.py`(TTF → 點陣 atlas 子集，見 `knowledge-base/retro-cht/retro-game-remake/SKILL.md`)。
