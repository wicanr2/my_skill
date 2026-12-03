# 工具鏈與 compiler runtime 指紋辨識

解讀未知函式為遊戲邏輯前，先辨識 compiler、linker、executable 格式、DOS extender／平台 runtime、middleware、driver、packer 與自製資產工具。compiler 產生的 prologue、library code、thunk、錯誤路徑與 middleware wrapper 可能形成數百個跨子系統 caller，先分類能減少錯誤的產品語意。目的是分開產品行為與工具鏈輸出，不當完成度指標，也不為每個 library routine 命名。

## 證據矩陣

各元件獨立記錄：

| 元件 | 強錨點 | 常見過度宣稱 |
|---|---|---|
| Compiler family | 內嵌 runtime copyright、startup ABI、多種 codegen idiom、FLIRT／signature match | copyright 年份證明精確 compiler 版本 |
| Linker／executable 格式 | header magic 與欄位、overlay／fixup 配置、linker 字串 | LE／NE／PE 本身證明單一 linker 版本 |
| DOS extender／平台 runtime | 附帶 binary 的版本字串與雜湊、startup handoff、import 的 API | 每個 protected-mode helper 都是遊戲 code |
| Middleware | 有版本的 config／driver 字串、API wrapper、resource signature | 一個舊 driver 版本定義整個 middleware release |
| Packer／protector | entry stub、解壓轉換、section entropy／配置、確切的工具標記 | 不尋常的 entry point 一定是 packing |
| 自製工具 | 資產 header signature、作者／日期、多個真實 resource、玩家 consumer | 資產格式名稱證明編輯器的實作細節 |

用 `proven`、`strong inference`、`hypothesis`、`unknown` 標註。精確版本需要確切版本字串、決定性 signature、release 專屬 bytes 或獨立吻合的工具輸出。年份範圍或相容的 FLIRT family 只能寫家族。

## 流程

1. 對 executable、附帶的 extender、setup 工具、driver、config 與代表性資產取雜湊，解析主要與次要 header，各位址空間分開記錄。
2. 匯出含檔案 offset 的可印字串，在 code／data consumer 確認屬於實際出貨路徑前只當線索。
3. 需要時先跑 IDA：套用設定的 signature，匯出原始名稱／flag／xref，未匹配的函式保留 unknown。
4. 找出橫跨無關子系統的高 fan-in 函式，檢查函式本體與失敗 consumer 後才標為 runtime。
5. 聚類重複的 prologue、epilogue、配置、除法、字串／記憶體、例外、stack、thunk、I/O 與 middleware wrapper pattern，用 pattern 前至少驗證三個 caller。
6. 建立非破壞性索引：原始位置＋語意＋信心＋證據＋範圍。不因 caller 數、助記符形狀或反編譯器產生的名稱而批次改名。
7. 把已證實的 runtime 呼叫從產品呼叫統計移除，再依玩家影響、writer／consumer 閉合度與既有研究足跡重新排序剩餘 unknown。
8. 把原作工具鏈記成文化史：商業元件、自製工具、署名作者、日期、格式與剩餘不確定項。

## runtime pattern 分類

每個候選記錄：確切函式範圍與 raw bytes、原始分析名稱與工具 flag、呼叫前後的代表性 caller、輸入／輸出／保留的暫存器／stack 淨效果／全域副作用、成功與失敗 consumer、remake 需要等價行為或依賴現代 runtime、重新開啟條件。

- 區分相似 pattern：stack 處理分 stack-limit check、page-touch probe 與 stack-grow allocator，音訊分遊戲自有的 cue wrapper 與 middleware library 函式。BIOS／DOS helper 保留遊戲選的參數，標準平台契約取自規格。
- 直接證據證明 helper 只屬 toolchain/runtime 且沒有玩家 state 副作用時即停止，不轉寫進 remake。helper 之後的 caller 仍要追，真正的 frame 配置、參數配置與產品呼叫在那裡。

### Watcom distant tails and false ownership

Watcom 可能把 cold branch、switch case、共用 tail 與錯誤路徑放得離主函式很遠，遠距 block 可能落在另一個 symbol 的線性範圍內再跳回。IDA 可能把巨大位址區間合併成一個函式，或把 tail chunk 指給誤導的 owner。

1. 保留 raw block、原始位址、bytes、IDA owner、最近的外部 symbol 與兩者的分歧，不重新命名任一方。
2. 追所有 predecessor／successor edge，找出跳回主體的 return jump。
3. 跨 incoming edge 重建暫存器來源。要求 base＋stride＋index 證據，才把吻合的 displacement 稱為玩法欄位。
4. 外部 symbol 範圍內是否有同一個 record-base 引用也要檢查，outlined tail 可以合法違反連續 symbol 範圍。
5. 自動 offset 命中視為候選，人工審查控制流與資料流後才升級。jump graph 清楚但 incoming 暫存器狀態不清時用 strong inference，單憑長距離 jump 最多支持 strong inference。
6. 以單一 record 匯出：函式 entry／所有 chunk、raw tail bytes、IDA owner、最近外部 symbol、每個直接 predecessor／successor、return target、incoming 暫存器定義鏈。缺少的 indirect edge 標為 unrecovered，不虛構線性 fall-through。

tail 的 ownership 與欄位語意是兩個結論，base、stride、index 與玩家可見 consumer 要各自閉合。不為讓 decompiler 畫面好看而全域修復函式邊界，先用非破壞性的註解／索引，並保留原資料庫的 ownership 供回溯與跨工具比對。

## 產出

維護兩份：綁定版本的專案證據筆記（雜湊、offset、位址、bytes、工具版本、信心等級），以及可重用的 pattern 參考（只含通用方法與已驗證 signature，不含專有 binary、受著作權資產、授權或專案專屬結論）。

clean-room remake 可替換 compiler runtime、DOS extender、硬體 driver 與 middleware 內部實作。證據支持時，保留玩家可見的選擇：檔案格式、cue 選擇、timing gate、輸入行為與資產工具的文化署名。
