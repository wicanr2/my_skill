# 截圖 oracle 反推資料位置

找一筆資料（tileset、圖、表、字庫、音色）時，動態 dump 卡住、靜態追資料流成本又高，就走第三條路：已知解碼器加已知輸出，反推未知位置。前提是解碼格式已破解，手上有正確輸出（實機截圖、錄影、另一版本、文件範例）。與 `62` 互補。

## 流程

1. 從截圖切出幾個肉眼認得的單元，對齊目標單元尺寸（如 16×16）。
2. 把每個候選檔案／區段用已破解的解碼器解開，以單元大小（16×16 4bpp 為 128 bytes）滑窗切塊。
3. 比圖樣，不比顏色。每塊像素依首次出現順序重新編號（第一個色→0、第二個→1…）再比。截圖 RGB 與 palette index 常不是同一套，直接比顏色會全 miss。
4. 相似度約 1.0 的 offset 就是起點，前後推同類單元範圍。
5. 用同一批截圖多數決反推 index→RGB。
6. 組出資產，進遊戲對應畫面渲染，肉眼確認（kb `retro-cht/retro-game-playtest/SKILL.md`）。

## 案例

u1-cht Apple IIgs（2026-06）：`$4c00` tile buffer 只在 overworld 才填，GS/OS 滑鼠對話框與 JSL 跳表讓前兩條路都卡住。用 LZSS 加 hg101 截圖，命中 id08 tile 88–135（@11392 grass 1.00、@11520 water 1.00、@11776 castle 0.98），52 槽全為真實 IIgs 像素。詳見該 repo `docs/re/apple-iigs-reverse-engineering.md` Step 12。
