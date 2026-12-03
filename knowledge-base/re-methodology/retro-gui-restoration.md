# 反組譯驅動的原版 GUI 還原：跨專案工作準則

適用於 DOS／早期 Windows 遊戲等程式、資源與 framebuffer 組合責任分散的重製工程。反組譯通常能還原精確排版，但完整畫面在一條 composition graph，不在單一函式裡。地址、hash 與長命令放各專案 repo 的 evidence／handoff，本檔只留方法。例中的 FD2 是來源專案。

## 完成度分三種

原版對拍收據由 dosgolem 產生。本檔的 DOSBox oracle、capture、timeline 都是輔助基準，權威順序見 `retro-remake-contract.md`「dosgolem／DOSBox 權威順序」。

asset/codec（檔案可解碼，不代表已接進 runtime）、state flow（選單可操作，不代表外觀與 lifecycle 等價）、visual parity（同狀態、同 tick、同 palette 的畫面比較）。README 與 worklist 分開報告三者，並標明 raw decode、indexed fixture、remake runtime screenshot、DOSBox original。

## 以完整 scene owner 為工程單位

不以「再解一個函式／sprite」為成果單位。從玩家可見的 scene entry 追到：

1. background／resource variant 選擇；
2. portrait、frame、text、counter、icons 的 draw order；
3. work buffer、VGA buffer、destination offset、stride、clip；
4. opening、steady、pulse、confirm、closing、restore；
5. input loop 與 child panel dispatch；
6. palette、wait、present；
7. return 後的 campaign／save state。

## 三層 evidence gate

### E0：完整 composition contract

- 用 IDA／Ghidra 建 call graph、locals、cross references，用隔離 Docker Capstone 保存可重跑的精確 disassembly。
- 記錄 address、archive／resource／entry、buffer、offset、stride、codec、transparent rule、draw／present／input order 與 timing。
- 連續 `push [esp+N]` 做 symbolic stack trace，每次 push 都會改變 ESP。
- 沒證實的 UI／玩法名稱保留 raw 名稱。

### E1：原始 indexed framebuffer 重建

- 直接用玩家自備原版資源，保留 320×200 palette indices，由 indexed oracle command 生成 deterministic PNG 供 review。
- 嚴格依 E0 順序合成，不用現代 panel、手調座標或 PNG convenience layer 補未知部分。
- 同一 container 可能混用多種 codec，只 decode caller 已證實使用的 entry。未證實 entry 保留 raw，parser 與 renderer fail closed。
- 每個資源 variant 都跑真實檔案 regression，不只測單一樣本。

### E2：同狀態動態比對

- 固定同一 save、chapter、party／roster、camera、cursor、selection 與 tick。DOSBox／Xvfb capture 保存輸入 trace 與 capture tick。
- opening、steady、pulse、closing 分別捕捉，不拿不同 lifecycle 的幀互比。
- 輸出 original、remake、pixel diff，分開檢查 geometry、palette、layer order 與 timing。
- 網路截圖與影片只協助發現缺了哪個 panel、資訊階層或 animation phase，不能作像素真值，也不取代可重播的 DOSBox oracle。

## framebuffer ownership 也是 GUI 規格

不把所有對話分支抽象成 `showMessage(text)`。逐分支記錄：當前 framebuffer 是 caller-owned stable target 或新配置 buffer；callee 是 replace、overlay、append 還是 restore；上一層 input owner、cursor、pulse 是否仍存活；feedback 結束後回到原 prompt 或重新進入 scene owner。

例：FD2 商店金額不足時在 literal VGA `0xac44c`（320 stride 的 `(12,157)`）追加第三行，保留購買問題與 Yes/No cells。API 若接受 fresh scene source，畫面看起來差不多，lifecycle 已錯。這類狀態拆成要求 open-frame 輸入的 append compositor，對 generic fresh-message path fail closed。

## 同名玩法不代表同一 widget

- 同一個玩法名稱可能依資料型別分流成不同 GUI owner，例如「選擇收件者」依 item type 分成一般 roster 與裝備能力比較面板。兩者都回傳角色 index，仍不共用 renderer。
- 已證實的 discriminator 進 API，例如 consumable recipient compositor 拒絕 equipment type，不用 generic roster 蓋住尚未還原的原版資訊架構。
- 入口名稱（「裝備」「購買」「轉交」）只是玩家語彙。函式 contract 要沿 direct caller 追到擁有 input loop 的函式，再設計 API。資料 mutation 可以共用，scene owner、selector、feedback 與 restore lifecycle 依各自 evidence 實作。
- 人物的語意名稱不綁死單一 resource ID，variant table 可能選不同服務人物。

每個入口先填 ownership 表，沒填完不接 renderer：

| 欄位 | 必須回答 |
|---|---|
| entry wrapper | 只做 dispatch，還是持有畫面／輸入？ |
| input owner | 哪個函式讀鍵盤、管理 cursor 與 cancel？ |
| stable framebuffer owner | 進 child panel 前，底圖由誰建立？ |
| mutation owner | 誰實際改金錢、物品、裝備 flag、party／save？ |
| redraw owner | mutation 後誰重算並重建 status／scene？ |
| return contract | 回上一層、同一角色、同一商品，還是離開服務？ |

## 共用 callee 做 caller census

從商店入口被呼叫的函式不立刻命名成 `shop_*`。先列出所有 direct callers，逐一記錄呼叫前建立的 framebuffer、傳入的 mode／variant、輸入模式、party／save 來源與返回後的 restore 位置。

- xref 結果與局部反組譯結論矛盾時，以實際 caller 指令與可重跑的 address dump 裁決。
- 「只有一個 caller」的斷言附 xref 範圍與可推翻條件。文件中的 facility 名稱列出所有已確認 caller，未知者保持中性命名。
- variant 會改變 frame count、entry range、anchor、BIOS wait、palette loop 與 portrait restore。建立 renderer 前把 caller-owned discriminator 帶進 plan，驗證 resource ID 與 variant 配對。共用 handler 不代表共用整張背景。

## 反組譯只給局部 layout，完整排版要解 composition

單一 draw 函式看不到全貌：caller 先畫好背景而 callee 只追加；座標可能是 literal framebuffer offset；尺寸與透明規則在 resource decoder，anchor 在 caller；palette 與 present／wait 在更外層；restore 可能從保存的背景 buffer 複製，不重新呼叫 scene renderer。

layout 採「反組譯約束 + 原版 framebuffer oracle」雙向收斂。先確認 buffer base 與 stride，再換算 `x = offset % stride`、`y = offset / stride`。像素不合時回查 ownership、stride、palette，不先手調 CSS 或座標。

### 座標先標明所屬空間

同一幀常同時有 sprite 局部座標、具 padding 的 work buffer 座標與 stride、裁出的 viewport、VGA framebuffer 的最終座標，以及 remake 縮放後的 presentation 座標。`(x,y)` 或 linear offset 不直接當最終螢幕座標。

例：FD2 城鎮 hub 的背景解到 stride 456 的 work scene，只取 312×192 貼到 320×200 VGA 的 `(4,4)`。在 scene `(244,162)` 畫的 label 要經 viewport copy 轉換，直接當 VGA anchor 會讓所有 layer 一致偏移。

每條 blit 證據寫成：`source space／stride → source rect → primitive → destination space／stride → destination anchor → clip／transparent rule`。測試驗證 viewport 外框、角落 sentinel、同 anchor 的多 layer 對齊與 linear offset 往返座標，不只比較「主圖大致居中」。

### 資料表同時決定資源 variant 與排版

chapter／town record 的 byte 可能先選背景 variant，另一組 X／Y table 再依同一 variant 選各 icon anchor。只解到背景 resource ID 不足以宣稱 layout 已還原。SDD 分開保存 record base／stride／selector byte、selector → archive entry 與 X／Y row、selection → label／string index 與 icon frame、viewport／palette／timing。campaign schema 保存已證實的 raw discriminator，不先命名成推測的城鎮名稱。資料生成器要有 round-trip／no-diff 檢查，不覆蓋人工閉合的 campaign topology。

## presentation、selection、transaction 分開驗證

GUI 流程有三份 contract，不用單一整合測試混為一談：

1. presentation：畫了哪些 layer、在哪裡、哪個 palette／tick；
2. selection：方向鍵、跳過不可用項、confirm／cancel、回傳值；
3. transaction：金錢與 inventory 的更新順序、失敗時是否 rollback、equipment flags、能力重算、save persistence。

更新順序本身是可見語意。remake 的高階 model 把原版無玩法語意的 stale tail 正規化時，標為 gameplay parity，不宣稱 save byte parity。測試名稱明示層級，例如 `indexed_*`、`selector_*`、`transaction_*`、`runtime_*`、`dosbox_oracle_*`。

selector 與 raw model 一起驗證。早期遊戲的 UI 順序直接建立在 raw cells 上，高階 inventory 先正規化 holes、flag 或 stale tail 會讓 transaction 選到不同物件。實作 native GUI 前保存固定長度 raw slots、原始 flag（occupied／equipped／disabled）、raw-to-compact 與 compact-to-raw 投影、畫面順序與 selector 回傳值的編碼、mutation 後 shift／append／recalc 的原版順序。

- production owner 先驗證 raw／compact 投影一致，失敗就 fail closed。
- transaction 測試至少覆蓋不同角色、同角色、滿格、空來源、裝備旗標與失敗時 atomicity。GUI 測試另驗證 source 是否仍出現在 destination roster。
- 現代化驗證不取代原版語意。FD2 的自我轉交不是 no-op：先移除選中 raw cell，再以未裝備狀態 append 到尾端。

## 隱藏入口拆成 detect、reveal、confirm、dispatch

偵測到特殊按鍵或秘密商店 chord，不代表原版立即切換場景。追蹤輸入函式返回後，selector、cursor、label 與下一次 Enter 的生命週期。FD2 的修飾鍵加功能鍵只把 selection 改成隱藏值 5，仍由原 compositor 重畫第六組座標、文字與 pulse，再次確認才 dispatch。chord 當下直接進店會讓 presentation、feedback 與 input ownership 都錯。

API 拆成：`MatchSecretChord(rawSelection, scanCode)` 純判定；`RevealHiddenSelection()` 只改 selector state；compositor 接受已證實的 hidden selection range；confirm handler 才解析 hidden target 並切換 node。測試分別斷言：chord 後 scene owner 不變、hidden label／icon 已出現、方向鍵離開 hidden state 的 wrap 規則、Enter 後才切換。把 detect 與 dispatch 合併的舊斷言，從 code、README、SDD、worklist、handoff 一併刪除。

## 動畫 timing 保存原始 clock contract

保存：clock 來源（例如 BIOS tick）、delta 門檻、frame sequence 與非線性映射、redraw 在 tick 前或後、input 是否重置 phase、wrap 與 signed／unsigned 行為。FD2 hub 的 pulse sequence 是 `0,1,2,1`，frame 3 映射回 sprite 1，約四個 BIOS tick 推進一次。每個 remake frame 自增會讓靜態截圖偶爾相似，同狀態 E2 與操作手感不等價。

- production 注入可測 clock，fixture 固定 tick，測試不依賴 wall clock。
- input 不一定重置 phase。先找 input branch 是否真的寫 clock／counter，再決定是否重置。FD2 town 的 Left／Right 與 secret chord 只寫 selection，pulse counter 由獨立 BIOS tick loop 推進。
- production 保持 phase continuity。只有標明 screenshot-only 的 oracle hook 可為下一次 Draw 固定 `(selection,pulse)`。

## 抵達 GUI 的 route patch 與按鍵同步

目標 GUI 在長戰鬥或劇情後面時，可在 `/tmp` 的遊戲副本修改上游 route。patch 邊界停在被驗證 scene 的 caller 之前，GUI handler、resource loader、compositor、input loop 與 return path 維持原版，否則截圖不算該 scene 的 E2。

- 文件記錄：原始檔沒有被掛成可寫、patch 只存在於哪個 sandbox；修改的 linear／file offset 與指令；略過哪個前置條件；從哪個未修改 caller 恢復原版路徑；route patch 不等同原版正常玩法或勝利語意。
- `/tmp` sandbox 不是永久 fixture，原版可能在 campaign boundary 更新 current-runtime／save。每個重要 E2 批次從原始遊戲重建 sandbox、重套最小 patch、再次 disassemble patch bytes。
- 固定按鍵次數不是可靠的劇情同步。打字、翻頁、fade 或阻塞動畫中，同一個 Enter 可能只完成當頁文字，也可能換頁，`repeat:N` 會少推一頁，或選中剛出現的預設選單項。capture runner 以不受 cursor／pulse 影響的兩到三個背景像素或小區塊作 signature，每次送鍵前先 probe，失敗後短暫再 probe 一次，仍未命中才送一鍵並等待。設最大嘗試數，未命中 fail closed。action 名稱含適用 variant，不把 variant0 signature 冒用到其他背景。
- 另提供 bounded `repeat(count,key,delay)`，驗證正負路徑，opening phase 的等待分開保存。單次成功不代表 timeline 穩定。

## 動態區域不同時，先證明靜態 compositor 一致

pulse tick 不同步時，整張 PSNR 或肉眼觀察會把正確背景誤判為版面錯位。順序：無插值縮放到相同原生解析度並產生 side-by-side 與 absolute difference；由 diff 找出已知動態矩形（cursor、角色、文字 pulse），兩幀同時遮蔽完全相同的矩形；對 raw RGB frame 計算 hash；靜態區 hash 相同後，再單獨追 clock、phase 與 sprite frame。

這只關閉「遮罩外 compositor 相同」，不冒充整幀同 tick parity。遮罩外仍有差異才查 viewport、source frame、palette、clip 與 present offset。Xvfb capture 先等 display socket ready，只啟動背景程序就跑 DOSBox 會偶發 race，造成錯誤的黑畫面或無 display 判斷。

## 全幀 diff 的診斷順序

同狀態截圖不相等時，不同時調 palette、座標、資源與 timing。先保存原始 320×200 RGB／indexed frame、hash 與 absolute diff，再依差異形狀分類：

| 差異形狀 | 先查 |
|---|---|
| 全畫面普遍換色 | palette 載入、index-to-RGB table、fade phase |
| 所有 layer 同方向偏移 | viewport copy、presentation offset、裁切，不先改每個 widget anchor |
| 背景相同，單一 panel 偏移 | 該 panel 的 caller-owned anchor、work-buffer stride、source rect |
| sprite 正確，文字斷筆或黏連 | glyph bit order、foreground／shadow 寫入位址與迭代覆蓋順序 |
| 只有 cursor／pulse 區不同 | 先固定 tick／phase，遮罩後相同不能宣稱整幀 parity |
| 選擇後才開始不同 | input 是否真的 reset animation、selection encode、redraw owner |
| 返回上一層後不同 | saved framebuffer、restore rect、campaign state、parent input owner |

每修一層就重跑全幀比較。局部 fixture 通過只證明 primitive，production owner 的同狀態 E2 才證明玩家看到的 composition。

文字斷筆時，foreground bitmap 正確不代表文字正確。blitter 同一 pass 寫 foreground 與 shadow，shadow 的位址或迭代順序可能覆蓋相鄰筆畫。FD2 `0x4ea2a`：foreground 在 `(x,y)`，shadow 1 在 `(x-1,y+1)`（`stride-1`），shadow 2 在 `(x,y+1)`（`stride`）。誤把 shadow 1 寫成同列 `x-1`，單點測試仍通過。回歸測試至少含兩個水平相鄰的 set bits，分別斷言兩個 foreground 與三個下一列 shadow。sprite 相同而 glyph 不同時，不歸因於 pulse。

## deterministic screenshot hook 是測試埠

wall clock、BIOS tick、opening animation 與自動按鍵讓 GUI 截圖不穩定。可在 production executable 加入 screenshot-only state hook，須遵守：

- 只有明確設定 screenshot output 時才讀取。node／scene owner 不相符時 fail closed。selection、pulse、variant 等參數完整範圍檢查。
- 只覆寫下一次 draw 所需的 presentation state，不改 campaign、inventory、transaction 或正常 input lifecycle。
- hook 名稱含 owner，例如 `FD2_SHOT_TOWN_STATE`，不用模糊的全域 `FD2_UI_STATE`。
- 測試覆蓋合法值、格式錯誤、越界值與一般執行完全不受影響。

hook 只讓 remake 產生固定 state，原版 oracle 仍要由可重播 DOSBox timeline 抵達同一 state。原版尚無同 tick capture 時只能標 `deterministic remake capture ready`，不標 E2 complete。

## state domain 只轉換一次

raw clock phase、sprite variant、selector return code 與 compact index 是不同 domain。每個 API 說清楚接受哪一個，caller 與 callee 不各自再做一次 `/2`、`-1`、mask 或 raw-to-compact 投影。FD2 商店 compositor 接受 phase `0..3` 並內部 `phase/2`，production caller 卻先傳 `runtimePulse/2`，selected cell 永遠不可達，fixture 直接傳 0 與 2 所以沒抓到。

- 型別或參數名稱帶 domain，例如 `rawPhase`、`cellVariant`、`rawSlot`。
- callee 對完整輸入 domain 做邊界測試，consumer regression 證明每個可見 state 從 production owner 可達。
- E2 hook 注入 owner 真正持有的 state，不跳過中間轉換。
- 發現雙重轉換時只修正證據指向的 boundary，不機械修改其他 widget。

## 可撤回的 assertion ledger

會影響 remake API、資料格式或 UI 的斷言至少記：address range 與 direct caller、supporting evidence（IDA xref、Docker Capstone、resource probe、DOSBox capture）、證據等級（定義見 `retro-remake-contract.md`）、consumer（哪些 code、fixture、SDD 段落依賴它）、falsifier（看到什麼證據就必須撤回）、supersedes（明列已失效的舊斷言）。

新證據推翻舊說時，搜尋並刪除或改寫所有會影響後續 session 的舊斷言，再跑 consumer 測試。README、SDD、worklist 不同時存在互相衝突的「已完成」敘述。

## 卡住時的換路徑順序

同一 decoder／handler 多次測不通時停止微調，依序檢查：

1. 函式邊界或 LE linear／file offset 是否錯；
2. direct caller 是否傳入已偏移的 pointer 或既有 framebuffer，真正使用的是哪個 primitive；
3. 資料是否來自 overlay、archive、save 或啟動時載入的其他檔案，而非 EXE；
4. 同一 container 是否混用 codec；
5. selector 回傳的是 item ID、slot index、party index 或 encoded result；
6. 當前 frame 是否其實是 transition／restore，不是 steady；
7. 高階 remake model 是否丟掉 raw flag、holes、stale tail 或順序資訊；
8. 是否改用 DOSBox memory／capture、IDA xref 或 resource differential 裁決。

每次換路徑留下最小可重跑命令與「排除了什麼」。大量無結論的 disassembly 不算進度，一條能推翻錯誤 ownership 或資料來源的證據才算。

## 垂直切片帳本

反組譯函式數、地址數與 decoded entries 不等於 remake 進度。每個玩家可見 owner 一列：

| 欄位 | 可接受狀態 |
|---|---|
| route | unknown / bounded / replayable |
| E0 composition | partial / closed |
| E1 indexed fixture | absent / deterministic |
| production owner | absent / wired |
| input lifecycle | partial / verified |
| transaction/save | N/A / partial / verified |
| original DOSBox oracle | absent / replayable |
| E2 visual | none / masked-static / whole-frame |
| docs/runtime screenshot | stale / current |
| next precise gate | 一個可執行、可裁決的問題 |

- 每輪開始只選一列的下一個 precise gate。每輪結束至少讓一格提升，或留下能推翻既有斷言的證據。
- 連續數輪只增加 disassembly notes、沒有任何格提升時，停止向更深 callee 擴散，改查 route、scene owner、外部資源或原版 capture。
- 一輪 UI 工作至少交付：一條 scene-owner E0 證據鏈、一個真實原版資源 regression、一張標籤誠實的 E1／E2 圖、runtime integration（或阻擋它的下一個 precise gate）、同步更新的 README／SDD／worklist／handoff。孤立 offset、猜測命名、沒有 consumer 的 parser 不算重大 GUI 進度。
- 任一環缺失時，在 gap audit 顯示具體 gate。GUI 完成的垂直鏈：`direct callers → composition contract → indexed fixture → runtime owner → input／transaction → same-state capture → documentation`。

## 截圖與交接

- README 圖片旁標註：original DOSBox、E1 indexed reconstruction 或 remake runtime；chapter／save／party／selection／variant；opening、steady、pulse、feedback 或 closing phase；capture 命令或測試名稱；尚未等價的部分。
- README 只展示 current production runtime 與標籤誠實的 original／E1 對照，舊圖不再代表現況就替換或移到歷史記錄。尚無可重播 original capture 時標「runtime integration，E2 pending」，不暗示 visual parity。
- SDD 保存 address-level contract，worklist 保存剩餘 gate，handoff 只保存下一輪所需狀態，內容見 `reverse-engineer-retro-game-remake/references/verification-and-handoff.md` 的「交接閘門」。接手時先讀 handoff、worklist、gap audit 與最近 commit，檢查 dirty diff，避免覆寫。
- 較便宜的 subagent 可做簡單、邊界清楚的只讀盤點。會改變 API、renderer ownership 或 gameplay 語意的 direct evidence 由主 agent 親自核對。subagent 的結論是候選證據，與 caller 指令衝突時撤回並同步修正文檔。
