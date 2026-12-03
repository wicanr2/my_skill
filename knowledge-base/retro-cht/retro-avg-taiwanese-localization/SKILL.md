---
name: retro-avg-taiwanese-localization
description: >-
  老 AVG 的 AGI／SCI 繁中化、CJK 標題疊繪與台灣用語在地化案例。當任務涉及
  Leisure Suit Larry、AGI LOGIC、avis durgan、台式幽默、譯名一致性或防拷畫面擷取時使用。
---

# 老 AVG 繁中化：AGI 引擎、標題疊圖、台式幽默在地化

素材：《幻想空間》(Leisure Suit Larry 1，1987 AGI/EGA 與 1991 SCI/VGA 雙版)。SCI 基礎見 `scummvm-sci-cht-localization`。

## 增量一：AGI(EGA)引擎

### [HARD] 語言 gating 使遊戲無法啟動，改以字型檔存在當開關
- AGI 走 fallback 偵測。target 語言設成任何非英文(tw/de 皆然)，遊戲回啟動器進不去。
- 不靠 `--language`。以遊戲目錄有無 `lsl_big5.fnt` 為開關：`GfxMgr::loadChtResources()` 開檔失敗就 `_chtEnabled=false`，維持英文。
- SCI 的開關是 config `language=tw`，見 `scummvm-sci-cht-localization`。

### 抽字與繪字
- LOGIC 訊息段用 avis-durgan 金鑰 `"Avis Durgan"` 連續 XOR 加密。`extract_agi.py` 逐 byte 以循環金鑰還原。
- EGA 原生 320×200，16×16 中文塞不下。`_chtEnabled` 時強制 `DISPLAY_UPSCALED_640x400`(`initVideo` 內 `if (_chtEnabled) forceHires=true`)。原則見 `rules/81`。
- 「hires 把 EGA 背景畫黑」的真因是語言 gating，遊戲根本沒啟動。畫面全黑先確認遊戲有跑起來。
- `_displayScreen` 是 8-bit 索引 buffer。`drawBig5CharacterOnDisplay`：先填背景色，`Big5Font::drawBig5Char` 寫前景，再 `copyDisplayRectToScreen(x,y,16,16)`。標題疊圖共用這套 blit。

## 增量二：標題 logo 疊中文(不改原 PIC)

標題畫面英文 logo 旁疊中文點陣 logo，兩者並存。

### 資產管線
- 設計 PNG 經 `build_title_overlay.py` 烘成 `.ovl`：header(origin/size)加像素(0xFF 透明，否則為調色盤索引)。
- EGA：量化到標準 16 色 EGA 調色盤(索引 0-15)，直寫 display buffer。
- VGA：PIL 量化到 16 色以內並內嵌調色盤(RGB)，引擎端 nearest-map 到當前遊戲 palette。
- KQ1 兩軌的 `.ovl` 格式不同，各一份檔案、各一支烘圖腳本。共用同檔名會讓其中一軌每次開機印 magic 不符。

  | | AGI 軌 | SCI 軌 |
  |---|---|---|
  | header | magic `CHTO` + version + palType + big-endian OX/OY/OW/OH | little-endian w,h,x,y |
  | 座標 | hi-res display 640×400 | 邏輯 320×200 |
  | 寫入 | 直寫 `_displayScreen` | 寫 visual plane |

- 字形用倚天 `STDFONT.15`，見 `eten-bitmap-font`。缺 `.ovl` 自動略過。資產隨 `game/` 目錄自帶，macOS CI 從版控 `fonts/` 快照 staging。

### 引擎疊繪與 gate
- AGI：hook `PictureMgr::showPicture`/`showPictureWithTransition` 尾端呼叫 `drawChtTitleOverlay(picNr)`。gate 是「第一張 show 的 pic 視為標題 pic」(`_chtTitlePic==-1` 時記下)，只疊在該 pic。索引直寫 `_displayScreen` 加 copyRect。
- SCI：沒有乾淨的畫背景 hook，改 piggyback 文字替換路徑。偵測 Sturgeon 警告文字(`strstr(text,"contains some elements of plot")`)，在 `GfxText16::Box`/`DrawString` 尾端呼叫 `drawChtTitleOverlay()`。內嵌調色盤 nearest-map 到 `_gfxPalette16->_sysPalette`，寫 `_gfxScreen->putPixelOnDisplay` 後 `copyToScreen()` 全螢幕 present。
- [HARD] SCI 的 `_gfxScreen->getDisplayWidth()` 回 320×200(字型 upscale 是另一條路)，不是 640×400。overlay 座標尺寸用 320×200，設計稿(640×400)先 `convert -resize 320x200` 再烘，否則 guard 判越界不疊。診斷：draw 函式開頭 `warning("disp=%dx%d")`。疊圖前先印目標 buffer 的實際尺寸。

## 增量三：台式幽默在地化(重寫笑點)

直譯會讓笑點涼掉(「Johnny Carson 的搭檔」)。把原作想逗你笑的那個點，換成台灣人生活裡會笑的講法。

### 定位與尺度
- 定位：色在雙關、笑在自嘲、賤在旁白；露骨留白，台語提味，年代感點到為止。
- 動手前用 AskUserQuestion 與使用者定案兩個尺度：
  - 台味濃度：中度提味(口語國語為主，情緒點插少量台語詞：歹勢/衝/款/衰/凍未條/乎/齁啦語尾)，對照濃重、淡。
  - 色色尺度：點到為止靠雙關(字面乾淨、諧音聯想、露骨留白，等同原作 double entendre)，對照更大膽、收斂。
- 先蒐一份風格聖經：讀者文摘中文版調性、台語激骨話與諺語、1980-90s 流行語、諧音雙關文化、原作官方笑話頁。

### 手法
| 類型 | 手法 |
|---|---|
| 死法旁白 | 報紙社會版標題腔、命理腔、綜藝誇張腔(「驚傳!中年男夜闖暗巷慘遭關切,當場領便當」) |
| 賴瑞台詞 | 自嘲魯蛇(「口袋比臉還乾淨」) |
| NPC 吐槽 | 一句冷回 |
| 性暗示 | 諧音雙關(「小雨衣」保險套、em-bare-assing→丟「腚」) |

- [HARD] 涉真人、政治、族群的諧音一律避開。原作年代性歧視玩笑改成「賴瑞自己很衰很糗」。族裔口音刻板笑話拿掉口音，改成語言新手的通用誤用。

### 本案規模化(通用流程見 `knowledge-base/workflows/batch-subagent-localization.md`)
本案特有項目：
- `prep_localize_batches.py` 跳過控制碼(%開頭)、防拷雙語問答(a./b./c. 或中文含 20 個以上連續英文)、過短機械字串。約 130 則一批。
- 共用指令檔 `LOCALIZE_INSTRUCTIONS.md`，subagent 用 sonnet。
- `merge_localized.py` 逐行核對英文 key 一致與控制碼數量，只替換有在地化的行。
- 譯名漂移實例：Larry Laffer 姓氏出現 拉弗/拉佛/賴福，Fawn 出現 佛恩/芬妮，Larry 出現 拉瑞。合併後對中文欄全域 replace(拉瑞→賴瑞、佛恩/芬妮→芳恩)。
- 在地化引入的非 Big5 字(𨑨迌的𨑨、腚、啧、咔、銹、é、・)補進 `corrections.tsv`：啧→嘖 腚→股 咔→喀 銹→鏽 ・→· é→e。`build_cht.py` 烘字時套用。字型由譯文烘出，字元覆蓋由建構保證，唯一破口是非 Big5 字。
- 收尾：重烘字型、複製到 `game/`、headless 擷取確認無缺字。README 要專章突顯在地化，附 before→after 對照。

## 增量四：headless 破防拷擷取

| 症狀 | 真因 | 修法 |
|---|---|---|
| 年齡輸入收不到數字 | 前面的警告對話框沒關 | 先 `Return` 關警告，再輸入(38 有 echo) |
| Xvfb 無 window manager，`xdotool windowactivate`/`windowfocus` 無效 | 無 WM | `search --class scummvm` 抓 WID 直接送鍵 |
| AGI debugger `room N` 畫面沒變 | 只改變數，不重繪 | AGI 不能用 teleport |
| SCI `room N` 跳到不存在的 room | fatal 直接關遊戲 | 只跳已知存在的 room |
| intro/過場期間 `room` 指令無反應(PQ1 VGA 2026-07) | `cmdRoomNumber` 只做 `setRoomNumber`，沒打斷 script VM 的阻塞迴圈 | 補 `abortScriptProcessing=kAbortLoadGame` + `_gfxPorts->reset()`，見下節「跳門」 |
| 同一行程第二次跳房，黑屏當機(PQ1 VGA) | `GfxPorts::kernelSetActive was requested to set invalid port id 3!` | 每換目標房重啟行程，從 intro 單跳一次 |

- 合法房號：`SCI_DUMP_RES` dump 的 `script.NNN` 檔名編號(PQ1 VGA：場景集中在 010-067，另有 117/134/141/151-160)。
- 進到房間後滑鼠完全正常，只有 intro 期間無效。
- 防拷 trivia 沒有可靠 skip 碼(`Ctrl+Alt+X` 在 DOS 有效，ScummVM 無效)。最穩做法：detached 容器加 `docker exec` 逐題互動作答(答案查 allowe.com 或攻略)，過關後 ScummVM `Ctrl+F5` 存檔當 checkpoint，之後 `--save-slot=N` 直接載入。
- 取含在地化台詞的畫面：載存檔後 TYPE `look` + Return，房間描述最可靠會跳在地化旁白。
- docker liveness：每個 `docker run` 包 `timeout`，結尾 kill 遊戲 process，見 `rules/35`。

## 增量五：AGI 非 LOGIC 文字全覆蓋與 F8 切換

AGI 文字有三個來源，少抽一個就露英文：
1. LOGIC 訊息：`extract_agi.py`。
2. OBJECT 道具名(20 項：Wallet/Rose/Prophylactic…)：OBJECT 檔同樣是 `Avis Durgan` XOR(同 WORDS.TOK)，解密後抽 null 結尾字串。顯示走 `InventoryMgr` → `_text->displayText(name)` → `getChtTranslation`，加進 translation 表就會翻，不必改引擎。
3. SystemUI 引擎硬寫字串：道具欄標題「You are carrying:」、暫停、存讀檔提示、狀態列 Score/Sound。在 `systemui.cpp` 建構子內按語言 switch 寫死(有 RU/HE/FR 分支)，不走 content-key，要自己加分支。

### [HARD] SystemUI 兩個坑
- EGA 以字型檔存在啟用中文，`getLanguage()` 不是 ZH_TWN，switch 永遠不會命中 `case ZH_TWN`。在 switch 之後補 `if (_gfx->chtEnabled()) { ... }`，判 chtEnabled 不判 language。
- `agi.cpp` 內 `new SystemUI(...)` 早於 `_gfx->loadChtResources()`(設 `_chtEnabled=true`)，建構子讀到 false，中文分支不生效。把 `loadChtResources()` 移到 `new SystemUI` 之前。它只開 `lsl_big5.fnt`/`translation.tsv` 並建自己的 Big5Font，不依賴 `_font->init()`，仍在 initVideo 前，可安全前移。

### 狀態列
- `TextMgr::statusDraw` 用 `displayText`，已支援 Big5。
- 設 `_textStatusScore = "得分:%v3 / %v7"`(Big5)與 `_textStatusSoundOn/Off`。`%v3/%v7` 是 AGI 變數代換，`stringPrintf` 會填，要保留。
- 中文比英文短，score@col1 / sound@col30 不撞。黑字白底(charAttrib 0,15)與英文一致。

### F8 中英對照切換
- 獨立旗標 `_chtLangOn`，不重用 `_chtEnabled`(後者還 gate hi-res 與 Big5 繪製)。`getChtTranslation` 開頭 `if (!_chtEnabled || !_chtLangOn) return 原文/nullptr`。
- F8 在各引擎事件入口攔截並消費：AGI `processScummVMEvents` 的 `EVENT_KEYDOWN`、SCI `EventManager::getScummVMEvent`。不傳給遊戲腳本(SCI 腳本自己也綁 F8)，只在中文化啟用時攔。
- AGI 在當前訊息框原地重繪：`messageBox` 入口快取英文原文與 wanted 排版，F8 時 `drawMessageBox(getChtTranslation(原文))`。`drawMessageBox` 內部先 `closeWindow` 再畫，可重入。
- SCI 下一則生效：文字框與 transient port 狀態緊耦合，就地重繪風險高。
- 標題疊圖的 gate 也要加此旗標，否則出現「英文畫面配中文標題」。

### 內容為 key 的漏字盤點
- SCI 的 `extract_strings.py` 只抽 message/text，漏掉 script 內嵌的 Print/物件描述(如「You see alleys…」)。用 `SCI_DUMP_RES` dump 的 `script.*` 自寫抽取器，diff 翻譯表補齊。
- 選單按鈕 key 帶 padding 空格(`" Beer "`、`"  Save  "`)。key 與譯文都逐字保留空格(` 啤酒 `)。
- 同一選單內已譯項顯示中文、未譯項顯示英文，代表該 UI 走 `getChtTranslation`，補表即可，不必改引擎。

### 引擎內 Big5 字串
- C++ 字面值用 `\xNN` 逐 byte escape(比照 RU/HE/FR 分支)，不放裸 Big5 byte(檔案非 UTF-8)。
- [HARD] clang(macOS)的 `\x` 是貪婪的：`\xNN` 吞掉後面所有 hex 數字字元(0-9a-fA-F)，報 `error: hex escape sequence out of range`。例：`，`(=`\xA1\x41`)接 `ESC` 變成 `\x41ESC`，讀成 `\x41E`。GCC/mingw 放過，只有 macOS CI 的 clang 爆，Linux 本機測不出。
  - 修法：字面值串接打斷 `"\xA1\x41" "ESC"`，位元組相同。任何 `\xNN` 後緊接 hex 字元處都要插斷點，產生器可偵測 escape 後接 `[0-9a-fA-F]` 自動插入。
- 引擎硬寫字串用到的字須在烘出的字庫內。`build_cht.py` 從 translation 表譯文 value 取字，用到表裡沒有的字要先確認覆蓋。

## 增量六：年齡/問答驗證，一次通過永久免答

通過一次後，之後開機自動答過(片頭照留)。做法是逆向出遊戲把正解暫存在哪，讓遊戲告訴引擎，不背答案。完整逆向紀錄：本專案 `docs/45-sci-age-verify.md`(VGA/SCI)、`docs/40-agi-track.md` §7(EGA/AGI `v93`)。

### 破解流程(先靜態後動態，`rules/62`、`64`)
1. 靜態 dump 題庫：SCI `text.NNN`(LSL1 是 722/730/743…)用 `strings` 即可讀，每題文字第一個字元是正解編號(1-4)。AGI 在 LOGIC。
2. 動態 probe 找正解變數：在每次繪字都會過的入口掛暫時 probe，印當前 room 的 script locals 加文字。SCI 在 `GfxText16::Box()` 讀 `getScriptIfLoaded(getScriptSegment(720))->getLocalsBegin()`，對照「每題後遊戲顯示 `Correct`」確認格位。
   - LSL1：script 720 的 `local[4]` 是正解，`local[5]` 是題序(換題才變，用來偵測新題)。AGI 對應 `v93`(room 6)。
3. 輸入方式看畫面提示：年齡選單提示「Use the TAB key」，用 TAB 移動加 ENTER。a/b/c/d 問答直接按字母鍵(`'a'+(L4-1)`)。片頭與警告不主動注入。

### 引擎實作
- 合成鍵在事件輪詢前注入：SCI `EventManager::getScummVMEvent()` 開頭先送 `chtVerifyPendingKey()`(TAB/ENTER/字母)，回傳後才 poll 真實事件，優先於玩家輸入。否則玩家亂按 ENTER 會選中年齡選單焦點格 under 15 而被踢。
- 偵測(`Box()` 內同步排隊)與注入之間無事件迴圈空窗，local 一設好就答。同題選項回顯以「佇列非空」與 local[5] 未變擋重複。
- 年齡選單選中間成人格容錯大：目標「40 to 65」(TAB×3)，不選「19 to 39」。TAB 差一格，鄰格 19-39/66-99 仍是成人。
- 「已通過」雙保險：啟動時 `有存檔 || .chtok 旗標存在` 即啟用自動作答。每輪 `chtVerifyRoomTick()` 追蹤驗證 room 進出，曾進又離開視為通過並寫 `.chtok`(首次手動通過的玩家也會寫)。全新玩家第一次仍手動。
- 實機驗證(`rules/65`)：log 依序出現 `TAB×3`、每題 `auto-answer → Correct`、`left room 720 → now room 100`，然後寫旗標。無旗標時不應有 auto-answer。

### [HARD] 要一鍵跳過驗證，跳門，不要答題
- 「逐題自動作答」(保留片頭)與「一鍵略過」是兩種需求。一鍵略過時逐題模擬會撞題型繁多：常識題 TAB/字母、笑話題 `local[4]=0` 任意答案、手冊防拷題，過場推進方式各異。驗證只是擋在起始房間外的門，直接跳到門後。
- SCI：`_gamestate->setRoomNumber(N)` + `abortScriptProcessing=kAbortLoadGame`(打斷驗證控制項的 VM 阻塞迴圈，走 replay 恢復路徑進 room N) + `_gfxPorts->reset()`(清殘留對話框 window，同 `savegame.cpp` restore 路徑)。光設 room 不會打斷阻塞迴圈。
- AGI：keyboard 攔截後 `_text->closeWindow()` + `_game.exitAllLogics=true` + `cycleInnerLoopInactive()` + `newRoom(N)`(比照 AGI restore 從 inner loop 直接換場)。
- 起始房間：LSL1 EGA=room 11，VGA=room 100(皆老左酒吧外)。事件層攔 `Ctrl+Alt+X` 並一律消化，避免字元漏進 parser。
- 笑話題若要逐題答，偵測問句結尾 `?` 按 'a'，否則卡死。

## [HARD] 所有 ScummVM 中文化都 enable MT-32

- configure 一律不帶 `--disable-mt32emu`，讓 Munt 編入。`grep USE_MT32EMU config.h` 應為 `#define`。
- 發聲需 MT-32 ROM(`MT32_CONTROL.ROM` + `MT32_PCM.ROM`)。有版權，絕不隨引擎散布或入 GitHub，`.gitignore` 加 `*.ROM`。LSL1 用 1987 v1.07 老 MT-32 ROM。
- 完整包(dist-all/本機)可附 ROM：打包腳本從本機 ROM 目錄複製進遊戲資料夾，AppRun/.bat 設 `--music-driver=mt32 --extrapath=<游戲夾>`。
- GitHub/patch-only 不附 ROM，不設 mt32 預設。否則無 ROM 會彈一次阻擋框「MT-32 emulator cannot be used…」再回退 AdLib。文件教玩家自備 ROM 後於音效選項選 Roland MT-32。
- macOS CI(GitHub runner)拿不到本機 ROM，只開 mt32 能力，不設預設。
- 驗證：log 出現 `Falling back to MT32`(ROM 載入成功，Munt 先找 CM32L 才回退)且無 `cannot be used`。

## 相關
- SCI 繪字與 baked-art：`scummvm-sci-cht-localization`。打包：同檔「建置/打包踩雷」，Windows mingw 要保 config.guess，macOS 自編 SDL2 非 brew，另見 `mac-app-cross-pack`、BUILD.md。
- 正常玩家路徑驗收：`retro-game-playtest`。推廣片：`game-promo-video-ffmpeg` 與 `rules/93`。驗收對 reference 而非內部訊號：`rules/65`。
