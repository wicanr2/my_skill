---
name: classic-mac-c-game-sdl-port
description: 把 Classic Mac（Carbon/QuickDraw/CoreFoundation）C 遊戲移植成 SDL2 Linux/Windows/macOS 加繁中化，保留上游邏輯，shim 取代 Mac API。六大必踩雷（最關鍵：shim 缺 prototype 導致 64-bit 指標截斷）加 macOS 打包三雷（無 objcopy 改編譯期 weak 宣告、BSD `cp -n` 撞 `set -e`、GITHUB_TOKEN 缺 contents:write）。觸發：`CGrafPtr`／`CopyBits`／`NewGWorld`／`CFStringRef`／Pascal string `\p..`／`GetResource`／`FSSpec`、LairWare／Mac remake 中文化、SDL2 取代 QuickDraw、打包 AppImage／Windows／macOS Universal `.app`+`.dmg`（GitHub Actions macos runner、源碼編真 SDL2、dylibbundler、lipo 雙弧）。
---

# Classic Mac C 遊戲 → SDL2 跨平台移植 + 中文化

不適用：純 QuickBasic／.bas；DOS 16-bit binary（用 DOSBox）；ScummVM 已支援的遊戲（直接用 ScummVM）。

## 移植策略

- 純邏輯檔 0 改動，平台檔逐段移植。強制 `-include mac_shim.h` 到所有上游 `.c`，集中 Mac 型別 typedef 與所有 shim 函式 prototype。
- QuickDraw shim（`src/compat/qd_*.c`）：`CGrafPtr`→`SDL_Surface`；`NewGWorld`→`SDL_CreateRGBSurfaceWithFormat(ARGB8888)`；`CopyBits`→等尺寸 `SDL_BlitSurface`、不等尺寸 `SDL_BlitScaled`；`RectCopy`→`SDL_RenderCopy`。
- 平台層（`src/platform_sdl/`）：`main.c`（present 迴圈加影格節流）、`plat_event.c`（SDL 轉 Mac event）、`plat_cf.c`（CoreFoundation shim）、`plat_image/sound/resource.c`。

## 六大必踩雷

### 1. shim 函式缺 prototype，64-bit 指標截斷（最隱蔽、最致命）

- 症狀：掃描錯亂、隨機崩潰、資料錯位。
- 真因：上游檔看不到 shim 函式宣告（prototype 只在平台層 header），C 隱式宣告回 `int`。x86-64 下回 64-bit 指標的函式（`CFArrayGetValueAtIndex`、`CFPreferencesCopyAppValue`、`Copy*`）回傳值被截成 32 位。
- 隱蔽：clang `-Wno-implicit-function-declaration`（為壓上游雜訊常設）把警告壓掉，編得過、跑起來壞。u3-cht 的 `GetGraphics()` 因此把 tileset 渲染成青條紋。
- 鐵律：所有 shim 函式（尤其回指標、`CFIndex`、handle 者）的 prototype 集中在被 `-include` 到所有上游檔的 header（mac_shim.h），移植初期補齊。
- 診斷：暫時拿掉 `-Wno-implicit-function-declaration` 編譯，看哪些函式報 implicit declaration。

### 2. `-fpascal-strings`（clang 必須，GCC 不支援）

上游大量 `"\p..."` 長度前綴字面值。GCC 把 `\p` 當普通字元 `'p'`，首位元組 `0x70`=112 被當 Str255 長度，讀 112 byte 亂碼。上游檔用 clang 編，compat／平台層可 gcc，混合連結。clang 需 `-Wno-implicit-function-declaration -Wno-int-conversion -Wno-incompatible-pointer-types*`。

### 3. UTF-8 高位元被 `& 0x7F` 砍掉

文字路徑上的 `char & 0x7F`（假設單位元組 ASCII／MacRoman）會砍掉中文 UTF-8 多位元組的高位元。UTF-8 化後逐一移除。talk／resource 解碼端的 `& 0x7F` 可能是必要的還原，要分辨。

### 4. 上游檔是 ISO-8859／MacRoman 編碼

- GNU grep 預設把含高位元組的檔當 binary 靜默跳過，一律 `grep -a`。
- Edit 工具寫回會 transcode 遠處註解的高位元組。產 patch 要手動只留目標 hunk。

### 5. intra-TU 呼叫無法 objcopy weaken，macOS 無 objcopy

- `objcopy --weaken-symbol` 對同一 translation unit 內的呼叫無效（編譯期已綁定），必須直接實作該函式或改用 `-include` 注入。
- 用途：上游 `UltimaText.c` 自帶 `UDrawThemePascalString`／`UThemePascalStringWidth` 的 Mac 實作，compat/`qd_text.c` 又以 SDL_ttf CJK 版定義同名強符號，連結期重複。Linux／Windows 用 `objcopy --weaken-symbol` 弱化上游那份。
- 複合雷：上游檔常是 NEL（0x85）換行的 Classic Mac 編碼，普通 `grep` 當 binary 略過（雷 4），誤判「上游沒定義該符號」而在 macOS 省掉 weaken，連結才炸。判斷符號在不在某上游檔，一律 `grep -a`。
- macOS 無 `objcopy`，不要為此裝 `brew llvm`。改編譯期 weak 宣告：只在編譯該上游檔時 `-include` 一個小 header，把函式在定義前先宣告成 `__attribute__((weak))`，clang 便把後續定義發成 weak 符號，由 compat 強符號覆蓋。對 fat（universal）物件原生生效。範例 `src/compat/weaken_upstream_text.h`（型別靠先 `-include mac_shim.h` 提供）。

### 6. Pascal string 到 UTF-8 邊界

`Str255` 有 255 byte 上限與單位元組寬度假設。Pascal 與 UTF-8 轉換加長度安全截斷。換行與寬度 CJK-aware：`RewrapString`／`PixelsWideString` 餵全形 2 倍寬。

## 文字中文化

- 字串外部化：上游 `STR#`／plist／`GetIndString` 抽成自家格式（每行一字串加 lang 目錄），只重寫載入器 `GetPascalStringFromArrayByIndex`。
- 單一繪字漏斗：`UDrawThemePascalString`／`UPrintChar`／`DrawThemeTextBox` 全導向 `SDL_ttf`（`TTF_RenderUTF8_Blended`）。
- 「名稱首字 = 代碼」陷阱：種族／職業表常以名稱首字母當比對代碼，中文化名稱會破壞比對。表改中文，另立 `char codes[]` 供比對。

## 資產

- tileset／美術多半是 PNG／GIF，`SDL_image` 直載。多平台 tileset 切換機制（`<name>-Tiles/-Mini/-Mask/-Font/-UI` 前綴）修好雷 1 就能用。
- 音樂：QuickTime Music（`.mov`，QTMA 'musi' 音符序列，非取樣）。解析 mdat 事件轉 MIDI，fluidsynth（GM soundfont）轉 ogg。樂器在 stsd tune header 的 ToneDescription（gmNum）。
- 音效：wav／mp3 用 `Mix_LoadWAV` 直用。
- resource fork（`.rsrc`）：`GetResource('CONS'/'snd '/…)` 抽出轉一般檔。程式的 BASERES 與資源編號可能差 ±100。

## 功能增強（present 迴圈是注入點）

- 影格節流：上游每輪詢都 present，快 GPU 達上千 fps。`U3_PlatPresent` 加 `SDL_Delay` 補足固定 fps。
- F1 指令表 overlay（`RenderCopy(gameTex)` 後、`RenderPresent` 前疊面板）、F2 單色／CRT 濾鏡（texture 上傳前逐像素）、F3 tileset 切換（改偏好後重呼叫上游 `GetGraphics()`）都做在 present 迴圈。含 overlay 的截圖要從 `SDL_RenderReadPixels` 讀。
- 放大視窗：`RenderCopy(NULL,NULL)` 等比填滿後，滑鼠座標依「畫布／視窗」比例換算。

## 偏好持久化（CFPreferences shim）

- `CFPreferences*` 寫文字檔（`key value` 每行，鍵到 long）。白名單只存遊戲選項（音效／音樂／速度／顏色）。FullScreen／座標／DisplayMode 維持 no-op。
- 字串型偏好存索引：tileset 名含空格，存 int 索引（`TileSetIdx`）避開 `fscanf` 空格解析。

## 測試與驗證

- game-tester 腳本：env 指定腳本檔，逐 byte 當鍵盤注入加控制指令（等待 gUpdateWhere、合成點擊、切換熱鍵），截圖比對當決定性 pass/fail loop。
- env 測試鉤子（env-gated）：teleport 座標、強制 tileset／顏色、dump 狀態、`*_DBG_*`。printf 需程式乾淨退出（MAX_FRAMES）才 flush。
- 在 `IMG_Load` 包裝印 `[IMG] path -> WxH pitch`，看實際載入了什麼。
- `cp 原生資產 改名` 排除「檔名／編碼」假設。
- ASan 會誤報上游良性溢位，真崩潰看 NULL deref。
- 截圖：`U3_SHOT_DIR` 須先 `mkdir`，否則 `IMG_SavePNG` 靜默失敗，0 截圖易誤判凍結。timeout 殺進程時最後一張 PNG 可能半毀，取倒數第二張。
- wine smoke：`xvfb-run wine`。腳本時序可能與真機不同，驗渲染用 env 直接設狀態。
- AppImage／Windows zip 驗證：無 FUSE 時 `--appimage-extract-and-run`。從非所在目錄啟動（`cd /tmp` 再跑絕對路徑），不設字型 env（AppImage 不設字型、Windows 不設 `U3_FONT`），最接近真機雙擊，並驗中文 font fallback。交付物 `*.AppImage`／`*-windows-x64.zip` 在 `dist/`（gitignore，靠重新打包產生）。

## 打包

- **AppImage**：Ubuntu 22.04 容器建置（glibc 相容），含資料與 Noto CJK 字型，AppRun 設字型與語言。排除 libc／GPU 驅動，其餘 `.so` 自含。
- **Windows**：`clang --target=x86_64-w64-mingw32 -fuse-ld=lld -fpascal-strings`，加 binutils-mingw、gcc-mingw CRT、libsdl.org SDL2／image／ttf／mixer mingw devel。`cp -r assets` 加 `.bat` 啟動腳本。檔名含空格或 `&` 的資產走目錄列舉不經 shell。
- **雙擊 exe 閃退（必修）**：exe 用相對路徑讀 `assets/`，依賴啟動 cwd。雙擊 exe、`.bat` 的 `start`、從別處啟動時 cwd 不是解壓目錄，找不到 `assets/`，載入後 NULL deref 閃退（signal 11）。wine 從解壓目錄 `cd` 進去再跑不重現，要 `cd /tmp` 再用絕對路徑。修：`main()` 啟動時若 exe 旁有 `assets/`（`SDL_GetBasePath` + `stat`）就 `chdir` 過去。條件式，不破壞 exe 在 build/、assets 在 repo 根的開發與測試。AppImage 任意路徑啟動同樣受惠。
- **字型 fallback**：未設字型環境變數時，不只落到 Linux 系統字型路徑（Windows 不存在，中文變方塊），要 fallback 到 exe 旁打包的字型。`.bat` 設了字型 env，但使用者常直接雙擊 exe 繞過。

### macOS Universal `.app` + `.dmg`（GitHub Actions，非 Docker）

走 `macos-14`（Apple Silicon）runner 原生 build。無 CI 額度時用 skill `osxcross-macos-cross-build`。這個 port 把 macOS 當純 POSIX + SDL 目標（`-include mac_shim.h` 加 `-I fakeinc` 攔截真實 Carbon SDK，不連 Apple 框架），build 約等於 Linux 的 clang 命令加 `-arch`。範例：`u3-cht` 的 `tools/package_macos.sh` 與 `.github/workflows/build-mac.yml`。

- **Universal**：手寫 clang 一趟 `-arch arm64 -arch x86_64` 出 fat binary。SDL 系列用 CMake `-DCMAKE_OSX_ARCHITECTURES="arm64;x86_64"` 編 fat dylib。單一 SDL prefix，避開「per-arch 各自 prefix 加 lipo 讓 dylibbundler 退化成單弧」（見 `knowledge-base/retro-cht/mac-app-cross-pack/`）。
- **[HARD] 別 `brew install sdl2`**：2026 起 brew 的 sdl2 是架在 SDL3 上的 shim，runtime 才 `dlopen` libSDL3。dylibbundler 只打包靜態相依，玩家端 "Failed loading SDL3 library" 黑畫面，本機（有裝 SDL3）測不出來。
  - 改從 release 源碼 tarball 編真 SDL2（自帶 vendored 相依）：image 用 `-DSDL2IMAGE_BACKEND_STB=ON`；ttf 用 vendored freetype 與 `-DSDL2TTF_HARFBUZZ=OFF`；mixer OGG 用 `-DSDL2MIXER_VORBIS=STB`，其餘 codec 全關；`-DCMAKE_POLICY_VERSION_MINIMUM=3.5` 相容 CMake4。
  - 辨識：`.app/Contents/Frameworks/libSDL2-2.0.0.dylib` 約 2–3.5MB 是真，約 0.5MB 是 shim。`otool -L … | grep SDL3` 有命中就是 shim。
- **dylibbundler 對自編 SDL 互動式無限 hang**：自編 dylib install name 是 `@rpath/…`，dylibbundler 解不到就問路徑，CI 無 stdin 而無限「Try again」。修：`-s "$PREFIX/lib"` 加 `</dev/null`（解不到就 fail-fast）。
- **[HARD] macOS（BSD）`cp -n` 跳過已存在檔案時回非 0**（GNU cp 回 0）。在 `bash -e`（GitHub Actions run 預設 `-eo pipefail`）下整步零輸出中止。「只補不覆蓋」改 `rsync -a --ignore-existing`。診斷 CI 零輸出 exit 1：該 step 加 `set -x`。
- **.app 佈局**：binary 與 `launch` wrapper 在 `Contents/MacOS/`，assets 在 `Contents/Resources/`，SDL dylib 由 dylibbundler 收進 `Contents/Frameworks/`。`main()` 已有「exe 旁有 assets 就 chdir、未設字型 env 就 fallback 相對路徑字型」時，wrapper 只需 `cd ../Resources` 後 exec。字型：mac 無 fonts-noto-cjk，`curl` 取 Noto Sans CJK TC OTF，命名 `U3Font.ttc`（`TTF_OpenFont` 開 face 0）。
- **防呆斷言（擋「CI 綠但玩家壞」）**：主 binary 與 `Frameworks/libSDL2` 都 `lipo -info`，須同時見 `arm64` 與 `x86_64`，否則 `exit 1`。`otool -L` 不得命中 SDL3。ad-hoc `codesign --force --deep --sign -`；`ditto` 出 zip，`hdiutil create -format UDZO` 出 dmg。附 Gatekeeper 說明：「右鍵打開」或 `xattr -dr com.apple.quarantine`。
- **附產物到 Release 需 `permissions: contents: write`**：沒宣告時 GITHUB_TOKEN 預設唯讀，`softprops/action-gh-release` 更新既有 release 被擋「Resource not accessible by integration」。tag 觸發即自動附。手動觸發驗證時可本機 `gh release upload --clobber` 補上綠燈產物。
- **資產回填**：LairWare 美術不進 git tree，CI checkout 缺料。build 前從既有 Release 的 Windows zip 抓完整 `assets/`，以 `rsync --ignore-existing` 補齊。
- **[HARD] 成本**：等 CI 與搬 artifact 派便宜 agent（haiku／sonnet）盯，旗艦不背景 poll（見 `rules/35`、`45`）。

## 上游修改納管（patch 流）

- 上游目錄唯讀。中文化與修正放 `patches/*.patch`，build 腳本開頭 idempotent 套用（`git apply --reverse --check` 偵測已套用則略過）。
- 手寫 patch hunk 起始 context 易被 GNU patch 拒。用 `git apply` 套用後 `git diff` 重生標準格式，ISO-8859 檔的 transcode 雜訊 hunk 手動剔除。

## Reference

- 完整範例：`u3-cht`（github.com/wicanr2/u3-cht），Ultima III: Exodus LairWare Mac 版轉 SDL2 中文化，三平台交付。
- 關鍵檔：`src/compat/mac_shim.h`、`src/compat/qd_*.c`、`src/compat/weaken_upstream_text.h`、`src/platform_sdl/plat_cf.c`、`tools/package_macos.sh`、`.github/workflows/build-mac.yml`、`docs/單色模式評估.md`（CF prototype 截斷根因）。
- 互補 skill：`mac-app-cross-pack`（SDL 1.2、更廣的 macOS Universal + dmg + Gatekeeper SOP）。
