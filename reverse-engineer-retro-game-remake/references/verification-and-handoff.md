# 驗證、README 對照與交接

文件職責見 `knowledge-base/re-methodology/project-document-responsibilities.md`，README 結構見 `knowledge-base/re-methodology/retro-remake-readme-standard.md`。

## 測試金字塔

1. 純規則測試：固定輸入與注入的 RNG。
2. 真實資料 parser 測試：雜湊、count、anchor、malformed data。
3. 存檔 round-trip 與 mutation diff 測試。
4. 穩定狀態的 headless 畫面擷取。
5. 原版 executable 實驗。
6. 正常玩家路徑垂直切片。
7. 以攻略為導引的高風險後期抽樣。
8. 支援平台的完整封包 smoke。

機制與資料驅動的連接都證明後才適合抽樣。抽樣涵蓋不同的規則類別與高風險狀態轉移，不用地理上相距遙遠的房間充數。

## 截圖對照

每張對照標明：原版／remake 的 build 與平台、存檔雜湊或情境、地圖與座標、RNG seed 與時鐘、圖形模式／主題，以及屬於 exact-state、nearby-state 或 layout-only。同狀態條件見 `knowledge-base/re-methodology/retro-remake-end-to-end-playbook.md`「對拍先做到同狀態」。

比較解析度、邏輯 tile 尺寸、palette、viewport、字型排印、資訊階層、動畫 timing、操作方式與刻意的現代化。鄰近場景不寫成 pixel-perfect。

### 戰術與固定骨架畫面的對拍閘

戰術、指揮、攻城與遭遇戰等固定骨架畫面，不憑「都有相同面板」或並排縮圖宣告完成。三層分開驗證：

1. 來源畫布：記錄原版 framebuffer、模擬器 client、remake 邏輯畫布的尺寸。先裁掉視窗裝飾與模擬器黑邊，再以整數最近鄰縮放。影片的 `scale`／`pad` 不是遊戲幾何證據。
2. 同狀態：相同的戰鬥類型、攻守方、地形／城牆、部隊編成、命令、鏡頭中心、時鐘步與動畫 frame。合成 fixture、鄰近場景或不同事件只能標 layout-only，不能判斷完整 parity，也不能在推廣片中暗示為同一局面。
3. 區域契約：逐一量測戰場 viewport、上下／左右狀態欄、縮圖、命令列、按鈕 glyph、TALK 覆蓋層與游標的 `(x,y,w,h)`。座標回到單一邏輯畫布來源，為邊界、互不重疊、命中區共享中心與原版錨點建立測試。

骨架通過後才比較地形投影、物件排序、遮擋、palette、文字 baseline、動畫相位與音效 timing。至少保留一組未縮放的原版／remake PNG、差分圖、區域座標表與擷取 metadata。推廣片的裁切或縮放讓兩側幾何不同時，先修合成管線，再判斷 remake 本身是否偏位。

## 正常玩家路徑閘門

不用 debug 捷徑執行：

- 建立新角色或從出貨預設開始；
- 移動、進出、取得／裝備／使用、戰鬥、治療／休息、存檔、離開、重載；
- 驗證存檔寫入位置可寫，且原版檔案未被改動；
- 錯誤的出生點可能造成 soft-lock 時，檢查可達性與連通性；
- 以有文件的 fixture 重做一次後期任務／狀態轉移。

## 交接閘門

停止前：

- 確認工作樹與執行中的行程，記下不可覆寫的 dirty scope；
- 記錄確切的 HEAD 與是否已 push；
- 分開列出已驗證的事實與未決假說，以及被推翻而不得復活的斷言；
- 列出通過／失敗閘門的命令與輸出；
- 指出下一個最小的可重現行動；
- 深入筆記用連結，不貼上；
- 刪除被現有證據推翻的過期任務。

「剩餘工作」分清楚：需要實作、需要逆向、需要動態 oracle、需要視覺／美術製作、需要封包／發行、可選現代化。
