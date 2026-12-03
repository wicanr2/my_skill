# Borland Turbo Pascal 16-bit runtime／編譯器輔助函式辨識

更新：2026-08-27。適用：DOS／PC-98 remake 的函式盤點與反組譯收尾。

機器可讀 registry 含完整函式 bytes，不公開散布。它登記 CoAB DOS `START.EXE` 由 IDA Borland 簽章識別的 helper／RTL（筆數以 JSON 為準），每筆保存完整 body bytes、SHA-256、原始位址、證據方法與 CoAB 處置。`IOCheck`、`RangeCheck`、`StackCheck` 另有 relocation-aware 候選 pattern。

## 適用範圍

- 只涵蓋 Borland Turbo Pascal 16-bit 產物。Turbo C、Turbo Basic、Watcom 與其他 Borland 工具鏈只把下列形狀當候選。
- `callers = 0` 不證明函式是 runtime helper、死碼或 BASIC 編譯器產物。先確認編譯器、模組載入方式與呼叫模型。

## 先拆解「沒有參考」

依序檢查：

1. 是否為 executable entry、unit initializer、interrupt callback、export 或 overlay entry。overlay manager 經 entry table 間接分派時，IDA direct code xref 為 0，函式仍是正式玩家路徑。
2. 是否有 relocation、資料表中的 far pointer、動態 segment:offset、暫存器間接呼叫，或 raw bytes 直掃得到而 IDA 沒建出的 call。`CodeRefsTo` 只是下界。
3. 是否有 IDA Borland FLIRT／mangled name。名稱是 library 身分證據，仍保留原始位址、bytes、工具版本與輸入雜湊。
4. 無符號的另一平台函式，只有 body bytes 完全相同、長度至少 16 bytes、具名來源唯一時，才可把 RTL 識別轉移為 exact。沒有命中不代表不是 RTL。
5. 排除以上後，才把真正孤兒分成空函式、錯誤函式邊界、未使用的 linked RTL 或未知。不用 `callers = 0` 批次標 `不阻塞`。

報表至少同列：平台、模組、原始位址／名稱、size、直接 callers、callees、overlay-entry／export 狀態、raw-pointer 證據、分類、推論等級與來源。

## 證據等級

| 分類方法 | 可採等級 | 限制 |
|---|---|---|
| Borland 簽章還原出完整 mangled name | 已證實 library 身分 | 不自動證明對玩家體驗不重要 |
| 另一平台與已具名 RTL body 逐 byte 相同，來源唯一，長度 ≥16 | 已證實同一段機器行為／RTL 識別 | 位址與全域資料版面仍分平台記錄 |
| 序言、常數、控制流形狀相似 | 假說／候選 | 不批次升格，不據此刪除 |
| `callers = 0` | 無 | 先排除 entry table、callback 與間接呼叫 |

確定是 RTL 後，`Random`／`Randomize`、聲音、延遲、記憶體配置失敗、I/O 錯誤與 range／stack failure 仍可能影響可見結果或故障語意。另判斷 remake 是否需要其行為契約。

## `@__StackCheck$q4Word` 參考 pattern

CoAB DOS `START.EXE` 的 IDA 9.4 Borland 簽章在 resident 位址 `1A784h` 識別出 `@__StackCheck$q4Word`。函式 25 bytes、10 條指令、直接 callers 為 0：

```text
1A784  8B F4             mov si, sp
1A786  2B F0             sub si, ax
1A788  72 0D             jb  fail
1A78A  81 EE 00 02       sub si, 0200h
1A78E  72 07             jb  fail
1A790  3B 36 ?? ??       cmp si, [stack_limit]
1A794  72 01             jb  fail
1A796  CB                retf
fail:
1A797  B8 CA 00          mov ax, 00CAh
1A79A  E9 ?? ??          jmp runtime_error_handler
```

relocation-aware 候選 bytes：

```text
8B F4 2B F0 72 0D 81 EE 00 02 72 07 3B 36 ?? ?? 72 01 CB B8 CA 00 E9 ?? ??
```

語意：以 `AX` 為所需 stack 大小，從 `SP` 扣除後再保留 `0200h` 安全區，檢查 unsigned underflow 與 runtime stack limit。安全則 `retf`，失敗以錯誤碼 `00CAh` 尾跳 runtime error handler。

這個 bytes pattern 在 CoAB 已證實。套到另一個 binary 時，未先確認編譯器版本、函式邊界與失敗 consumer，只標候選。

同族常見名稱：`@__RangeCheck...`、`@__IOCheck`、字串指派／串接、集合 membership、longint／real 算術與 System／Dos／Crt／Overlay 單元常式。優先用正式簽章名稱或逐 bytes 唯一比對，不靠一小段序言。

## CoAB 方法案例（比例不可搬到別款遊戲）

2026-08-27 的 CoAB 台帳有 923 支 `callers = 0`：855 支是 overlay entry，63 支有 Borland 簽章或跨平台 bytes 證據，其餘是 DOS 兩支空函式、DOS／PC-98 的兩個 program entry 邊界，以及 PC-98 一支 IDA 錯切的 6-byte 邊界碎片。每個專案都重跑函式全集、entry table、xref、raw pointer 與簽章比對。

## 最小驗收

1. 固定原始檔 SHA-256、IDA 版本及位址空間。
2. 對正式 `.i64` 的一次性副本輸出函式 bytes、direct xrefs 與 entry metadata。
3. 以 raw bytes／relocation／entry table 補足 IDA direct xref 的盲區。
4. 產生互斥分類，「未解釋 caller=0」為獨立欄位且必須歸零。
5. 每個批次分類保留正負對照。玩家可見 RTL 另開窄規格，不因 library 身分跳過。

## Registry 追加規則

- `exact_body_hex`／`exact_body_sha256` 只能來自完整、已確認邊界的函式。相同完整 body 才判成同一機器行為。
- 會因 relocation、全域位址或 tail-call displacement 改變的 bytes 可寫成 `??` 搜尋 pattern。跨 binary 命中只算 hypothesis，須再確認編譯器、函式邊界與失敗 consumer。
- `known_instances` 每筆記專案、平台、模組、位址空間與原始 EA。輸入身分記在 registry `sources`。
- 玩家可見或影響可重現性的 helper 標 `player_visible_review_required`，不因 library 身分歸入不阻塞。
- 同名不同 body 時新增 instance／variant，不覆寫舊 bytes。推翻舊分類時追加訂正理由並保留舊來源可追溯。
