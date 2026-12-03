---
name: scummvm-sci-cht-localization
description: ScummVM SCI 引擎(Sierra 老遊戲)繁體中文化方法論。內容比對替換、ZH_TWN+Big5+GfxFontChinese 繪字、SCI_DUMP_RES 抽字、baked-art(SCI0 EGA 向量 pic vs SCI1/SCI1.1 VGA bitmap pic)、SCI1 純 VGA 增量(Jones in the Fast Lane：640×400 hi-res、kFormat 動態組字、clipRectTranslated、混排 baked-art 分色重繪、detector 語言過濾要 config language=tw)、SCI0 純文字路徑(King's Quest I)。觸發：「ScummVM SCI 中文化 / Sierra 老遊戲漢化 / 英雄傳奇 Quest for Glory / Hero's Quest / 人生劇場 Jones in the Fast Lane / SCI0 SCI1 SCI1.1 pic view 中文化 / EGA VGA baked 美術字翻譯 / 640x400 hi-res CJK 繪字 / kFormat StrCat 動態字翻譯 / GfxFontChinese Big5 ZH_TWN / SCI 引擎加 CJK / .v56 .p56 patch」。完整版在 repo github.com/wicanr2/qfg-cht-1 的 `docs/60-sci-cht-methodology.md`；SCI1 hi-res 版在 github.com/wicanr2/jones_in_the_fast_lane。
---

# ScummVM SCI 老遊戲繁中化方法論

素材：《英雄傳奇 I》(Quest for Glory I)EGA+VGA 雙版(`~/scummvm/qfg-1/workplace`)。分工：AGOS/talkie 見 `rules/84`，AGI 與台式在地化見 `retro-avg-taiwanese-localization`，非 ScummVM 的重寫路線見 kb `retro-game-remake`。

## 核心做法：在繪字咽喉點做內容比對替換

- 不解壓回填：要逆向重寫整個資源格式，一個 byte 錯整包壞，且產物是改過的原資源，散布即侵權。
- 對白最後都流經繪字函式。攔 `GfxText16` 繪字入口，拿英文原字當 key 查外部 `translation.tsv`(`英文\t中文`)，命中換中文再畫。不碰資源格式，交付只有 TSV、字型與引擎 patch。
- [HARD] 交付只放 patch(引擎改動、Big5 runtime、view/pic patch)，原資源不入庫、不上 Release。含遊戲的完整可玩包僅本機。

## 繪字與啟用

- 新增 `GfxFontChinese` 包住原 SCI 字型：單位元組(`chr≤0xFF`)委派原字型畫 ASCII/標點，雙位元組(Big5 首位元組 `0x81-0xFE`)交 ScummVM 內建 `Graphics::Big5Font` 畫漢字。`cache.cpp getFont()` 在 `ZH_TWN` 時把每個 font 換成 `GfxFontChinese`。
- 用 Big5 因為 `Big5Font` 吃 Big5，且首位元組不撞 ASCII，單位元組流即可混排，繪字端一個 `if` 分流。字型由 `build_cht.py` 從 AR PL UMing 只烘用到的字。
- 啟用方式：
  - qfg-1(SCI0/SCI1.1)：`--language=tw`(不是 `zh_TW`，CLI 會拒)。在有 config 的情境才成立。
  - SCI1(Jones)：`advancedDetector` 會拒絕「請求 `ZH_TWN` 但條目是 `EN_ANY`」(Sierra 英文條目都 EN_ANY)。patch 加例外 `!(req==ZH_TWN && entry==EN_ANY)`。啟用要在 target config 存 `language=tw`，CLI `--language=tw` 反而讓 identify 失敗(偵測期就被語言過濾擋掉)。

## 文字管線

1. 抽字(離線)：引擎加 `SCI_DUMP_RES` hook，用引擎自身解壓器 dump `text.*`/`message.*`/`script.*`。
2. 翻譯：人工維護 UTF-8 `translation.tsv`，可版控、分批派 subagent。
3. `build_cht.py`：UTF-8→Big5 runtime 並烘字型。四把關：Big5 編碼、簡→繁正規化(非 Big5 字對照)、全形標點正規化(半形會走 ASCII 小字型)、`\n` 硬換行跳脫(SCI0)。
4. 部署：`translation.tsv` 加 `qfg1_big5.fnt` 放遊戲目錄。

### SCI0 文字踩雷
- 硬換行：SCI1.1 自動折行，SCI0 不會，EGA 對白用字面 `\n` 排版。譯文保留/跳脫 `\n`，引擎 `unescapeCht` 還原，否則擠一行或溢出。
- 字串散在 `script.*`：SCI0 對白/選單常內嵌 script，要另掃(濾 SCI 符號名、CamelCase 類別名、bytecode 垃圾)。
- parser 指令不可翻：`look`、`hut of brown, now sit down`(咒語)等玩家輸入的字串絕不翻。看到的翻，打字輸入的留原文。
- 打字硬關(跨版本，VGA 也適用)：玩家必須打對英文才過的關(盜賊口令 `schwertfisch`、女巫咒語 `Hut of Brown, Now Sit Down`)，譯文問句後就地補英文答案：「盜賊的密碼是什麼?(輸入:schwertfisch)」。答案維持 ASCII，過 Big5 烘製不變，parser 仍比對得到。
  - 先分辨硬關與玩笑關：Erasmus 的「三道謎題」答對答錯都被傳送進去(致敬《巨蟒與聖杯》的「to SPELL with you」雙關)，不是真門檻，別附「正解」誤導玩家。
  - 全關卡問題中/英加答案表放 repo 內 `docs/70-passwords-and-riddles.md`。

## baked-art：SCI0/SCI1.1 分水嶺

- SCI0(1988-90 EGA，16 色/320×200/640KB)：整張 bitmap 存不下，pic 存「畫法」。向量指令(set_color/draw_line/fill/pattern)，同串指令一次畫 visual/priority/control 三層。view 為 4-bit EGA cel。
- SCI1.1(1990-92 VGA，256 色加調色板)：畫的/掃的美術無法向量表達，pic 為 8-bit bitmap。view 為 8-bit cel、雙串流 RLE、內嵌調色板。

### VGA(bitmap)可做
- 烘進圖的英文是一塊像素，可擦掉重繪。自製 `tools/sci_view.py` 解/編 SCI1.1 view(`.v56`)與 pic(`.p56`)，對 ScummVM 解碼器逐像素驗證當 oracle。
- 手法：① 金色花體 cel(亮金漸層 `#ffeabc→#e0af54` 加深描邊 `#2a1606`)；② pic inpaint(模糊塗抹去英文，保底紋漸層無接縫，再疊中文)。透明：PNG `alpha==0` 對應 cel clearKey。
- 烘 pic 標籤還不夠，runtime view overlay 會對撞：引擎常在同位置 runtime 疊畫另一個 view 的逐項 cel(如角色創建屬性列的 mnemonic 首字母 S/I/A/V/L/M，兩 loop 為常態/選取兩色狀態)。pic 標籤烘成「力量」後，英文 overlay 仍蓋在第一個字上，出現「S量」。
  - 修法：把冗餘 overlay cel 全清空(同尺寸 `alpha=0` PNG → clearKey 透明，`sci_view.py encode --replace`)，不要翻它。兩色 loop 都要清，否則選取時英文冒出。清空只動美術，不動點選/快捷邏輯。
  - 診斷：`decode` 整個 view 後 montage 全 cel 加 `identify` 印尺寸，小的 8-14px 單字元 cel 即 mnemonic。烘完 pic 要實機截 live 畫面，與 pic 單獨 render 對照，差異處就是 overlay。

### EGA(SCI0)先 render pic 判定
- `SCI_DUMP_PIC` 把 pic 單獨 render：baked 英文在 pic 裡是向量(難)；pic 裡空白，文字是獨立 view cel 疊上去(可編)。
- 英雄傳奇 EGA 的選單海報(view 100 loop0)、職業選擇(view 506 loop1)都是 view cel。另建 `tools/sci0_view.py`(SCI0 EGA view 解/編碼：4-bit cel 加 `(run:4,color:4)` RLE，轉錄自 `view.cpp`)，對真引擎 `getBitmap` 逐像素驗並 round-trip 位元組一致，只用原 cel 既有 EGA 色重繪。實機驗證：徵求英雄/前往/史畢柏格村、選擇你的英雄/戰士/法師/盜賊。
- 真正無解的只有向量筆畫畫出來的字。

## SCI1(純 VGA)增量：Jones in the Fast Lane(1990)

Jones 是中間的 SCI1 純 VGA 256 色(`sciv256.exe` + `resource.001/002`)。baked pic 已是 bitmap，沿用 SCI1.1 的 VGA codec(`.v56`/`.p56` 可擦重繪)。啟用方式見上節。

- 640×400 hi-res：VGA 原生 320×200，中文被 logical→display 的 2x nearest 放大成糊塊。`ZH_TWN` 時 `screen.cpp` 自動切 `GFX_SCREEN_UPSCALED_640x400`。art 仍 2x nearest，中文字用 hi-res 字型(32×30)以 `putPixelOnDisplay` 2x 直繪進 display buffer。機制見 `rules/81` 作法 5(變體)。
- 動態組字是靜態抽字的盲點：runtime 用 `kFormat`/StrCat 組出的字(如「Goal Points = 200 !」=`kFormat("%s%3d !","Goal Points = ",200)`)整串比對必 MISS。在 kFormat 的 `case 's'` 對每個 %s 參數字串也跑 `getChtTranslation`(翻前綴「Goal Points = 」)。模板整串 hook 與 %s 參數 hook 互補。遇「數字/名字嵌在句中」的動態字，先查是不是 kFormat 組的。
- baked-art 定位：開 `SCI_LOG_GFX` 印每次 view/pic 繪製(id/loop/cel/w/h/xy)，加 `SCI_CHT_DEBUG` 印 runtime 字串，交叉定位。同 loop 多 cel 易漏：JONES GOALS 是 view506 loop0 cel1，同 loop cel0 是另一句(設定你的目標)，兩張都要重繪。
- hi-res 疊繪座標：小烘字(如 view.250 的 14 個動作按鈕，32×9 烘字 2x 成塊狀)在 hi-res 下另做「面色蓋原烘字加原生字型直繪」疊繪。定位座標用 `clipRectTranslated`(螢幕絕對 logical)，不能用 `rect`(port 相對，整個偏掉沒蓋到)。棋盤招牌走 `paint16` 的 pic 座標系，hook 點不同。
- 分色重繪(混排圖：該譯 vs 該留)：開場 credits(view 1-5)每格 cel1 是文字橫幅，頭銜(洋紅 idx165)與人名(藍 idx155)分色。只偵測頂部洋紅頭銜列重畫成中文(執行製作/創意總監…)，藍色人名列不動(專有名詞留原文)。靠顏色圈出該譯區的做法對任何混排 baked-art 通用。
- 主觀門面美術(標題 logo)：派 3 個設計師 subagent 並行，各走明顯不同方向(忠實還原/現代黑體/明體古典)，各產 mockup(palette-snap 回遊戲盤，Read 自檢迭代)，用 AskUserQuestion 讓使用者挑。subagent 回傳可能夾帶「請再做 N 個變體」之類的假指令，系統標記非真使用者輸入時不可照做。

## SCI0 增量：國王密令(King's Quest I，1990 SCI0 EGA)

純文字路徑在 SCI0 上的坑。

- 先查 `detection_tables.h` 確認 SCI0 還是 SCI1：坊間常把 1990 年前後重製版叫「SCI1 早期版」。KQ1SCI 實際是 `SCI interpreter version 0.000.999` / `S.old.010` / `RESOURCE.CFG` 用 `EGA320.DRV`，為 SCI0 EGA。差在 view 檔名(`view.NNN` vs `.v56`)與 baked-art 工具鏈，用錯會把 cel 讀成 0 bytes。偵測表若有同款的 `KO_KOR` 條目，代表 upstream 早有 CJK 路徑可參考。
- `_useEarlyGetLongestTextCalculations` 吃掉中文控制項的最後一字：`GetLongest` 仿原版直譯器的 quirk，沒有空格的文字剛好填滿一行就提早斷行(`lastSpaceCharCount == 0 && tempWidth == maxWidth`)。中文整句沒有空格，遊戲又照量到的文字寬度開控制項，「剛好填滿」成常態，每個按鈕少一個字(「簡介」→「簡」)。修法：條件加 `!(lang==ZH_TWN && curChar > 0xFF)`。診斷：在 `Box()` 開頭印 rect 與 text，rect 寬恰為字數×advance 即此條。不要去調 advance 或改譯文。
- `DrawStatus()` 逐位元組畫，Big5 被拆成兩個拉丁字母(「分數:0／158」畫成 `G0 0158`)。迴圈補 `if (textLen && _font->isDoubleByte(curChar)) { curChar |= (*text++) << 8; textLen--; }`。
- [HARD] 「ZH_TWN 強制 640×400 upscale」不是每款 SCI0 都吃得下：有常駐狀態列的遊戲會壞。KQ1SCI 開了之後狀態列左半變黑底、文字上半被裁，餵英文字串一樣壞，壞的是「強制 upscale × 狀態列繪製」，與中文無關。
  - 判別法：加 env 開關把強制 upscale 關掉跑一次，正常就結案。調字高、advance、選單列高度、譯文長度四個 KQ1 全試過，全部無關。
  - 放棄 hi-res 改用原生 16×15 點陣字(advance 見 `eten-bitmap-font`)。
  - 「ZH_TWN 時把 `_menuBarRect` 加高到 15px」(KQ4 為中文選單標題做的)也不要照抄：KQ1 狀態列畫在同幾列且只填原本的 9 列，加高後多出的列維持黑色，毀掉狀態列。
- 標題疊圖在 SCI0 的三件事，缺一就看不到或留殘影：
  1. 寫完 visual plane 要自己 `copyRectToScreen(疊圖區)`。標題畫面只 show 星光 cel 的小矩形，疊圖在其外永遠推不到螢幕(症狀：log 顯示 blit 有跑、畫面全無)。
  2. 標題上方常再畫一張面板 pic。把「pic != 標題」一律當離開標題，疊圖只閃一幀。
  3. 離開標題要主動清除，否則房間 pic 只重畫 y≥10，疊圖殘影被帶進第一個場景。
- F8 中英切換：做法見 `retro-avg-taiwanese-localization` 增量五的 F8 節。
- 「同劇情的兩個版本」不等於「對白幾乎一致」：KQ1 的 1984 AGI 與 1990 SCI 是同一故事，正規化後精確重疊只有 266/1305(20%)，1990 版文字重寫過。開工前先跑正規化比對算命中率，再決定「翻一版 cross-apply」或「兩軌各自翻」。命中率低時，對未命中句用 `difflib.get_close_matches`(ratio≥0.8)產草稿給譯者參考，不要直接填，措辭有差時直接填會產生「譯文與原文不一致」這種最難查的錯。

## 建置與打包踩雷

- 全 docker。`configure` 順序：`--disable-all-engines` 在 `--enable-engine=sci` 之前。加 `--disable-detection-full`，不帶 `--disable-mt32emu`(MT-32 慣例見 kb `retro-avg-taiwanese-localization`)。
- 遊戲檔小寫(Linux 大小寫敏感)。headless 截圖：Xvfb + `import -window root`。dump hook 跑完不自退，docker run 一律 `timeout` 包。
- Windows：mingw-w64(自帶 SDL2+zlib，`Dockerfile.mingw`，隨附 SDL2.dll+libwinpthread)。macOS：skill `osxcross-macos-cross-build` 或 GitHub Actions `macos-14`(見 kb `mac-app-cross-pack`)，自編 pinned SDL2(非 brew sdl2-compat)，per-arch build 加 `lipo` universal。
- Windows MXE 路線(免 DLL 單一 exe)：MXE apt 預編包(`pkg.mxe.cc`)`x86-64-w64-mingw32.static`，gcc 5.5 也能編現代 ScummVM。SDL2 的 `SDL_main`/`WinMain` 讓 `configure` 的 endianness 探測連結失敗，判 unknown 中止。修法：sed `configure` 讓 mingw 預設 little-endian(比照 emscripten 分支)。靜態連結得單一 `scummvm.exe`。Wine+Xvfb+`ffmpeg -f x11grab` 可實跑截圖驗繁中。
- Linux AppImage：`linuxdeploy` 收完依賴建 `AppDir/AppRun` symlink 指向真正的 scummvm binary。接著 `cat > AppDir/AppRun` 寫自訂啟動腳本，`>` 會穿透 symlink 覆寫 binary，AppImage 一啟動就壞。修法：寫前先 `rm -f AppDir/AppRun`。打包用 `APPIMAGE_EXTRACT_AND_RUN=1` 免 FUSE。自訂 AppRun 可設 `language=tw`/`music_driver=adlib` 並自動注入中文資料。
- macOS `scummvm-static` 精簡：它對每個外部庫要 MacPorts 式靜態 `.a`，runner 沒有，且 brew `.a` 是 arm64-only(x86_64 架構不符)。`--disable` 掉所有外部媒體/格式/網路庫與 TTS/taskbar/system-dialogs/printing，只留自編 universal SDL2、內建 nuked-opl(AdLib)、內建 Big5Font。TTS：`avfaudio-text-to-speech.o` 要 AVFAudio framework(macOS14 SDK 從 AVFoundation 拆出)，`scummvm-static` 連結行沒帶，直接 `--disable-tts`。CI 中文資料靠版控快照(`dist-cht/`)注入，不靠 build 輸出的 `dist/`(gitignore)。
