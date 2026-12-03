# 跨平台移植驗證

把原生程式打包成 Linux AppImage、Windows、macOS、Android，或收到「某平台開不起來」回報時用。可玩性驗證見 kb `retro-cht/retro-game-playtest`。

> 出處：御封戰將（openkb）繁中，2026-06。Windows／macOS 開不起來加選角閃退，Linux 完全正常；三層根因靠 Wine、verbose log、addr2line 才挖到。

## 硬規則

- [HARD] 先在目標平台自己重現，不先向使用者要 backtrace。Windows 用容器內 Wine；沒有 Mac 用 CI macos runner，或推理加 Wine 旁證加 addr2line。建不出 loop 才請使用者提供 crash report（`40`）。
- [HARD] 驗實際打包產物在它自己的執行環境：解開 AppImage／zip／.app，在其 cwd（可能唯讀、相對路徑、bundled dll）跑。
- [HARD] 缺資料一路 NULL-safe 回退。NULL-check 打在最底層共用函式。

## 常見分歧

1. 同段 log 在不同 OS 嚴重度不同。`KB_errlog` 在 Linux 印 stderr，在 Windows 彈 `MessageBox`。
2. 相對路徑加框架自動前綴會雙重前綴：`datadir=data` 加 `path=data/free/` → `data/data/free/`。
3. 一個變體正常、其他不正常時，先比對它們的路徑與設定構造。
4. AppImage、`.app`、Android assets 的 cwd 唯讀。存檔寫 XDG／`%APPDATA%`／App Support／`getFilesDir`，目錄用 `mkdir -p`。
5. clang、mingw 把 implicit-declaration、incompatible-pointer、conflicting-types 當錯誤。本機先用 `-Werror=implicit-function-declaration -Werror=incompatible-pointer-types -Werror=int-conversion -k`。
6. macos-14 runner 預設 arm64-only，要 universal。mingw 的 `mkdir` 是 1-arg，`path[0]=='/'` 判斷絕對路徑對 `C:\` 失效。

## 手法

- 容器內 Wine：`WINEPREFIX` 放 `$HOME`（Wine 拒絕 `/tmp`）、Xvfb 獨立 display、`timeout -s KILL N`、`--rm`。`xdotool` 合成鍵常送不進 SDL app，改看引擎層證據：log 進度、`FAILED TO OPEN` 數、`page fault` 數。
- verbose flag：出貨預設靜默，診斷時（如 `KB_VERBOSE=1`）印字面路徑。
- mingw PE 帶 DWARF：`addr2line -e app.exe <fault VMA>`。PE image base `0x140000000`，Wine 訊息形如 `at address 0x14002A051`。

產物放哪見 kb `retro-cht/mac-app-cross-pack`「dist-all」節；macOS DMG 同檔。
