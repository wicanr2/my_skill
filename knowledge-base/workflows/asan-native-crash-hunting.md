---
name: asan-native-crash-hunting
description: 用 AddressSanitizer 追 C/C++ 原生程式的記憶體錯誤(越界、use-after-free、重複釋放)。觸發:「玩一陣子就 crash」「偶爾閃退」「在我這台正常在別台會掛」「隨機崩潰」「記憶體越界」「segfault 但重現不了」「加 ASan」「sanitizer」,或改完緩衝區/繪圖/解碼相關程式碼要驗收。適用 ScummVM/SDL 遊戲、C++ 服務、任何自己編得出來的原生程式。
---

# ASan 追原生崩潰

## 為什麼「跑跑看」測不出來

越界寫通常很快炸，因為破壞了別人的資料。越界讀只讀到隔壁記憶體，拿到看似合理的值，程式照跑，會不會出事取決於當下記憶體佈局。症狀：A 機器跑一整晚沒事、B 機器五分鐘掛；加一行 `printf` 後不再重現；玩家端隨機閃退。測試次數證明不了什麼，要讓「讀到不該讀的位置」本身變成可觀測事件。

## 能力邊界

- 抓得到：heap/stack/global 越界讀寫、use-after-free、use-after-return、double-free、部分洩漏（LeakSanitizer）。
- 抓不到：邏輯錯、整數溢位、資料競爭、未初始化讀取、GPU 端與跨 process 問題。ASan 乾淨不等於程式正確。
- 抓不到同一塊配置內部的越界（struct 內欄位 A 寫到欄位 B、大 buffer 內部的陣列越界）。redzone 在配置邊界上，這是最常見的漏抓。
- 代價：速度約慢 2 倍，記憶體約 3 倍，互動測試仍可操作。

## 編譯

```bash
CXXFLAGS="-fsanitize=address -fno-omit-frame-pointer -g -O1" \
LDFLAGS="-fsanitize=address" \
./configure …
make -j$(nproc)
```

- 編譯與連結都要帶旗標，少一邊會連結失敗或靜默失效。
- `-O1`：`-O0` 太慢，互動測試卡到不能玩；`-O2` 以上可能 inline 掉出事那行。

### [HARD] 編在獨立的樹，不就地編

原本的 `.o` / `.a` 沒插樁，混在一起時那些部分不會被檢查，也沒有提示，結果是「掃描乾淨」的假象。

```bash
tar cf - --exclude="*.o" --exclude="*.a" --exclude=".git" . | tar xf - -C /path/asan-src
cd /path/asan-src && rm -f config.mk config.h
```

同一個坑的另一種形狀：mingw 交叉編譯時，共用樹裡殘留的 ELF `.o` 會被 mingw ld 靜默跳過，症狀是「符號明明有定義卻連結失敗」。換工具鏈或旗標一律用乾淨的樹。

## 執行

```bash
ASAN_OPTIONS="detect_leaks=0:halt_on_error=1:print_stacktrace=1" ./program …
```

- `detect_leaks=0`：找崩潰時洩漏噪音會蓋住重點，要查洩漏再單獨開一輪。
- `halt_on_error=1` 是預設，寫出來是明確。
- 一個 process 只報第一顆錯，除非編譯加 `-fsanitize-recover=address` 並設 `halt_on_error=0`。每個情境各跑一輪獨立 process。第一顆會遮住後面的，被遮住的沒有任何跡象。修完一顆要重掃，不假設剩下的乾淨。

## 情境矩陣

沿著程式碼分支點展開：哪裡有 `if` 決定走不同的記憶體路徑，每一邊都跑一輪。例（疊層合成）：基準倍率、非整數倍 x3（升採樣索引在非整數倍才踩邊界）、高倍率 x4（等同高 DPI 螢幕回報物理像素）、另一種後端（每像素 2 bytes 與 4 bytes 是不同分支）、開比例校正（多一次 200→240 拉伸，緩衝區大小不同）。

- 每輪跑完先確認條件真的生效（例如印出實際疊層尺寸）。參數沒吃到的那輪白跑，結果卻一樣是「乾淨」。
- 操作要密集且涵蓋不同子系統：移動、選單開關、存讀檔、視窗縮放、場景切換。互動用 `xdotool` 自動化，搭配 Xvfb 在容器裡跑。

## 判讀報告

```
ERROR: AddressSanitizer: heap-buffer-overflow on address 0x... at pc 0x...
WRITE of size 1280
    #1 stretch200To240Nearest(...)   graphics/scaler/aspect.cpp:123
    #3 SurfaceSdlGraphicsManager::internUpdateScreen()
0x... is located 0 bytes to the right of 614400-byte region
```

- size 是一次操作的位元組數，`1280` 這類數字常等於「一列寬度 × 每像素位元組」，可反推是哪個迴圈。
- `to the right` 越過尾端，`to the left` 往前越界。用 region 大小 M 反推「應該是幾乘幾」（`614400 = 640 × 480 × 2`）。
- stack trace 前幾層常是 libc 或 sanitizer 的框架，找第一個專案內的函式。配置點 trace（`allocated by thread T0 here`）確認當初的配置尺寸。

沒有 ASan 時，macOS crash log 的 `KERN_INVALID_ADDRESS at 0x...` 加記憶體區段圖有等價資訊：出事位址正好是某 region 的結束位址 +1，就是越界，等同 ASan 的 `0 bytes to the right`。只有玩家端 log、無法自己重現時特別有用。

## 驗收

同一組條件、同一份操作腳本下做前後對照。「修完掃描乾淨」單獨看沒有意義，可能是剛好沒走到那條路徑。

```
修正前：1 顆 heap-buffer-overflow(stretch200To240Nearest)
修正後：0
```

不能只驗沒有崩潰。改的是顯示邏輯時還要確認畫面正確：刪掉越界那行當然不再越界，但畫面也沒了。

## 實例

ScummVM AGOS 中文化（2026-07）：

- 疊層合成越界（高 DPI 下升採樣索引衝出來源畫面）：玩家的 macOS crash report 發現，出事位址等於 buffer 結束位址 +1。
- 比例校正重複套用寫出緩衝區：ASan 在修完上一顆後掃出。
- 字型檔損毀時照檔頭讀過界：讀程式碼發現，補檔頭驗證。

完整根因 `~/scummvm/elvira_cht/workplace/docs/AGOS_PITFALLS.md` §3.2–3.6。headless 互動測試怎麼搭 `~/scummvm/elvira_cht/workplace/docs/TESTING.md`。

## 其他工具

- MSan：未初始化讀取，整條依賴鏈都要插樁。
- TSan：資料競爭，不能與 ASan 同時開。
- UBSan：整數溢位、對齊錯誤、null deref 等未定義行為，可與 ASan 同時開。
- Valgrind memcheck：不能重編、只有 binary 時用，慢 10–50 倍。
- 邏輯錯、狀態機錯都不歸這些工具管，要插樁印狀態或反組譯。

## Reference

- [AddressSanitizer 演算法與 redzone/shadow memory 設計](https://github.com/google/sanitizers/wiki/AddressSanitizer)
- [ASAN_OPTIONS 旗標清單](https://github.com/google/sanitizers/wiki/SanitizerCommonFlags)
