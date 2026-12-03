---
name: rise-of-the-dragon-cht
description: 把 ScummVM DGDS 引擎遊戲（Rise of the Dragon / Heart of China / Willy Beamish）做繁體中文化 + 全平台打包的 SOP。觸發：「Rise of the Dragon」「火龍之吼」「孟波」「DGDS 中文化」「ScummVM dgds CJK」「TTM 字串」「STORE AREA」「電腦/視訊電話畫面英文」「捷運站名沒翻」「對話名牌英文」「Android APK 注入遊戲」「liboboe.so not found」「eglCreateWindowSurface」「全平台 FULL 打包」「片頭標題加中文副標」「中國之心/威利奇遇記 title」「drawTitleSubtitle」「毛筆/楷書/草書字型繁體國覆蓋」「日文字幕模式/F8 日文」「Big5+SJIS 第二編碼字型」「whisper 聽寫日配」。
---

# Rise of the Dragon（ScummVM DGDS）繁中化與全平台 ship

DGDS 引擎(Dynamix 1990)走 engine-side overlay：patch ScummVM，在繪字處攔截、查表，用點陣 CJK 字型重畫到 hi-res 疊圖層，不改遊戲資料。

- repo：ROTD `git@github.com:wicanr2/Rise-of-the-dragon-cht.git`、HOC `heart-of-china-dos-cht`、Willy `the-adventures-of-willy-beamish`。
- patch base ScummVM commit：ROTD `f4526cf`、Willy `ae89011b`(換遊戲時 CI `SCUMMVM_COMMIT` 要對齊 fork 的 base)。
- 引擎改動全在 `patches/dgds-cjk.patch`，從本地 scummvm-src 工作樹 `git diff HEAD -- engines/dgds/` 重產。

## 0. 產物

| 產物 | 流程 | 改後要做 |
|---|---|---|
| 資料 | `translations/zh.json`(UTF-8) → `tools/build_translation.py` → `build/zh.dtr`(DTRN，Big5) | 重建 zh.dtr 重新部署各平台，免重編 |
| 字型 | `tools/build_cjk_font.py` → `dragon_zh{12,16,24}.dcjk` | 重新部署 |
| 引擎 | `patches/dgds-cjk.patch`(`engines/dgds/*`) | 重編全平台 |

## 1. 三條繪字路徑，各有 CJK hook

漏一條就有英文殘留。

| 路徑 | 來源 | hook | 查表 |
|---|---|---|---|
| 對話內文 | SDS scene dialog | `dialog.cpp` `drawForeground` | `lookupDialog(scene, num)`，鍵 `"<scene>:<num>"` |
| 對話名牌/選單/REQ 標題 | dialog title(冒號前)/menu/request header | `request.cpp` `drawHeader` | `lookupUI(header)`，鍵 `"UI:"+trim` |
| TTM 畫面文字(電腦/視訊電話/捷運/保全鍵盤) | TTM script drawString op `0xa2X0` | `ttm.cpp` 該 case | `lookupUI(str)`，鍵 `"UI:"+trim` |

- 名牌(KARYN / MAYOR VINCENZI)由 `drawType2` 取 `_str` 冒號前當 title，用英文原字串。`drawHeader` 已有 `lookupUI` hook，zh.json 補 `"UI:<英文名牌>"` 即可(純資料)。名牌一律大寫，鍵也要大寫。
- 撈名牌：解析 `dialogs_en.json`(list of {scene,num,text})，每筆 text 中「冒號緊接 `\r`」的冒號前即 title。ROTD 有 84 個。

## 2. TTM 字串靜態抽取

`tools/extract_ttm_strings.py`：用 `tools/dgds_volume.py --extract` 抽出所有資源，取每個 `.ttm` 的 `TT3:` chunk(script，需 `dgds_chunks.decompress_blob`)，逐 op 走訪，`code & 0xFFF0 == 0xf100..0xf190`(SET STRING 0-9)即顯示字串。

- op 格式：`op = code & 0xFFF0`，`count = code & 0x000F`。`count==0x0F` 為字串運算元(null-terminated，偶數對齊，讀完若奇數補 1 byte)。特例 `0xaf1f/0xaf2f` 是點列表。其餘是 `count` 個 u16。
- `TAG:` chunk 是內部 frame 標籤(「City Hall Label」)，不抽。
- 抽完 diff 掉 zh.json 已有的 `UI:` 鍵，缺的一次補齊(ROTD 補 44 條)。
- 空格逐字對：`"UI:To:    William Hunter"`(4 空格)、`"UI:From:  Mayor Vincenzi"`(2 空格)。`lookupUI` 只 trim 頭尾，內部空格保留。

## 3. TTM 持久層(STORE AREA 模型)

TTM 畫面文字畫一次後由 ADS hold。英文持久靠 STORE AREA op `0x4200` 存進 `_storedAreaBuffer`，每幀 transBlit 回來。CJK 是 hi-res overlay(present 時最後畫)，與 stored-area 的像素模型不同步：

| 症狀 | 錯誤做法 | 正解 |
|---|---|---|
| 訊息閃一幀就消失 | overlay 每幀被 `clearDeferred()` 清 | 獨立持久層 `_deferredBg`(per-frame clear 不碰) |
| 切 NEXT/PREV 多則疊加 | `_deferredBg` 只累加 | 每行帶 `committed` 旗標 |
| 切到頭像/關閉後舊文字殘留 | 換場景才清 | STORE AREA → `commitBg(rect)` |
| PLAY 播放動畫時標題浮在臉上 | 只 hook ttm.cpp STORE AREA | 也要 hook talking-head |

最終模型(cjk.h/cpp、ttm.cpp、head.cpp、dgds.cpp)：
- `deferLine(..., persist=true)` 進 `_deferredBg`(committed=false)，立即顯示且持久。
- `commitBg(rect)`(ttm.cpp `0x4200` 呼叫)：移除 rect 內已 committed 的舊行，把 rect 內新行標記 committed。換訊息即替換不疊加；PLAY 切頭像時 STORE AREA 覆蓋標題區但無新文字，標題被移除。
- 沒有 STORE AREA 的畫面(地鐵 `emp1.ttm` 0 個)：行維持未 committed，持續顯示，靠 `clearDeferredBg` 在換場景/F8 時清。
- talking-head 動畫(`head.cpp` `TalkData::drawAndUpdateVisibleHeads`，與 CDS env STORE AREA 是不同機制)：每幀畫臉後 `clearDeferredBgRect(head._rect)`。sprite 同理：`ttm.cpp` 畫 sprite 後與 `head.cpp` CDS 畫頭後呼叫 `clearDeferredBgRect(sprite rect)`，名牌才不浮在臉上。
- `clearDeferredBg()` 在 F8 切語言(cjk.cpp 三個 mode 函式)與換場景(dgds.cpp `changeScene`)呼叫。
- 座標都是 320×200 space。CJK 行高約 `fontHeight()/2 + 1`。
- 先用 `extract_ttm_strings` 確認哪些 ttm 有 STORE AREA 再決定模型。

## 4. 對話選項版面

- 選項清單在 zh.json 以 `\r\r` 分隔，24px CJK 下每個雙換行多 25px 空行，間隔過大且超出對話框。把含「1. 2.」編號的選項清單 `\r\r`→`\r`(純資料。ROTD 125 條、Willy 46 條)。
- 高亮反光條：`drawForeground` CJK 路徑原本在高亮邏輯前就 return，且英文 char offset 對不上中文。改用選項編號匹配(中英文選項都以 `N.` 開頭)重繪該行為 `_selectonFontCol`。多選單溢出時 `zystart` clamp 在框頂。
- 對話框長到容納：24px CJK 比原英文小字型高，3 行以上對白會超出下緣。`dialog.cpp drawType2` 繪製前先 `wrapText` 算 CJK 行數，把 `_rect.height` 往下長到剛好容納(`need = lines*lineHeight + 13 + (title?11:0)`，clamp 在 `200 - _rect.y - 1`)。HOC 同款(用 `_fileNum?fileNum:sceneNum` 查鍵)。
- 三者(`\r\r`→`\r`、自動長高、`zystart` clamp)並用，24px 三選項才全進框。

## 5. 譯名

以 `CONTEXT.md` 譯名表為準。
- 主角 Blade/William Hunter → 孟波(City Hunter 盜版梗)。姓 Hunter→獵人或省略。說話人 `BLADE:`→`孟波：`。
- 批次正名只改 value 不動英文 key，規則長/複合在前(威廉·杭特→孟波、杭特先生→孟波先生、威廉→孟波)。
- 其他：阿香(Karyn)、老傑克(The Jake)、鄧黃(Deng Hwang)、強尼阿廣(Jonny Qwong)、文森奇市長(Mayor Vincenzi)、巴哈姆特(Bahumat)、蛇仔(The Snake)、陸(Chen Lu)。

## 6. Android：CI 空殼加本地注入(遊戲不上 GitHub)

CI(`.github/workflows/build.yml`)只編引擎與資產。本地 `tools/inject_android.sh`(Docker，host 乾淨)把遊戲注入 CI 的 base APK 再重簽。

| 症狀 | 真因 | 修法 |
|---|---|---|
| `liboboe.so not found` | `libscummvm.so` 動態連 `-loboe`，CI 只在 build sysroot 連結，沒打包 runtime `.so` | 注入 oboe 1.9.0 arm64 `liboboe.so`。configure `7782` 硬連 `-loboe`，oboe 無法關(OpenSL ES 已移除) |
| `libc++_shared.so not found` | 預編 oboe 是 c++_shared | 加 `libc++_shared.so`(從 NDK r26d sysroot 抽，快取 `build/android_libs/`) |
| `eglCreateWindowSurface() UnsupportedOperationException` 秒退(Galaxy S25+/Android 16) | surface race | `patches/android-surface-race.patch` 讓 Java `initSurface()` 等到 surface 有效再建 |
| 遊戲不進 launcher | ScummVM 只展開 APK 內層 `assets/assets/` 樹(照 `MD5SUMS`)並 mass-add `files/assets/games/*`。`android.cpp updateStartSettings` 只在 `assets_updated` 時 mass-add | 遊戲放 `assets/assets/games/<id>`(雙層)，並把檔案登錄進 `assets/MD5SUMS`(路徑 `assets/games/<id>/<f>`) |
| 要直接進遊戲 | | `patches/android-autostart-rise.patch` 改 `ScummVMActivity` `intentData==null` → `{"ScummVM","rise"}`(android-job-only，不碰桌面) |
| 16KB 對齊警告 | `extractNativeLibs=true`，僅警告不致命 | 全清需三顆 `.so` 都 16KB-aligned(oboe/libc++ 無對齊版，libscummvm 要 `-z max-page-size=16384`)，成本高、低優先 |

adb debug 用 Docker：`--privileged -v /dev/bus/usb:/dev/bus/usb` 並裝 adb。手機開 USB 偵錯(會多一個 class 255 / iInterface=ADB 介面才看得到)。`tools/adb_debug.sh` 一條龍：確認 ABI、重裝、logcat 抓 crash。

## 7. 全平台 FULL 打包(含遊戲，自留，勿散布)

`scripts/package_full.sh [linux|appimage|windows|mac]`：
- Linux：本地 scummvm-src 直接 build。
- AppImage：`package_appimage.sh` 重打 `dist/rotd-cht-linux-x86_64`(用更新後的 Linux bundle)。
- Windows：`build_windows.sh`(Docker mingw 交叉編譯本地 scummvm-src 工作樹)。exe 預設未 strip(89MB)，用 `x86_64-w64-mingw32-strip` 降到 26MB。
- Mac：CI `macos-14` runner 出 `.app`(dylibbundler)。`package_full.sh mac` 套 CI `.app` 加遊戲加 `玩-rotd-cht.command`。
- Android：CI base APK 加 `inject_android.sh`。

改引擎：全平台重編(Mac/Android 走 CI push，Linux/Win/AppImage 本地)。只改翻譯：重建 zh.dtr，部署各包(Linux `share/rotd-cht/`、Win/Mac `extra/`、Android bundle、AppImage 在映像內)。每次部署後 `find dist -name zh.dtr -exec md5sum` 確認全一致。

[HARD] 遊戲/BIOS/disc/`dist/`/`game_en/`/`screenshots/` 全 gitignore，永不 push。CI 只產引擎加資產。完整包標「請勿散布」。

### 7b. 改引擎後重打包的順序

Mac／Android 的 binary 由 CI 從 patch 編，本機只有 Linux binary：

1. 重產 `patches/dgds-cjk.patch` 並 push（push 前先取得授權），CI 才會編出含新功能的 Mac／Android。把新資產注入舊 CI binary 沒用：引擎沒載入那條路徑，新 enum 也不在 `_avail`。
2. CI 跑的同時（約 8 分鐘）本機重打 Linux base bundle、`build_windows.sh`、`package_full.sh linux/appimage/windows`。AppImage 繼承 Linux bundle 的 `share/rotd-cht/`。
3. CI 完成後 `gh run download <id> -n rotd-cht-android -n rotd-cht-macos -D dist/ci`，再 `package_full.sh mac` 與 `inject_android.sh`。
- 新語言或資產要同步進每個 asset list：`package_linux.sh` ASSETS、`build_windows.sh` extra 迴圈、`build_macos.sh` cp、`inject_android.sh` refresh 迴圈、`package_full.sh` mac graft。CI 不建 `de.dtr`／`ja.dtr`（來源 JSON 是 gitignore 的版權素材），Mac 與 Android 從本機 `build/` 補。
- `nohup cmd &` 的 task 立刻 exit 0，那是 launcher。用輸出檔時間戳確認 build 真的跑完。

## 8. Heart of China(HOC)與 ROTD 的差異

HOC(Dynamix 1991，gameid `china`)與 ROTD 同引擎、同 overlay 機制，SDS/DDS 版本較新。

| 項目 | ROTD | HOC |
|---|---|---|
| 索引檔 | `VOLUME.VGA` | `VOLUME.RMF`(同格式，`dgds_volume.py` 直接吃) |
| SDS/DDS 版本 | ` 1.211` | ` 1.216` |
| 對白存放 | inline 在 SDS，key `(scene,num)` | 72 個 `D<N>.DDS` 檔，key `(fileNum,num)` |
| 對白量 | 2,386 | 4,651 |
| UI | `*.req` | `hinv.req` / `hvcr.req` / `hoc.rst` |
| 內建中文字型 | 無 | `chinese.fnt`/`china.fnt`/`hoc.fnt`(劇情有中文場景) |

- version ≥1.214 的 `SDSScene::parse` 不呼叫 `readDialogList`。對白改由 `Scene::loadDialogData(fileNum)` 從 `D<N>.DDS`(packed `DDS:` chunk：magic+ver+id+dialogList)載入，`dst._fileNum = fileNum`。
- `readDialogList` 在 1.216：`isVersionOver(" 1.216")` 恰為 false(strncmp==0)，不讀 `talkDataNum/talkDataHeadNum`。抽字工具 `tools/extract_dds.py`(port 自 scene.cpp，4651 句 0 失敗)。
- 對白鍵要 game-agnostic：`dialog.cpp drawForeground` 用 `int dlgKey = _fileNum ? _fileNum : engine->getScene()->getNum();`。HOC 走 DDS fileNum，ROTD 走 scene，同一 binary 通吃，不必 game-id 分叉。
- `_str` 仍含 `NAME:\r` 名牌。drawType2 拆冒號前當 title 走 `drawHeader`→`lookupUI`(`UI:CHI`→趙奇)，body 走 `drawForeground`→`lookupDialog`。HOC 對白譯文存 body-only，名牌另存 `UI:` 鍵。
- autopilot `dlg` 支援 `F:N`：`autopilot.cpp` 'd' case 解析 `c.name` 的冒號 → `showDialog(fileNum, dlgNum)`(fileNum 0 為 ROTD 舊行為)，才能強制觸發 HOC DDS 對白做截圖 QA。
- CJK 字型、DTRN 打包、F8 setMode、TTM 持久層、三繪字路徑完全沿用 ROTD。patched scummvm-src 工作樹可 `cp -a`(HEAD=f4526cf + 未 commit 的 CJK patch + build cache)，只改 dialog.cpp/autopilot.cpp 兩處，增量重編。
- 譯名走民初冒險通俗派(1930s 中國環球冒險)：Lucky→老馬、Chi→趙奇、Kate→凱蒂、Li Deng→李鄧。

## 9. Willy Beamish(威利奇遇記)：最新版 DGDS

Willy(Dynamix 1992，gameid `beamish`/`GID_WILLY`)是 DGDS 最新版(SDS/DDS ` 1.224`)。

| 項目 | HOC | Willy |
|---|---|---|
| 索引檔 | `VOLUME.RMF` | `RESOURCE.MAP`(同格式，3402 資源) |
| 版本 | ` 1.216` | ` 1.224` |
| DDS/對白 | 72 檔 / 4651 | 68 檔 / 2105，key `(fileNum,num)` |
| talkie | 無 | CD 配音版：2158 `.cds` + 62 `.tds`(頭像動畫與語音，無文字) |
| UI | `hinv.req`… | `winv.req` / `wvcr.req`，字型 `willy/comix_16/wvcr.fnt` |

- 版本述詞會反轉：` 1.224` 時 `isVersionOver(" 1.216")` 為 true，多讀 `talkDataNum` + `talkDataHeadNum` 兩個 u16。HOC 的抽字器照搬會錯位。解法：動態版本述詞(從檔案自己的 ver 字串算 over/under，鏡射 `strncmp(_version, v, _version.size())`)，一支 `extract_dialogs.py` 通吃所有 DGDS 版本。
- talkie 字幕仍在 DDS `_str`，CDS/TDS 不含可譯字。翻 DDS 即翻完全部字幕，不必碰 CDS。遊戲內 `Alt+B`/`Alt+T` 開關字幕/語音。
- 名牌做法(比 HOC body-only 通用)：完整 `_str`(含「名字：\r」)存進譯文。`drawForeground` CJK 路徑鏡射 drawType2，僅當 `_frameType==kDlgFrameBorder`(txt!=_str)時剝掉開頭「名字：\r」前綴(Big5-aware：全形「：」=`0xA1 0x47`，冒號須緊接 `\r`)。
  - 名牌另由 `tools/gen_ui_names.py` 從 en/zh 平行資料自動生成 `UI:<英文名>→<中文名>`(182 條，majority vote)。
  - 優點：名牌與內文譯名一致。非 type-2 對話(type-1/3/4，名字不切成牌)保留名字在 body，HOC 的 body-only 對這些會掉名字。
- patch 套用：ROTD `dgds-cjk.patch` 對現行 ScummVM master(非只 f4526cf)`git apply` 仍乾淨。Willy 專屬只動 `cjk.cpp`(字型檔名 `beamish_*` 依 `GID_WILLY` 泛化)、`dialog.cpp`(game-agnostic key 加名牌剝除)、`autopilot.cpp`(`dlg <file> <num>` 雙數字參數)。
- 譯名走 1990s 兒童冒險喜劇：主角忠實(Willy→威利)，配角玩梗(Nintari→任天哩，戲仿梗考古)。

### 9b. Willy 的新坑

- 名牌置中對矮牌會切頂：ROTD `request.cpp drawHeader` 的 `cjkY = htop + (hheight - cjk.fontHeight())/2` 為 Dragon 高牌調的。Beamish 牌框比 24px CJK 矮(`hheight`≈8 < `fontHeight()`=12，320-space)，置中算出負 offset，名字往上推被橘框切。修法 `if (cjkY < htop) cjkY = htop;`(game-agnostic)。換遊戲必查名牌牌框高度。
- LQA「ZH16 vs ZH24 文字不一致/亂碼」多半誤報：兩種字級共用同一份 zh.dtr，16×16 小字易被看成別字(唯→咋、法→泓)。先從 `.dcjk` 抽 glyph 比對(`big5LinearIndex`→offset→印 ASCII 點陣)，再決定要不要重做字型。
- 《軟體世界》34/35 期攻略(作者阿寬)轉寫進 `docs/`，當 1990s 術語 oracle。人名拼字以 `dialogs_en.json` 為準，雜誌有 OCR/人工翻譯誤差(Nintari→NINTAW)。寵物青蛙是 Horny(霍尼，遊戲出現 40 次)，Sparky 出現 0 次。
- 文化在地化可跨翻譯直接重寫：六個美式電台戲仿(KROK/KMED/KTOK/KBAT/KGOD/KNTY)整組換成 1992 台灣電台(中廣青春網/地下電台賣藥/凍蒜伯政論/中華職棒/佈道/台語金曲)。改 zh.json value 加 `UI:<台呼號>→<台名>` 名牌即可(純資料)。中等台味，台語詞點綴不通篇。
- 打包值：CI game id `beamish`，資產 `beamish_zh{16,24}.dcjk`，Android 多套 `android-autostart-beamish.patch`(rise→beamish)。Windows 本機 mingw 可重用 `rotd-emu` image。Android `inject_android.sh` 用雙層 `assets/assets/games/willybeamish`，`liboboe.so`/`libc++_shared.so` 可從 ROTD `build/android_libs/` 直接 cp(arm64 共用)。
- wine 測 Windows exe(容器內，通則見 `rules/82`)：
  - `WINEDLLOVERRIDES="mscoree,mshtml="` 跳過 mono/gecko 安裝對話框。先 `wineboot --init` 等完成再跑。
  - autopilot 的 `saveShot` PNG 在 Windows 會寫 0-byte，改用 `import` 截 X root。
  - 某些環境 wine prefix 初始化不全(`could not load kernel32.dll, status c0000135`)，exe 跑不起來，與 exe 無關。fallback 用 build provenance：exe 時間戳在改碼之後、`build_windows.sh` 每次 clean rebuild、同一份 patched source 的 Linux build 已實機驗證，即判定 Windows exe 含該功能(stripped exe 的 `strings` 找不到符號屬正常)。

## 10. 片頭標題中文副標 overlay

需求：片頭定格的英文藝術字標題(HOC "HEART OF CHINA" / Willy "Willy Beamish")下方疊一行中文片名(中國之心 / 威利奇遇記)。這是第四條繪字路徑，與 §1 三條無關。

- hook 點在 `present2x` 疊 hi-res 層(`dgds.cpp` `flushDeferred` 之後)，不改遊戲自己的片頭繪製碼。`CJKSupport::drawTitleSubtitle(dst)` 在 640×400 CLUT8 buffer 上畫。
- latch 在標題背景檔名：`isCJK() && _backgroundFile.hasPrefixIgnoreCase("TITLE")`(HOC 是 `TITLE.SCR`；Willy latch `TVNNI/INTROHW/NITTIT`，加 `_titleTicks` 短閂橋接定格時的 bg 翻頁)。找對 bg 名：加暫時 `warning("%s", _backgroundFile.c_str())` 跑片頭看序列(DYNAMIX.SCR→`TITLE.SCR`)。
- 別 hook HOC `hoc_intro.cpp draw2()`：那是捲動 cinematic(選「播放片頭」才走，`init()` 載 `xx.scr`)，不是開機就定格的 attract 標題。attract 標題是 TTM 畫在 `TITLE.SCR` 上(TTM drawScreen op 才 setBackgroundFile，HocIntro 直接 drawScreen 不設)。
- 同一張 bg 內分相，用像素取樣：`TITLE.SCR` 先閃遊戲原生毛筆中國之心，再定格英文 logo，只想在英文那相畫。不偵測紅色「HEART OF」(古地圖銅棕底偏紅會誤判)，改偵測毛筆相獨有的青綠 ink(低中區 y≈300 取樣，`r<110 && g>110 && b>110` 計數大於閾值即毛筆相，`return` 不畫)。
- 大字/毛筆字用編譯進引擎的 1bpp 遮罩，不用 24×24 Big5 點陣字(太小又非書法)：`tools/build_title_mask.py` 用毛筆 TTF 把片名渲成 1bpp 遮罩，產 `engines/dgds/hoc_title_glyphs.h`(免外部資產，全平台自動帶)。`drawTitleSubtitle` blit 遮罩：8 向 offset 畫深色描邊加金色填，色用 `nearestPalIdx(pal,r,g,b)` 從當下標題調色盤挑最近 index(金約 245,208,120；深邊約 26,30,40)。換字只重跑工具。
- 繁體毛筆字覆蓋：開源行書/草書(ZhiMangXing/LiuJianMaoCao/MaShanZheng)都簡體取向，只有「中之心」缺繁體「國」(`fontTools getBestCmap` 驗 3/4)。只有 AR PL UKai(楷書毛筆)四字繁體全備。真繁體草書開源字幾乎不存在，要更草只能混字或自備。
- patch 要含新檔：`hoc_title_glyphs.h` 未追蹤，`git diff HEAD` 不含。先 `git add` 再 `git diff HEAD`，才以 new-file 進 patch。在 pristine base 以 `patch -p1 --dry-run` 驗證乾淨套用。
- 換引擎後重打包：
  - `package_full.sh do_windows` 只在 exe 不存在才重編，要刪 `dist/hoc-cht-windows-*` 快取強制 mingw 重建，否則包到舊 exe。
  - Android `inject_android.sh` docker build 超過 400s。不要包 `timeout 400 ... | tail`(pipe 把 timeout 退出碼蓋成 0，中途被砍還以為成功)。背景無 timeout 跑，等 `SIGNED OK`。

## 11. 第二編碼字型：Big5 與 Shift-JIS 共存的日文字幕模式

F8 第 N 個顯示模式。一個引擎兩套雙位元組編碼，繪字路徑依當下字型的 encoding 旗標查表。

- 語料：日版 Sega CD 是真人日配（SD4 是聲音，不是文字），用 `faster-whisper` 聽寫成 `ja.dtr`（DTRN、`lang=3`、Shift-JIS bytes）。用字有出入，結構與時間軸對得上每句。
- 選編碼前先測覆蓋率：同一份台詞 Shift-JIS 99.7%（3/1006 失敗），Big5 13%。
- 字型 `tools/build_jp_font.py`：Shift-JIS 索引 24×24、`encoding=1`，來源 Noto Sans CJK JP（ttc `index=0`）。線性索引：lead `0x81-0x9F`→0-30、`0xE0-0xFC`→31-59；trail `0x40-0x7E`→0-62、`0x80-0xFC`→63-188；`index = leadoff*189 + trailoff`，共 11340 槽。
- 引擎：`BitmapFont` 加 `byte encoding`（0 Big5、1 SJIS），`loadFont` 存入。`charIndex(b1,b2)`／`isLeadByte(b)` 依 `_enc` 分派，`selectActiveFont()` 設 `_enc`。`stringWidth`、`wrapText`、`drawDeferredLine` 三處改用這兩個函式。`dragon_ja24.dcjk` 與 `ja.dtr` 都在才把 `kDispJA` 放進 `_avail`。
- 硬寫 Big5 索引的地方要擋：`drawTitleSubtitle` 在 `_enc != 0` 時 `return`，否則亂碼。
- 驗證：`autopilot.txt` 的 `lang N`（0 EN、1 ZH24、2 ZH16、3 DE、4 JA）→ `dlg <num>` → `shot <name>`，`scripts/qa_run.sh` 在 Xvfb 跑。JA→ZH→JA 來回切，確認字型、overlay 與名牌都切回。

不適用：非 DGDS 的 ScummVM 引擎，或非 ScummVM 老遊戲(看 `classic-mac-c-game-sdl-port`)。
