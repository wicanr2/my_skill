# ScummVM/AGOS talkie 老遊戲繁中化：融合法、逆向對齊、資料解壓

觸發：ScummVM 支援的老遊戲(尤其 AGOS：Simon 1/2、Feeble Files、Waxworks)繁中化。有語音沒字幕、嘴動無字。要對齊兩個版本的遊戲資料。安裝檔是自訂壓縮(如 `.RED`)。
相關：`80`、`81`、`83`、`62`、`64`。來源：simon-the-sorcerer-cht(2026-07，魔法師西蒙 CD×Floppy 融合)。

## 1. [HARD] 先驗證來源版本的字幕完整度，talkie 版常缺字幕

CD talkie 版為塞語音，常把對白文字拿掉。Simon 1 CD 英文版：ScummVM `engines/agos/agos.cpp` 註解 `// English and German versions don't have full subtitles`，且對英文版強制 `_subtitles=false`。實測 CD 比 floppy 少約四成(字串表 368 vs 694、對白約 1461 vs 3342)。

- 別預設 CD/talkie 版可翻。先比對 floppy 與 CD 的字串/對白數(GAMEPC 檔頭字串數、TEXT 檔行數)。
- 缺字幕就融合：以文字完整的 floppy(pre-talkie)版為字幕來源，加 CD 版的語音。

## 2. [HARD] 注入以行的身分(id)為 key，不用英文原文比對

在引擎取字串處(AGOS `getStringPtrByID(stringId)` 出口)依 id 查譯表，譯表為 `id → 譯文`。同一出口也供比較或查找時要先 gate，見 `knowledge-base/retro-cht/localization-display-semantic-isolation/SKILL.md`。語音-only/空字串的行沒有英文可比對(script 是 `NULL_STRING`)，英文當 key 救不了。有語音的行以 `speechId` 為 key，無語音旁白以 `stringId`。

## 3. 對齊兩版資料：重用引擎自己的反組譯器

要把 floppy 文字對到 CD 的 speechId，重用引擎內建 script disassembler：ScummVM AGOS 的 `dumpAllSubroutines()`/`dumpOpcode()`(`debug.cpp`)，`getSubroutineByID` 會自動載入 tables，遍歷即 dump 全部子程式及每個 opcode operand(`'T'` 印 `"文字"(id)`，`'W'` 印數值/speechId)。

- 在 `go()` 載入後加旗標觸發 dump 並退出，對兩版各跑一次(SDL dummy 影音 headless)，依「子程式 ID + opcode 位置」逐句配對。實測 1655 子程式 1:1 對齊、0 mismatch。
- 不自寫 bytecode parser：opcode 表與 operand 編碼複雜易錯。

## 4. 資料被自訂壓縮鎖住：DOSBox-in-docker 跑原版安裝

安裝檔常是自訂壓縮(Adventure Soft 的 "RR" 格式 `GAME.RED`)，沒現成解壓器時不硬逆向，用 docker 內 DOSBox 跑原版 `INSTALL.EXE` 讓它自己解。

- 多磁片雷：安裝器靠 `DISK.ID` 驗證插第幾片，三片混一資料夾只解第一片。
- 解法為目錄熱抽換：A: 掛可寫目錄先放 disk01，容器內 loop 監看輸出檔數。停滯就 `rm -f` 換成下一片檔案(含該片 DISK.ID)再送 Enter。
- 全程 `SDL_VIDEODRIVER=dummy` 加 `xdotool` 無人值守。

## 5. 渲染：CJK 24px 加大引擎文字緩衝

引擎文字緩衝照原版小字型算。AGOS 字幕 sprite 只額外配 6400 bytes(`res.cpp` `loadVGAVideoFile` id2type2：「2 lines × 320 × 10px」)，24px 全形中文會溢位，要加大(6400→40000)。視窗文字(動詞列/物件名)走獨立 surface 繪字路徑，`windowPutChar` 要處理 Big5 雙位元組並前進正確欄寬。字級 24px，不縮字塞小位(見 `81`)。

## 6. 硬編碼 UI 要在原始碼加 ZH 分支

動詞列(`verb.cpp` `english_verb_names[]`)、存讀檔訊息(`saveload.cpp`)、防拷提示寫死在引擎，不經 `getStringPtrByID`，查表攔不到。在原始碼加 `case Common::ZH_TWN`(或以 `_chtActive` 判斷)提供 Big5 字串。防拷可用引擎內建 `_copyProtection=false` 的自動填答路徑 bypass。

## 7. 先查有沒有 PC98 移植，有就白撿一套 CJK 高解析畫布

做 ScummVM 老遊戲 CJK 中文化前，先查該引擎有沒有 PC98 或 FM-Towns 移植。這兩平台原生顯示日文漢字，引擎多半已內建「邏輯低解析加高解析疊層」的 dual-layer CJK 基礎設施，沿用即可，不必自己拉畫布、改幾十處座標。

- 查法：grep 引擎原始碼 `kPlatformPC98`/`kPlatformFMTowns`/`_internalWidth`/`_scaleBuf`/`hi-res`/`dual layer`。命中就照它的路數擴到目標版本。
- AGOS 實例(Elvira1 PC98，Simon1 沿用)：
  - `_internalWidth/_internalHeight`(= `initGraphics` 尺寸)與邏輯 `_screenWidth/Height` 分離。PC98 時 `<<=1`(320×200→640×400)。
  - `getBackendSurface()` 回邏輯 320×200 `_backBuf`(遊戲照原座標畫，零改動)。`updateBackendSurface()` 把它 2x 放大到螢幕，並用 640×400 `_scaleBuf` 疊層合成(`v1 ? v1 : v0`：疊層有像素就蓋過放大底圖)。
  - 游標 2x upscale、滑鼠 `_mouse >>= 1`(640→320 還原給 hitarea)都已為 PC98 寫好。
- 做法：把這些 `if (ELVIRA1 && PC98)` 條件 OR 上自己的旗標(如 `_chtHires`)，在 `init()` 依「CHT 資產在場」預先決定並設 640×400。中文字畫進 `_scaleBuf`，原生點陣、相對變小、清晰不擠，解掉 `81` 的「縮字 vs 塞不下」兩難。
- 比自拉畫布好：自拉要改約 40 處繪製座標加滑鼠/游標/fade，破壞相容。PC98 那條路引擎已驗證過。

## 驗收(呼應 `63`)

以「實機看得到中文加 dump 未翻歸零」為準，不信譯表自報條數。遊戲原檔、語音、磁片映像、英文文字萃取全程 gitignore，push 前精確 grep 複檢。
