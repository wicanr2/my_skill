# 07 · 多版本素材考古、Theme 切換、多輪 RE 證據停止線

來源：Dragon Wars remake（DOS + Amiga + X68000）。老遊戲各平台版本的資料結構常共用。配 `03-asset-archaeology.md`（基礎抽取）與 `04-engine-localization.md`（雙層渲染）。多 agent 編排見 rule `35-background-agent-container-liveness`。

## 1. 多版本素材考古

### 同血緣常同格式

移植版常沿用同一套壓縮與資源容器，只換美術。Dragon Wars 的 Amiga `data1-6` 與 DOS opendw archive 同格式：768B header（384×LE16 size，≥0xFF00 表示資源在別檔），接 Huffman 壓縮資源，資源編號與 DOS 一致。先試用 DOS 解碼器解 Amiga 檔。

### 像素與音訊格式

| 對象 | 格式 |
|---|---|
| Amiga 全螢幕圖 | `[size_LE]` + DOS 同款 Huffman，解出 `[16×0x0RGB BE word palette][planar sequential 4-bitplane MSB-first]`。palette 每 nibble ×17 還原 8-bit。是 plane-sequential（plane0 全圖、plane1…），不是 Amiga 典型的 interleaved-by-row |
| Amiga sprite | header `word[1]`=高、`word[2]`=每 plane 每列 bytes（寬 = ×8）。4-plane sequential，自帶 palette（各怪色系不同）。literal count 單位常是 nibble 數，不是 byte 數 |
| X68000 `.PIX` | headerless chunky 4bpp（2px/byte，high nibble first）。stride 用 byte-autocorrelation 還原 |
| X68000 文字（MONS 等） | nibble-swapped Shift-JIS：`nibswap(b)=((b<<4)\|(b>>4))&0xFF` 後以 cp932 解 |
| X68000 GVRAM blit | 可能是 chunky-word：每 word 直接是色號，不分 plane、免 deinterleave，stride 常 1024 words/line。不預設 planar |
| PCM 音效 | 8-bit signed mono，以波形與 Goertzel 主頻分析確認是真音訊。原始音效庫常是 1–3s 持續音，當事件音（門、撞牆、命中）太長，播放時截短到約 0.3–0.7s 並尾端線性淡出防 click，保留完整 WAV 不改檔 |

### 音樂

- 不即時模擬 68k 自訂音樂播放器。Amiga 自訂音樂（`.tune`，如 "MANIACS of NOISE"）是 68k 機械碼播放器加內嵌曲目，離線渲染成音檔：用 UADE（Unix Amiga Delitracker Emulator）播成 WAV，不需 Kickstart ROM，認得多數知名 player。引擎循環播放渲染好的音檔。
- DOS 的「PC speaker 音樂」先反組譯確認。若是 `OUT` 到 PIT `0x43`／`0x40`（設方波與除頻），就是單發音效播放碼，不是音符表旋律。Dragon Wars DOS 版沒有背景音樂。
- 引擎端 BGM：music 頻道在 audio callback 循環混音，gain 低於 SFX。依遊戲 state 每幀 idempotent 切曲（title／explore／combat／ending）。缺檔、靜音、無裝置一律 no-op。素材渲染與引擎播放解耦。
- 沙箱可能擋程式碼託管站（github／gitlab）而 apt 鏡像可用，UADE 抓不到時，引擎端先做好，附本機渲染 recipe：`uade123 -w` 加 ffmpeg 轉 mono 22050。

### 原檔不入庫，工具可重現

- 原始 `.DIM/.adf/.PIX/.PKH/DRAGON.*` 一律 gitignore。只入庫解碼後資產（PNG／.spr／WAV）、可重現的抽取工具（docker python／pillow）與文件。
- 磁碟取檔：`.DIM` 去 256B header 後是 Human68k FAT12；`.adf` 用 FS-UAE／WHDLoad HD 的 `data/`。
- PC-98 等版本可能根本不存在。先在 TOSEC／合集 grep 確認（Dragon Wars 日版只出過 X68000）。

## 2. 遊戲中 Theme 切換

F8（或熱鍵）即時循環多套美術。單一引擎、同一份在地化文字，換的是 title 立繪、調色盤、sprite、viewport 元件、backdrop、音效。

- `UiTheme` 結構（deep module，窄介面）：`title_scene`／`palette[16]`／`combat backdrop`／`overlay style`／`sprite_dir`／`sprite_own_palette`／`sprite_transparent`／`component_dir`／`ending_scenes`／`vga256` 旗標。`theme_list()`／`by_index()`／`count()`，F8 循環並以 toast 顯示主題名。
- per-theme palette：indexed framebuffer 維持 16 色，切 theme 時 `set_palette(theme.palette)`。保留「不帶 palette 的舊路徑 = 預設盤」，golden 對拍與既有呼叫零變動。
- 256 色（真 VGA）：引擎若程式化即時繪製（非預烤 tile），256 色做在 framebuffer（16 色）到 RGB 的 post-process `enhance_to_256`：同色直向漸層、交界壓暗、ordered dither、非線性 ramp。不離線重畫 tile。只該 theme 走 256，其餘維持 16。
- theme-aware sprite／viewport：載美術時依當前 theme 選來源並套對應 palette。缺檔回退預設 theme，標 partial。
- backdrop 陷阱：某版 sprite 套自帶盤時，backdrop 的 DOS 索引（sky／ground）在新盤下變怪色（如橘），該 theme 改純黑底。不同尺寸 sprite 要置中，不用固定左上落點；DOS 維持原落點保 golden。

### viewport／sprite 圖塊重組：slot 對映優先於尺寸匹配

| 症狀 | 真因 | 修法 |
|---|---|---|
| Amiga 地牢牆面接進來後亂貼圖，圖塊散落、透視碎裂 | 引擎以「DOS template 尺寸對 Amiga 子圖塊挑尺寸最接近」選圖塊，近／中／遠同尺寸牆面挑錯 slot | 用 slot 索引對映：圖塊 index = slot index，本例 `blockidx = (sprite_offset-4)/2`。抽取工具按 offset 表序抽出子圖塊，即引擎 pointer-table 的 sprite_offset slot 序 |

重猜多版本對映前，先讀自己抽取工具的 docstring 與註解。index 語意通常已寫在那裡，本例的對映就在抽取腳本 docstring。

### 受阻時：重著色正確幾何優於忠實重組破碎幾何

slot 對映修好後若仍有落點問題，且不阻塞目前玩家路徑，先依已證實規格完成可重現近似，並把原生圖塊整合留為明確待辦。

- 沿用參考版（byte-faithful）的透視幾何，只換 palette 營造另一版氛圍。透視完全收斂，不破碎。標示為 remake 加值，原生圖塊成果留待後續逆向。
- 配色以直方圖驅動並校準自真機截圖：先 dump framebuffer 目標區域的索引直方圖，得知哪個 index 承載哪種表面（石牆、地板、天花），再對真機官方截圖取樣那些表面的實際 RGB。
- 挑對參考畫面：同一版不同區域配色不同（Dragon Wars Amiga 的 Mines 是灰石，Purgatory 起始區是土黃磚牆）。校準到玩家開局第一印象的起始區。憑印象調的配色被否決過兩次。

### RGB 區域覆寫：突破單盤限制

背景（主題盤）與前景物件（自帶盤）需同框、色域在單一 16 色盤衝突時（土黃地牢牆加鮮豔藍蜘蛛：套牆盤則蜘蛛被 nearest-color 洗淡，套蜘蛛盤則牆變紅磚橘），在 RGB 層合成。

- 顯示層加 region RGB 覆寫：`compose()` 把 fb 轉 RGB 上傳 texture 前，把指定矩形像素換成呼叫端算好的 RGB（隨 texture 整數放大），用後清除，僅本幀有效。
- 呼叫端各自轉 RGB 再疊：背景以主題盤轉 RGB，前景以自帶盤逐像素轉 RGB 疊上（透明色露出背景），整塊 set 進 region 覆寫。UI 與面板維持主題盤畫進 fb。
- 既有單盤 golden 路徑（DOS）不動。

## 3. 多輪逆向的證據停止線

硬格式（如 X68000 `.PKH` 標題）可能每一輪都推翻上一輪的靜態假設：以為 plane 交錯，實為 chunky；以為有參數表，實為檔頭垃圾。

- 靜態臆測屢錯就改全程式模擬：用 unicorn 跑真實 binary，讓遊戲自己解出來再 dump，比猜 w／h／layout 可靠。
- 每輪精確重定位斷點並寫進文件：「已釘死的事實」表、「屢錯假設」表、「下一步假設」，讓下一輪或下一個 agent 不重走死路。
- 證據足以寫成 `READY` spec 並驗證目前玩家路徑時，停止該 RE 切片。未解素材仍留在完整性清單，不因成本效益永久刪除。新玩家功能依賴它時，以窄任務重開。
