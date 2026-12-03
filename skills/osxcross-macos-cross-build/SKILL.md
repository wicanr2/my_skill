---
name: osxcross-macos-cross-build
description: >-
  在 Linux Docker 以 osxcross 建立 macOS x86_64／arm64 universal binary 並做靜態驗收。
  當任務涉及無 Mac 建置、osxcross、lipo、Apple Silicon 簽章、Mach-O、libxar、dyld、
  `.app` 封包或 macOS CI 額度不足時使用。
---

# 沒有 Mac，在 Linux 上編 macOS 版

clang 可為任何目標產生機器碼。缺的是 SDK、Mach-O 連結器與工具（cctools-port）、包好旗標的 wrapper，所以出事的幾乎都在連結與工具鏈，不在編譯。

## 0. 界線

- 要 notarization（對外散布過 Gatekeeper）一定要 Mac，不走這條。
- SDK 授權只允許在 Apple 硬體上使用。自用交叉編可以，散布 SDK 或含 SDK 的 image 不行。
- 沒有 Mac 時本路線為主。要 `codesign`／`hdiutil`／`iconutil` 或在 macOS 上實跑驗證才用 CI（macos-14 runner、SDL 源碼編、dylibbundler、dmg），見 `knowledge-base/retro-cht/mac-app-cross-pack/SKILL.md`。
- Linux 上執行不了 macOS binary。交付時註明：靜態檢查全過只代表結構沒問題，不代表功能正常。

## 1. 工具鏈 image（先試預編的）

```dockerfile
FROM crazymax/osxcross:15.5-debian AS osxcross      # tag 就是 SDK 版本
FROM ubuntu:24.04
RUN apt-get update && apt-get install -y --no-install-recommends \
      clang lld llvm cmake make patch git curl ca-certificates xz-utils \
      libssl-dev liblzma-dev libxml2-dev zlib1g-dev python3 pkg-config file \
    && rm -rf /var/lib/apt/lists/*
COPY --from=osxcross /osxcross /osxcross
RUN echo /osxcross/lib > /etc/ld.so.conf.d/osxcross.conf && ldconfig   # 少這行 ld64 起不來
ENV PATH="/osxcross/bin:${PATH}"
```

- `crazymax/osxcross` 是 scratch image，沒有 shell，直接 `docker run` 報 `exec: "sh": not found`，只供 `COPY --from`。
- SDK tag：`11.3` / `12.3` / `13.1` / `14.5` / `15.5` / `26.1`。
- 從源碼編（`tpoechtrager/osxcross` + `joseluisq/macosx-sdks` 的 SDK tarball）要先編一份 LLVM（libtapi 需要）。共用機器上很慢，`JOBS` 一定要設，`build.sh` 預設吃滿所有核心。

## 2. 先問工具鏈

`osxcross-conf` 印出 `OSXCROSS_TARGET`、SDK 路徑、linker 版本。前綴帶 SDK 次版號（SDK 15.5 是 `darwin24.5`）。腳本讀 `OSXCROSS_TARGET`，不寫死。

## 3. 每弧各編一次，最後 lipo

不用單次雙 `-arch`，很多 `configure` 的版本偵測會爆。

```sh
t_of() { [ "$1" = arm64 ] && echo "arm64-apple-$OSXCROSS_TARGET" || echo "x86_64-apple-$OSXCROSS_TARGET"; }
h_of() { [ "$1" = arm64 ] && echo "aarch64-apple-$OSXCROSS_TARGET" || echo "x86_64-apple-$OSXCROSS_TARGET"; }

for arch in arm64 x86_64; do
  t=$(t_of $arch)
  env CC=$t-clang CXX=$t-clang++ AR=$t-ar RANLIB=$t-ranlib \
      STRIP=$t-strip NM=$t-nm AS=$t-as LD=$t-ld \
      MACOSX_DEPLOYMENT_TARGET=$MIN \
      CFLAGS="-arch $arch -mmacosx-version-min=$MIN" \
      LDFLAGS="-arch $arch -mmacosx-version-min=$MIN" \
    ./configure --host=$(h_of $arch) --enable-static --disable-shared --prefix=$P-$arch
  make -j"$JOBS" && make install
done
lipo -create out-arm64 out-x86_64 -output out-universal
```

- `--host` 用 `aarch64-`，工具前綴用 `arm64-`（`config.sub` 會正規化前者）。兩個名字都要留。
- 相依庫全部靜態編，每弧各一份 prefix。動態庫在交叉編下幾乎必踩「連到編譯機才有的路徑」。
- 環境變數每個套件都要套。少一個，就有一步悄悄用 host 工具產出 ELF，常到連結才爆。
- 自寫的非 autoconf `configure` 多半也接這組變數。先 `grep SAVED_AR configure`，有就不必改建置系統。

## 4. 會咬人的地方

| 症狀 | 真因 |
|---|---|
| `unable to execute command: No such file or directory` | 前綴寫成 `darwin24`（少次版號），或 `/osxcross/lib` 沒進 `ldconfig`，`ld64` 起不來報 `libxar.so.1`。clang 把兩者轉述成同一句 |
| `ar: <某某>.a: No such file or directory` | 替建置系統補了它自己會補的旗標。例：ScummVM 的 `_ar="$AR cr"` 加上你傳的 `AR="…-ar cr"` 變成 `ar cr cr -S`，第二個 `cr` 被當檔名。動手前先看專案怎麼用 `AR` |
| 相依檢查永遠失敗，指著執行檔自己 | `otool -L` 對 fat binary 每個架構印一行檔名標頭。先 `lipo -thin` 再查 |
| `can't figure out the architecture type` | 對 shell 包裝腳本問架構。打包流程常把 `.app/Contents/MacOS/<name>` 換成腳本，真執行檔改名 `<name>.bin` |
| 使用者回報 `Killed: 9`（Apple Silicon） | arm64 沒有 `LC_CODE_SIGNATURE`。ld64 連結 arm64 會自己加 ad-hoc 簽章，但要驗。x86_64 沒這限制 |

`c++filt`、`objcopy` 不在 cctools 裡，別把 `CXXFILT` / `OBJCOPY` 指過去。`c++filt` 用 host 的即可（同為 Itanium ABI）。

## 5. 靜態驗收（收工前必跑）

```sh
T=x86_64-apple-$OSXCROSS_TARGET
$T-lipo -info  BIN                                   # 雙弧
for a in arm64 x86_64; do
  $T-lipo -thin $a BIN -output /tmp/$a
  $T-otool -l /tmp/$a | grep -q LC_CODE_SIGNATURE    # arm64 必須有
  $T-otool -l /tmp/$a | grep minos                   # 最低系統版本
  $T-otool -L /tmp/$a | tail -n +2 | awk '{print $1}' \
    | grep -vE '^(/usr/lib/|/System/Library/)'       # 空的才對
done
strings BIN | grep -x '<這次要補的功能一定會出現的字串>'
```

最後一行：重編是為了補某功能時，在 binary 找該功能必出現的字串（檔名、資源名、旗標名），新舊兩份比對。它證明 binary 含有那段程式碼，不需要 Mac。

## 6. `.app` 與簽章

bundle 層的 `_CodeSignature` 在 Linux 做不出來。不簽 bundle，說明文件寫「首次開啟要右鍵 → 打開」並附重簽指令。未簽只是多按一次，壞簽是直接被拒。能不能跑取決於執行檔自己的 ad-hoc 簽章（§4）。

## 7. 與 CI 版並存

CI 原生版與交叉編版兩份腳本逐項對齊 configure 開關，改一邊就改另一邊，否則兩平台產物悄悄不同。兩支腳本檔頭互相指名對方。

## worked example

`~/scummvm/maniac_mansion_2/workplace/`：`docker/Dockerfile.osxcross`、`day_of_the_tentacle_cht/tools/build-mac-osxcross.sh`（SDL2 / libogg / FLAC / ScummVM / ScummTR 各兩弧 + lipo + 組 `.app`，四道守門）、`tools/verify-mac-binary.sh`（§5）、`tools/build-mac.sh`（CI 原生版對照組）。

實測（14 核機器，另有其他工作佔約一半，`JOBS=6`）：預編工具鏈 image 2 分鐘；相依庫六份 6.5 分鐘；ScummVM 兩弧 10 分鐘；ScummTR 兩弧加打包 1 分鐘。
