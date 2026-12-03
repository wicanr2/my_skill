# Borland C++ Win16（NE）RTL／編譯器輔助函式判別

來源：civ1 remake I247（DS215，2026-08）。反組譯 Borland C++ 編譯的 Win16 NE 執行檔時，把編譯器產物從「未讀函式」清單扣掉，RE 火力集中在遊戲／應用碼。輔助函式不需要 remake，認出身分即可。

## 判準（依可靠度排序）

1. 段落是最強訊號。NE header 的 C runtime entry（CS:IP 指向的段）是 Borland linker 收 c0w 啟動碼與 RTL 的段，整段都是 CRT 叢集（civ1：cseg01，994 函式中佔 156）。應用碼在其他段。
2. 指令語意（正面訊號）：
   - `int 21h` 包裝（chdir/isatty/lseek/open…，常配 DOS 錯誤碼→errno 轉換函式）。
   - 長整數算術（BC++ 2.0 RTL 原始碼查證）：
     - `N_LXMUL@`：`xchg` 開頭、最多三次 `mul`（高位字為 0 時以 `test ax,ax`／`jcxz` 跳過），暫存器傳參 DX:AX × CX:BX，回傳低 32 位元。
     - `LDIV@`／`LUDIV@`／`LMOD@`／`LUMOD@`：一份本體四個入口（CX＝0～3），小數值走單一 `div bx` 捷徑，其餘是 32 次 `shl`／`rcl` 移位試減迴圈（不是 `div` 迴圈），堆疊傳參、`retf 8`。
   - `rep movsw`（加尾 `movsb`）→ memcpy；`repne scasb` → strlen/strcpy/strcat。
   - `pop 回位址、sub sp,cx、放回、複製到 SS` → `SPUSH@`（以值傳遞結構參數）。`SCOPY@` 是從堆疊 `lds si`／`les di` 取兩個 far 指標、`shr cx,1`／`rep movsw`／`adc cx,cx`／`rep movsb`、`retf 8`（結構指派與回傳，任何模型都用 far 指標）。
   - 以固定位移存取 FILE 結構（+0x12 自指標等）→ stdio 家族。
   - `FTOL@` 見下方 BC++ 2.0 一節。
3. 「小＋高 fan-in＋短 prolog」不是判準，會整批誤判。`mov ax,DGROUP／nop／inc bp／push bp／mov bp,sp／push ds／mov ds,ax` 是 Windows far prolog（export／MakeProcInstance 相容），一般應用函式也長這樣。`inc bp`（far 標記）／`push bp`（near）只分 near/far。
4. 常數縮放小函式是應用碼不是 RTL（如 `imul 0xA0; idiv 0x64` = ×160/100 的座標換算）。查身分前先看它碰不碰應用資料。

## 其他錨點

- 版權字串 `Borland C++ - Copyright 1991 Borland Intl.` 定編譯器版本。
- `NAME()  :  file.c` 形字串是被編譯掉的除錯 log 參數，可回收原始函式名與原始檔名（civ1 收回 44 名／14 檔）。掃全部字串再追 xref，不只掃 log 函式呼叫端。
- CRT 叢集內可個別認出的：srand/rand（RNG 狀態）、itoa/ltoa（base 檢查 2..36）、qsort（陣列＋元素大小＋比較函式指標）、tolower。
- printf 樣板（civ1 I248）：`push <putter 函式>; push <FILE* stdout>; push fmt; lea ax,[bp+arg 後一格]; push ax`（=&varargs）→ 呼叫格式化核心 `__vprinter`。putter 本體開頭做 FILE 旗標檢查（+2 bit3）加逐字元。
- far heap 鏈（civ1 I248）：`回 ds:固定位址` 的 3 指令 thunk（heap 基底）→ 配置核心做 32-bit size 對齊（+7 & ~3）→ farmalloc 外層「暫換全域旗標再呼叫核心」。外層形狀（null 檢查加全域暫換）與 fopen 幾乎相同，定身分前先讀核心一層，別按包裝層猜。

## 工作流

1. IDA batch 匯出全函式特徵：ea、size、segment、fan-in/out、資料 xref 數、前 64 bytes、前 16 行 disasm（civ1：`tools/ida/export_helper_scan.py`）。
2. 依段落圈 CRT 叢集，段外用指令語意掃候選，逐條讀 disasm 定身分。
3. curated 身分表放進分類工具，輸出機器可讀 JSON（civ1：`tools/re/classify_runtime_helpers.py` → `runtime-helpers.json`），遇到 `sub_XXXX` 先查表再決定要不要開新 RE。
4. 證據等級分開記：逐條讀過 = 已證實；只靠段落 = 強推論（引用前先讀本體）。

## BC++ 2.0 RTL 原始碼查證的 helper 特徵

來源：retro-runtime-study M1，2026-09。依據 Borland C++ 2.0 RTL 原始碼、以原廠 BCC 2.0 在 dosgolem 重編與出貨 `.LIB` 對拍（helper 模組全部相同）、自寫測試程式在 small／large／huge 反組譯與實跑。完整說明見 [編譯器 helper：程式裡看不到的函式呼叫](https://github.com/wicanr2/retro-runtime-study/blob/main/docs/10-borland-crtl/compiler-helpers.md)。以下是 DOS 版函式庫的結論，Win16 版除特別註明外相同。

- 命名：`N_` 給 near 呼叫、`F_` 給 far 呼叫，編譯器依記憶體模型選用（small 呼叫 `N_LXMUL@`，large／huge 呼叫 `F_LXMUL@`）。組語寫的名稱，連結後不再多加底線。
- `N_` 入口改寫 far 框架：多數 helper 入口是「`pop` 某暫存器、`push cs`、`push` 回去」，再進以 `retf` 結尾的共用本體。例外：`LXMUL@`、`PCMP@`、`PSBH@` 各有 near／far 兩份本體；Win16 版 `CWIN*.LIB` 另有自己的 `N_SCOPY@`（以 `ret 8` 結尾，不改寫堆疊）。
- 呼叫端特徵：`call` 前面四個 `mov` 載入 DX、AX、CX、BX，`call` 之後不調整 SP，多半是 helper，不能用 `add sp,n` 推參數個數。
- 長整數位移 `LXLSH@`／`LXRSH@`／`LXURSH@`：DX:AX＋CL，`cmp cl,16` 分兩支。位移量 ≥32 的結果隨 CPU 而異（8086 不遮罩位移量）。
- huge 指標：`PADD@`／`PSUB@`／`PCMP@`／`PSBP@`／`PADA@`／`PSBA@`／`PINA@`／`PDEA@` 正規化成「位移 0～0Fh」，特徵是 `add dx,1000h`／`sub dx,1000h`、`mov cl,4` 右移、`and ax,0Fh`。`PSBH@` 以 `__AHSHIFT`（DOS 為 12）參數化，DOS 與 Windows 共用。
- `-N` 堆疊檢查（每個函式開頭）：near 資料模型 `cmp ___brklvl,sp`＋`jb` 通過；far 資料模型 `cmp __stklen,sp`＋`ja` 通過（huge 先載入 ES）。失敗呼叫 `OVERFLOW@`（DOS：`int 21h AH=09h` 印 `Stack overflow!` 後結束）。Win16 的 `CHKSTK@`（`__aNchkstk`／`__aFchkstk`）是另一種：AX 帶區域變數大小，檢查後直接調 SP。
- `FTOL@`：`fstcw`、控制字高位元組 OR 0Ch（向 0 截斷）、`fistp qword`、`fldcw`，回傳低 32 位元。
- 除以零：C0 接管 `int 0`，寫 `Divide error` 到 stderr、`_exit(3)`，不跑 atexit、不 flush。
