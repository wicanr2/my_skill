# Remake 架構與可重用邊界

## clean rewrite 邊界

原版 binary 只用來建立行為與格式。remake 用 domain types、小規則、注入的 RNG、明確的狀態轉移，以及語意不完整時保留 raw bytes 的 parser。

依賴方向：

```text
cmd/product
  games/product/runtime
  games/product/rules
  games/product/data
        ↓
  engine/runtime  engine/render  engine/grid  engine/storage  engine/random
        ↓
  formats/legacy (只放跨產品證實的格式)
```

不在一開始就抽出戰鬥、法術、城鎮、劇情旗標、產品存檔配置與 tile 語意。即使名稱聽起來通用，它們通常屬於特定遊戲。

## 資產管線

每種格式：

1. 記錄 header、尺寸、stride、planes、palette、bit order 與 frame indexing；
2. decoder 回傳標準 pixel data；
3. 斷言 byte length 與 frame count；
4. dump atlas 並檢視可辨識的 frame；
5. 與原版截圖比對；
6. 原版檔案放在版本控制之外。

算術上成功不等於視覺驗證，錯誤的尺寸與 plane 順序常剛好整除檔案大小。

呈現主題與來源 decode mode 分開表示：

```text
ThemeOriginalEGA → EGA decoder + original atlas
ThemeOriginalCGA → CGA decoder + original atlas
ThemeModern      → validated replacement atlas
```

預載完整的主題群組，原子切換 pointer。現代主題保留 index、anchor、方向、碰撞語意與秘密資訊。

## 在地化與字型

- 翻譯存成以穩定來源識別為 key 的 overlay。驗證來源文字漂移、覆蓋率、孤立 key、編碼與 fallback。
- 用為目標尺寸設計的點陣字型，不縮小大型 CJK 字型就假設可讀。
- 斷行、標點禁則與 cell 寬度要決定性。
- 可散布的 engine 程式碼與使用者自備的專有字型、遊戲資料分開。

## engine 抽出決策

先讓程式碼在 monorepo 內「可抽出」。第二款合法持有的遊戲通過下列項目後，才發布通用模組：

- executable／toolchain 比對；
- 圖形與 palette 的視覺 oracle；
- 地圖與座標 schema 比對；
- record stride 與 consumer 比對；
- 存檔 round-trip 比對；
- 沒有產品名稱分支的最小第二個 adapter。

相同公司、續作關係、副檔名或畫面相似只是調查候選，不證明共用 engine。
