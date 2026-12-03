---
name: mac-app-cross-pack
description: >-
  在 Linux／Windows 開發環境為 SDL 舊遊戲建立 macOS universal `.app`、`.dmg` 與
  `.tar.gz`（GitHub Actions macos-14 runner 路線）。當任務涉及 macOS 跨架構封包、
  GitHub Actions runner、SDL 1.2／sdl12-compat、dylibbundler、Gatekeeper、HFS+ DMG
  或 dist-all 時使用。
---

# macOS universal `.app` + `.dmg`：CI runner 路線

SDL 1.2 / C++ 老遊戲（OpenXcom、ScummVM patch、1990s remake）補 macOS universal。Mac host 只在 GitHub Actions macos-14 runner 借用幾分鐘 build，其餘在 Windows / Linux dev box。

## 選路線

沒有 Mac 時優先用 skill `osxcross-macos-cross-build`（`skills/osxcross-macos-cross-build/SKILL.md`），在 Linux Docker 內出 universal binary 並做靜態驗收。每弧各編一次再 lipo 的環境變數與 `--host` 細節在該檔 §3。

本檔的 `macos-14` runner 是備援，也用於需要 `codesign`／`hdiutil`／`iconutil` 或原生執行驗證時。

流程三段：CI 出 `.dmg` + `.tar.gz`（段 1）、dev box 解 `.tar.gz` 注入 local 資料後重打包（段 2）、目標 Mac 解 quarantine（段 3）。等 CI 與搬 artifact 派便宜模型，見 `rules/45-model-cost-division-of-labor.md`、`rules/35-background-agent-container-liveness.md`。

## 段 1：CI universal build

### Runner

`runs-on: macos-14`（Apple Silicon，免費 6 小時/月）。trigger：`workflow_dispatch`、tag `v*-mac`。brew 只裝 `dylibbundler`，不 brew 任何 SDL（見「SDL2 不用 brew」）。

### SDL 1.2 source build

Homebrew 2023 砍掉 SDL 1.2 family，只剩 `sdl12-compat` shim。

- 路線 A：`sdl12-compat` shim（轉 SDL 2 API），較新但有相容性風險。
- 路線 B：source build `libSDL-1.2.0.dylib` + `libSDL_image-1.2` / `SDL_mixer` / `SDL_gfx`，與原版 100% 相容。OpenXcom 走 B。

版本：SDL 1.2.15、SDL_image 1.2.12、SDL_mixer 1.2.12、SDL_gfx 2.0.26。下載 `https://www.libsdl.org/release/<pkg>.tar.gz`，失敗改 `https://www.libsdl.org/projects/<不含版本的名稱>/release/<pkg>.tar.gz`。

```bash
./configure --prefix=/usr/local CFLAGS="-arch arm64 -arch x86_64" \
            CXXFLAGS="-arch arm64 -arch x86_64" LDFLAGS="-arch arm64 -arch x86_64"
make -j$(sysctl -n hw.ncpu) && sudo make install      # sudo 只作用在 runner
```

單次雙 `-arch` 只對 CMake 與直接吃 CFLAGS 的 build 有效。autoconf 專案（尤其 ScummVM）會讓 configure 版本解析炸（`-mmacosx-version-min` 餵進去 → `integer expression expected`），改每弧各編一次 + `lipo -create`（做法見 osxcross skill §3）。CI 上 x86_64 弧在 Apple Silicon runner 走 `arch -x86_64`（Rosetta），arch 值須與 runner 一致。patched-ScummVM 漢化三平台打包見 `skills/retro-game-cht-package`。

[HARD] ScummVM 的 `configure` 不是 autoconf，`CXXFLAGS` / `LDFLAGS` 只能走環境變數前綴，不能當 `KEY=VALUE` 引數。它是手寫 shell，開頭 `SAVED_CXXFLAGS=$CXXFLAGS` 從環境讀，當引數傳會 `error: unrecognized option: CXXFLAGS=-arch`。

- 正解：`CXXFLAGS="-arch $arch -mmacosx-version-min=$MIN" LDFLAGS="..." ./configure --enable-engine=... --with-sdl-prefix=...`。
- 同一腳本裡 SDL2 是 autoconf，`CFLAGS=... LDFLAGS=...` 當引數吃得下，容易誤以為 ScummVM 也吃。
- Linux 端先用 Linux-valid flag（如 `-O2` 代 `-arch`）驗 patch 套用與 configure，可提前抓到介面差異，省一輪 runner。

### SDL2 不用 brew（[HARD]）

[HARD] SDL2 程式的 macOS CI 不 `brew install sdl2`，改源碼編 pinned 真 SDL2。2026-06 起 Homebrew 的 `sdl2` 換成 sdl2-compat：約 0.5MB 的 SDL2-on-SDL3 shim，runtime 才 `dlopen` libSDL3。dylibbundler 只打包靜態連結相依，不會把 libSDL3 放進 `.app`，玩家端出現「Failed loading SDL3 library」或黑畫面。brew 換內容時 CI 突然壞，本機（有裝 SDL3）測不出來。

- 辨識：`.app/Contents/libs`（或 `Frameworks`）內 `libSDL2-2.0.0.dylib` 約 0.5MB 是 shim，約 2MB 是真 SDL2。`otool -L libSDL2 | grep -i SDL3` 有命中就是 shim。
- 版本：`SDL_VER=2.30.9; IMG_VER=2.8.2; MIX_VER=2.8.0; MIN=13.4`。從 release tarball 編到一個 prefix，`-DCMAKE_PREFIX_PATH` / `PATH` 指過去。`CFLAGS="-arch $ARCH -mmacosx-version-min=$MIN"`，CXXFLAGS、LDFLAGS 同。
- `-mmacosx-version-min=13.4` 讓 dylib 相容舊 Mac。brew bottle 為 runner 的新 macOS 編，deployment target 太高。
- 只連必要 codec：SDL2_image `./configure --with-sdl-prefix=$P --disable-png --disable-jpg ... --enable-stb-image`；SDL2_mixer `./configure --with-sdl-prefix=$P --disable-music-ogg --disable-music-midi ...`。引擎自帶合成器走 `Mix_HookMusic`、WAV 用內建 `Mix_LoadWAV` 時，mixer 可零外部 codec。
- x86_64 slice：Apple Silicon runner 上 `arch -x86_64 /bin/sh build.sh`（Rosetta，configure run-tests 能跑），比 autotools `--host=` cross 穩。
- 防呆：腳本結尾 `otool -L "$PREFIX/lib/libSDL2-2.0.0.dylib" | grep -qi SDL3 && exit 1`。
- 來源：`open-king-bounty-cht` issue #3、`freesynd-cht` `ci/build-sdl2-from-source.sh`（零 mixer codec，ADLMIDI + `Mix_HookMusic`）。

### per-arch build 三個雷（PQ1 VGA 2026-07 實證）

1. x86_64 弧編不過（沒走 Rosetta）
   - 症狀：`graphics/blit/blit-neon.cpp` 被排進 x86_64 build，clang 報 `#error "NEON intrinsics not available with the soft-float ABI"` 加一串 `unknown type name 'uint32x4_t'`。
   - 真因：ScummVM `configure` 用 uname 判 `_host_cpu`。只在 `CXXFLAGS` 給 `-arch x86_64` 它不知道，Apple Silicon runner 上仍判 aarch64 而開 ARM NEON。
   - 修法：整弧包進 `arch -x86_64`。log 可驗：arm64 弧 `Enabling ARM NEON... yes`，x86_64 弧 `... no`。configure 後斷言 x86_64 弧的 `config.mk` 不得出現 `ENABLE_EXT_NEON`。
2. x86_64 弧連結 codec 失敗
   - 症狀：`ld: warning: ignoring file /opt/homebrew/.../libjpeg.dylib: found architecture 'arm64', required architecture 'x86_64'`，接著 `Undefined symbols for architecture x86_64`（`_jpeg_*`、`_png_*` 一大串）。
   - 真因：Homebrew 在 Apple Silicon runner 只有 arm64 版 codec，Rosetta 下 configure 仍偵測到 `/opt/homebrew`。
   - 修法：關用不到的外部 codec（老引擎通常只需 SDL2，音樂走內建合成器）：`--disable-jpeg --disable-png --disable-gif --disable-flac --disable-mad --disable-vorbis --disable-tremor --disable-theoradec --disable-mpeg2 --disable-a52 --disable-faad --disable-fluidsynth --disable-freetype2 --disable-libcurl --disable-sdlnet`。
3. 打包腳本 `exit 127`
   - 症狀：`find … | xargs sha256sum > SHA256SUMS` 在 mac runner 失敗，而且是 build、lipo 全過之後的最後一步。
   - 真因：macOS 沒有 GNU `sha256sum`，只有 BSD `shasum`。
   - 修法：`command -v sha256sum >/dev/null && H="sha256sum" || H="shasum -a 256"`。`SHA256SUMS` 在包目錄內產生（`cd "$out" && find . …`），記成打包機絕對路徑會讓玩家 `sha256sum -c` 全部 not found。

### CMake 自編 SDL2（libsdl-org CMake + vendored 子模組）三個雷

這三點會讓 CI 從 1 分鐘變 30 分鐘起跳，或 config 失敗。

1. [HARD] 不 `--recurse-submodules` 全 clone。`SDL_image` vendored deps 含 dav1d（AVIF）、libjxl、libavif、libwebp，數百 MB、數十分鐘。remake 通常只用 PNG：
   ```bash
   git clone --depth 1 <主庫>
   git submodule update --init --depth 1 external/zlib external/libpng
   ```
   cmake 關其餘 codec：`-DSDL2IMAGE_AVIF=OFF -DSDL2IMAGE_JXL=OFF -DSDL2IMAGE_WEBP=OFF -DSDL2IMAGE_TIF=OFF -DSDL2IMAGE_JPG=OFF -DSDL2IMAGE_PNG=ON`。`SDL_ttf` 只 init `external/freetype` 加 `-DSDL2TTF_HARFBUZZ=OFF`。`SDL_mixer` 不需 codec 時 `-DSDL2MIXER_WAVPACK=OFF -DSDL2MIXER_GME=OFF`。實測選擇性 submodule 後，4 個 SDL 庫在 macOS runner 1 分鐘內編完。
2. `SDL2MIXER_VORBIS` 是 enum 不是 bool，填 `ON` 會 config error。要 OGG 用內建 `-DSDL2MIXER_VORBIS=STB`。
3. CMake 4.x 拒絕 vendored 老 `cmake_minimum_required`（freetype 等 `VERSION 3.0`）。全域加 `-DCMAKE_POLICY_VERSION_MINIMUM=3.5`。

### CI 長 hang 的定位

- 每個 build 階段印 `date +%H:%M:%S` 加階段名（`build_dep` 在 config / build / OK 各印一行），CI 結束後抓 job log 排時間軸，把快的步驟逐一劃掉，不憑印象換假設。
- 先看 log 最後停在哪一行，再分類，三者修法不同，別直接 `gh run cancel`：
  - build 慢：CPU 在跑、log 持續吐。
  - 互動 hang：log 卡在某行，在等 stdin（如 dylibbundler 的「Try again」）。
  - runner 永遠 queued：標籤死掉，見「常踩雷」第 3 條。

### C++14 與 CMake universal

Xcode 15.4 Clang 預設 C++20，`std::unary_function` / `std::binary_function` 在 C++17 後移除，1990s 程式碼直接 build 不過。

```bash
cmake -B build \
      -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64" \
      -DCMAKE_CXX_STANDARD=14 -DCMAKE_CXX_EXTENSIONS=OFF \
      -DCMAKE_CXX_FLAGS="-Wno-deprecated-declarations" \
      -DCMAKE_BUILD_TYPE=Release
cmake --build build -j$(sysctl -n hw.ncpu)
lipo -info build/<game>.app/Contents/MacOS/<binary>    # 預期含 arm64 x86_64
```

lipo 對 `.app/Contents/MacOS/<binary>`，不對 `bin/`（會 No such file）。很多 SDL 老遊戲 CMake 直接產 `.app` bundle，檢查 `set_target_properties(... MACOSX_BUNDLE TRUE)`。

### dylibbundler

`.app` 到別人 Mac 上，Homebrew 路徑（`/opt/homebrew/lib/`、`/usr/local/lib/`）的 dylib 不存在，用 dylibbundler 打包：

```bash
dylibbundler -od -b \
  -x build/<game>.app/Contents/MacOS/<binary> \
  -d build/<game>.app/Contents/Frameworks/ \
  -p @executable_path/../Frameworks/ \
  -s "$PREFIX/lib" </dev/null      # 自編 SDL 必加，見下
```

`-od` overwrite dir、`-b` copy binaries、`-x` 主 binary、`-d` 目標 Frameworks、`-p` rpath prefix、`-s` 額外搜尋路徑。

#### [HARD] 自編 SDL（非 brew）時 dylibbundler 互動式無限 hang

- 症狀（u1-cht 2026-06-28，卡 40 分鐘被 timeout 取消）：job log 無限重複 `/!\ WARNING : can't get path for '@rpath/libSDL2-2.0.0.dylib'` 與 `libSDL2-2.0.0.dylib does not exist. Try again`。
- 真因：自編 SDL dylib 的 install name 是相對的 `@rpath/libSDL2-2.0.0.dylib`，brew 版是絕對路徑所以不中招。dylibbundler 解不到實體就進互動模式問使用者，CI 沒 stdin 而永遠等。「只有 brew 能成功」是誤判，實際上是沒告知搜尋路徑。
- 修法（兩個都要）：
  - `-s "$PREFIX/lib"`，`$PREFIX` 是自編 SDL 的 `--prefix` / `CMAKE_INSTALL_PREFIX`。多個 prefix 就多給幾個 `-s`。
  - `</dev/null`：仍有 dylib 解不到時讀到 EOF 立刻報錯退出，不 hang。
- 驗證：拆 `.app/Contents/Frameworks/`，要有 `libSDL2-2.0.0.dylib` 等實體（約 2MB 才是真 SDL2）。`otool -L Contents/MacOS/<bin> | grep SDL` 應指向 `@executable_path/../Frameworks/`。Frameworks 是空的代表 dylibbundler 沒收到，別人機器上一定黑畫面或閃退。

#### [HARD] per-arch + lipo 路線：dylibbundler 把 universal 的 SDL2 退化成單弧

- 症狀：兩弧各自 `--with-sdl-prefix` 指向不同 prefix（`sdl-arm64` / `sdl-x86_64`），lipo 後 universal `scummvm` 的兩個 slice 參照不同 SDL2 載入路徑。dylibbundler 只解析並複製其中一弧的非-fat dylib，`Frameworks/libSDL2-2.0.0.dylib` 變單弧，另一半使用者一開就閃退。CI 只查「有沒有 dylib / 是不是 shim」會綠燈放行。
- 修法：這條路線不用 dylibbundler，改手動 bundle（SDL2 是唯一非系統 dylib，即 png/freetype/vorbis 全關時）：
  ```bash
  # 1) lipo 出 universal SDL2 放進 Frameworks
  lipo -create "$SDL_ARM/lib/libSDL2-2.0.0.dylib" "$SDL_X86/lib/libSDL2-2.0.0.dylib" -output "$FW"
  install_name_tool -id "@executable_path/../Frameworks/libSDL2-2.0.0.dylib" "$FW"
  # 2) 對主 binary 的兩個舊 prefix 路徑各 -change 一次（每次只改到對應 slice）
  install_name_tool -change "$SDL_ARM/lib/libSDL2-2.0.0.dylib" "@executable_path/../Frameworks/libSDL2-2.0.0.dylib" MacOS/scummvm
  install_name_tool -change "$SDL_X86/lib/libSDL2-2.0.0.dylib" "@executable_path/../Frameworks/libSDL2-2.0.0.dylib" MacOS/scummvm
  # 3) install_name_tool 改過必須 ad-hoc 重簽，否則載入 / Gatekeeper 失敗
  codesign --force --sign - "$FW"; codesign --force --sign - MacOS/scummvm
  ```
- 驗證要斷言雙弧：`lipo -info` 對主 binary 與 Frameworks 內 SDL2 都要有 `arm64` 與 `x86_64`，任一非雙弧就 `exit 1`。再 `otool -L MacOS/scummvm` 確認無殘留 build 期絕對路徑（`_macbuild`、`sdl-arm64` 之類）。

### .dmg 與 .tar.gz 同時 ship

只 ship `.dmg` 是錯。APFS DMG 在非 Mac 平台讀不到：7z 16.02 看得到 GPT partition 但解不開 APFS layer，7z 21+ 才行。

```bash
hdiutil create -volname "Game" -srcfolder build/<game>.app -ov -format UDZO Game.dmg   # Mac 用戶雙擊
tar czf Game-mac.tar.gz -C build <game>.app                                           # 開發者注入用，繞 APFS
```

`tar` 保留 Unix `+x` 與 symlink，比 zip 安全。

## 段 2：從 Windows / WSL 注入 local data

CI 的 `.app` 只含公開資料（OpenXcom 的 `common/` + `standard/`）。`data/UFO/`、`data/TFTD/` 是 1994 X-COM 版權檔，CI 不能附帶，也不能 push 到 GitHub（private repo 也避免）。私用版在 dev box 注入，用 `.tar.gz` 路線：

1. `tar xzf` CI 的 `Game-<variant>-mac.tar.gz`。
2. 複製 `$BIN/<UFO|TFTD>` 進 `<app>/Contents/Resources/data/`。目標缺 `common`、`standard` 時一併從 `$BIN` 複製。
3. `tar czf Game-<variant>-mac-with-data.tar.gz <app>`。

### .dmg 私用版（`mkisofs -hfs` hybrid）

WSL2 kernel 沒有 hfsplus module（`mount -t hfsplus` → unknown filesystem），改用 userland mkisofs。在容器內執行，image 為 `FROM debian:bookworm-slim` 加 `apt-get install -y --no-install-recommends genisoimage`，不需 hfsprogs。

```bash
mkisofs -V "Game-Volume" -hfs -part -no-desktop -hide-hfs "*.DS_Store" -o output.img "$APP"
mv output.img Game-with-data.dmg
```

- `-hfs` 與 `-apple` 不能同時用（`Can't have both -apple and -hfs options`）。
- 產出是 raw HFS+ image（無 UDIF/UDZO 壓縮），約 `.tar.gz` 的 3 倍大。hdiutil 認得，雙擊可掛。
- 不保證保留所有 Unix permission，所以 `.tar.gz` 必須同時 ship 作 fallback。
- 真壓縮的 UDZO `.dmg` 必須在 Mac host 跑 `hdiutil`，Windows / WSL 拿不到。只能接受 mkisofs raw image，或 libdmg-hfsplus（要 source build，工程量大）。

## 段 3：目標 Mac 安裝

未簽署 app 第一次跑會被 Gatekeeper 擋（「未驗證開發者」）。

```bash
tar xzf Game-with-data.tar.gz && mv Game.app /Applications/       # .dmg 路線：雙擊，拖進 Applications
xattr -dr com.apple.quarantine /Applications/Game.app
open /Applications/Game.app
chmod +x /Applications/Game.app/Contents/MacOS/Game               # 僅當 +x 沒繼承（mkisofs -hfs 邊界情況）
```

## artifact 矩陣

| Platform | 公版（無版權檔，可 ship Releases） | 私用版（含版權遊戲檔） |
|---|---|---|
| Windows | `*-portable.zip` | 同 + bin/ data |
| Linux | `*.AppImage` | 同 + AppDir/usr/share/data |
| Mac | `*-mac.dmg`（APFS，CI 產） | `*-mac-with-data.tar.gz` + `*-mac-with-data.dmg`（hybrid HFS，mkisofs 產） |

`.dmg` 公版可推 GitHub Releases。`*-with-data.*` 純本機，絕不推 git（版權）。

### 產物統一放 `dist-all/`

- 所有可交付、可散布的打包輸出到單一 `dist-all/`（gitignore，含版權資料不入庫）。每個完整版 100–160MB，散在 `dist/`、`dist-mac/`、`dist-mac-dl/`、專案根目錄會很快吃光磁碟，也分不清哪個最新。
- 每平台只留最新一份，清舊版就是刪 `dist-all/` 內舊檔。範圍只限本專案 `dist-all/` 底下自己產的打包檔，不含 docker image / volume / build cache。docker 的 `prune`、`rmi` 一律禁止。
- build 腳本直接把最終產物寫進 `dist-all/`，中間 staging 自清（mingw portable 目錄壓 zip 後 `rm -rf`，mac `.app` 解壓、注入、tar 完後刪）。腳本自足：Windows 打包腳本自己 `cp -rL run_floppy/* → game/` 再壓 zip，不靠手動先鋪 `game/`，否則刪 staging 後不可重現。
- dev-setup 跨機接續包（skill `dev-setup-bundle`）也放這裡：`*-dev-setup-YYYYMMDD.tar.zst`，與 `*-x86_64.AppImage`、`*-win64.zip`、`*-mac.tar.gz`、`*-promo.mp4` 並列。
- 把慣例寫進專案 `docs/DEV-SETUP.md`，build 腳本標頭註明「產出：dist-all/…」。
- 打包派便宜 subagent 與 model（build、注入、壓縮、清舊版、解開產物驗證都是機械可驗證工作），旗艦只看最終「進遊戲」畫面與 leak-scan 定案。見 `rules/45-model-cost-division-of-labor.md`。

## 常踩雷

1. PowerShell 5.1 下含中文的 `git commit -m "..."` 被 cp950 弄爛，改用 `git commit -F commit_msg.txt`（檔案 UTF-8 BOM）。
2. WSL `/tmp` 跨 session 蒸發：build 中途 WSL session 重啟，`/tmp/mac_inject_*` 全沒。把 build 與 package 用 `&&` 串成一個 bash 指令，不分段跑。
3. runner 標籤退役，job 永遠 queued（不是失敗，也不報錯）。
   - 症狀：某 matrix job 停在 `queued` 從不轉 `in_progress`，同一 run 的其他 job 正常跑完。塞車最終會跑，標籤無效則永遠排不到。先查標籤是否還存在，別只 `gh run cancel`。
   - 真因：GitHub 退役了該 runner image。`macos-13`（Intel）已於 2025-12-04 退役。
   - 修法：改 `macos-15-intel`（撐到約 2027 秋）。`macos-14`+ 一律是 Apple Silicon（arm64）。
   - CMake 專案用單一 `macos-14` + universal binary（`-arch arm64 -arch x86_64`）一次出雙架構，不碰 Intel runner。會踩這條的多半是改用了 per-arch matrix。

## 案例（已驗證）

[openxcom-cht](https://github.com/wicanr2/openxcom-cht) v2.29：

- workflow：`.github/workflows/build-mac-universal.yml`（v7 起輸出 tar.gz）
- 注入工具：`tools/inject_mac_data_v2.sh`（tar.gz 路線）、`tools/inject_mac_data_dmg.sh`（mkisofs -hfs 路線）
- 矩陣：UFO + TFTD 各出 portable.zip、AppImage、mac.dmg（公版）、mac-with-data.tar.gz、mac-with-data.dmg（私用版）
