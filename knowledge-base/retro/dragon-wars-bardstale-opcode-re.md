# 火龍之戰 / Bard's Tale：Heineman 引擎 unknown opcode 破解方法與 VM 速查

來源：opendw_dragon_wars_cht 專案的反組譯實戰（2026）。《火龍之戰》（Dragon Wars，1989）發行前一個月還叫《吟遊詩人傳說 IV》（Bard's Tale IV），由 Rebecca Heineman 主程式，與 BT1/2/3、Wasteland 同一條引擎血脈。bytecode VM 結構、opcode dispatch、資料區定址法的共用屬推論，尚未對 Bard's Tale binary 驗證，遷移時先在目標 binary 逐項驗證。

## 1. 情境：反編把 opcode 標 NULL

反編產物（如 Devin Smith 的 opendw）常把部分 opcode 在 dispatch 表 `targets[]` 標 NULL（原作者沒逆出語意）。script 跑到它們，VM halt（`last_unimpl`）。中後期 quest 物品鏈、祝福、商店交換常卡在這幾個 NULL op 的取得端。

NULL op 沒有 C oracle 可對拍。原始 binary 的反組譯本身是真值來源：直接反組譯原版執行檔該 opcode 的 handler 逆出語意，再以 vm_selftest 逐指令自證。

## 2. 破解 SOP

1. 取 dispatch 位址：查反編的 dispatch 表。火龍之戰是 `targets[0x3960 + op*2]`，例 op_64 → 0x446E。
2. 反組譯原版 binary 該位址。`.COM` 載入 `CS:0x100`，檔案 offset = 記憶體位址 − 0x100（op_64 @0x446E → file 0x436E）。工具：capstone / objdump / 專案的 `dwdisasm.py`。
3. 逐行 ASM 對映 VM state：讀寫哪個資料區（見 §3）、哪種定址、有無 operand（`lodsb`/`lodsw` = 取 1/2-byte operand）、改了哪些暫存（r2/r4/mode/flags）。
4. 找已實作的孿生 opcode 借鏡。同資料區的相鄰 op 多半已實作，照它的定址寫風險最低。例：op_64（寫 char_ext）照 op_68/op_69（讀/寫 char_ext）的 `base=(selector<<8)+unknown_4456[slot]`。
5. 實作 handler 並註冊（`t[0x64]=&...`）。所有陣列存取 bound-check（DOS 會 OOB，重製要防）。
6. vm_selftest 逐指令自證（NULL op 無 oracle，這是唯一驗證）：手塞一段 bytecode（設好 game_state / data_bytes / char_ext），`Interpreter(s).run()`，斷言結果符合反組譯語意。涵蓋正常與邊界（如「物品欄全滿」）。
7. 動態 trace 找「用在哪」：掃全部 level/shared script 動態跑 VM，記錄該 op 出現處。火龍之戰的 `trace_item_grants` 發現給物品 op 不在 tile script，在 op_58 載入的對話／商店／祝福共享 script，這步常推翻「逆不出 set 來源」的舊結論。

證據誠實：逆得出才標真值。子程式（如 op_65 的簽章比對 0x4754）沒逆出就精確記錄卡點（位址與原因），標部分，不臆造。OPCODE_REFERENCE 之類的表把舊「(inferred) 推測」改真值時，一併更正已實作但仍標「未實作」的 op（火龍之戰：0x68 早實作卻仍標 NULL）。

## 3. Heineman 引擎 VM 速查

位址為火龍之戰 DOS，BT 版位址不同但語意對映在。

暫存與全域：
- `game_state[]`（gs）@0x3860：持久遊戲狀態 bit/byte 旗標，進度 gate 用 op_9b 設、op_9d/op_50 測。
  - `gs[6]` = 當前角色 index（0..3），`gs[7]` = 當前物品槽 index，`gs[0x1F]` = 隊伍人數。
  - `gs[gs[6]+0x0A]` = selector（record 頁高位 = record_index*2）。
- `r2` = `word_3AE2`（運算暫存／資料資源內 offset），`r4` = `word_3AE4`，`mode` = `byte_3AE1`（0=byte，非 0=word）。
- `word_3ADF` = 當前資料資源（running script／物品模板…）的 bytes，即 `data_bytes`。

角色資料兩塊：

| 區段 | 內容 | 定址 | 原語 |
|---|---|---|---|
| `char_data`（data_C960，512B/員），`+0x55` = flags[85] | 屬性、祝福/詛咒旗標 | `(selector<<8)+operand` | op_5F 設 bit / op_60 清 / op_61 測；op_62 掃描 |
| `char_ext`（data_CA4C，23B×12 格/員） | 12 格物品欄（裝備/任務物品） | `(selector<<8)+unknown_4456[slot]+operand` | op_64 給 / op_67 刪+壓 / op_68 讀欄 / op_69 寫欄 / op_65 持有檢查 |

- `unknown_4456[slot]` = slot*23 的偏移表（12 格：0,0x17,0x2E,…,0xFD）。
- 祝福旗標 `flags[85]`（char +0x55）：`0x80` Irkalla、`0x10` 永恆之神（+3 全屬性）、`0x20` Enkidu。opendw struct 把 0x55 標 `gold` 是早期推測誤植，以 fraterrisus 手冊為準。RE 標籤要對拍，不照抄反編註解。

char_data 與 char_ext 在原版記憶體中重疊，不要建成兩塊獨立陣列：`data_CA4C = data_C960 + 0xEC`，背包是 512B 角色 record 內偏移 `0xEC` 起的後半段（stats 前 236B + 背包 12 槽×23B = 512），即 `char_ext[k] ≡ char_data[0xEC + k]`。

- 症狀：給物品看似成功卻丟失。
- 真因：兩塊獨立時，op_64 寫進 char_ext 的物品不進 512B record，也就不進存檔與隊伍背包。
- 修法：兩塊視為重疊窗（讀寫互鏡），或事件前後同步。BT 系列同一套 record + ext 佈局，直接套用。

### 事件與角色狀態的持久化

實作 op_64（給物品）、op_5F（設祝福）後，要把事件 VM 的角色狀態接回遊戲的隊伍 records，否則事件對角色的修改是暫態。事件執行迴圈（`run_event`）要：

- 事件前：party 512B records → VM `char_data`（member i → record i，`selector = i*2`）。設角色 context：`gs[6]`（當前角色）、`gs[0x1F]`（隊伍人數，op_64 的 party 迴圈靠它）、`gs[0x0A+i]`（各員 selector）。背包鏡射進 char_ext（重疊窗）。
- 事件後：char_ext → char_data[0xEC+]，逐欄比對寫回 party records，只有實際變動才重建，flavor 事件零副作用。
- 端到端自證：寫 deterministic test（record → VM char → op_64 → 同步 → 驗 record `[236+slot*23]` 有物品）。配 combat/save golden 確認不破。
- 殘留：互動觸發層（上鎖寶箱按鍵解鎖、NPC 對話選擇）多在未反編的 walking-engine，headless 難自動觸發 op_64。物品與地點逐一綁定是內容工：用攻略各區圖例「哪地點給哪物品」對 op_58 呼叫端的 `gs[0xD7]` = 模板 offset。

物品 CRUD 一組：op_64 給 / op_65 查 / op_67 刪 / op_68 讀 / op_69 改，共用 char_ext 定址與物品模板資源（`word_3ADF`@`word_3AE2`，模板 = DATA1 物品定義區，23B/件）。

## 4. 已逆出的代表性 unknown op

- op_64 GIVE_ITEM（0x446E）：找空格（該格 offset 0x0B==0），從模板複製 23B，`gs[7]` = 槽。全滿放棄。無 operand。
- op_67 REMOVE_ITEM（0x44CB）：從 `gs[7]` 槽起後格往前壓 23B，末槽清 0。
- op_6B move_party_reverse（0x45A1）：`adjust_position(gs[3]^2)`（反向移動）。
- op_8D read_string_input（0x49D3）：玩家文字輸入 → `gs[0xC6..]`（說暗語 gate 用）。
- op_65 HAS_ITEM（0x44B8）：0x4754 簽章比對，命中設 `word_3AE6` bit 0x40。

### 物品簽章比對（0x4754，DW/BT 通用）

「隊伍是否持有物品 X」= 拿 X 的模板記錄逐位元組比對角色物品欄裡的 23-byte 記錄：
- header（bytes 1-6, 8-10）= type/id，須完全相等。byte 7 跳過（數量/充能，因實例而異）。
- bytes 11+ = 物品名，7-bit 編碼：該 byte 高位元 `0x80` set = 還有字，clear = 結尾。比到名稱結尾且全符 = 命中。
- 命中 carry-clear，不符 carry-set。上限約 byte 22。
- 這套形是 DW/BT 物品識別的共用形。BT 中文化處理物品名顯示／存檔／gate 時直接套。名稱的高位元終止要小心 CJK 覆蓋層，別把終止位元當資料。

### 條件旗標：`word_3AE6`

VM 條件分支（jz/jnz/jb）讀 `word_3AE6`：bit `0x01` = carry、`0x40` = zero、`0x80` = sign。「設旗標」子程式如 `or [word_3AE6],0x40`（設 zero），清為 `and …,0xbf`。

- NULL op 實作要對映到引擎的 flags 字，不能只設 C++ 的 cf/zf 暫存而漏寫 `word_3AE6`，分支 op 讀的是後者。
- opendw 把 0x40 標 `sign_flag` 是標籤誤植（實為 zero）。照反組譯的 bit 行為走。

## 5. 遷移到 Bard's Tale（推論，未驗證）

- BT1/2/3 與 DW 的 opcode 編號與位址不同，但 dispatch 表、資料區、定址法的形共用。先在 BT binary 找 dispatch 表（字串錨定或已知常數跳進去），建立 op→位址，再套 §2。
- 存檔與角色 record 結構多半同源（512B record + ext 物品欄），BT 中文化的存讀檔 byte-for-byte 與 char 欄位定址可參照 §3。
- 動態 trace（掃全關卡跑 VM、記錄 op 分佈）是「逆不出 set 來源」類卡點的通用破法。

## Reference

- 專案文件：`docs/reverse-engineering/OPCODE_REFERENCE.md`（全 opcode 表）、`67_ITEM_ACQUISITION_RE.md`（取得端逆向）、`42_COMBAT_BYTECODE.md`（戰鬥真值）、`55_…QUEST_GATE…`（進度 flag gate）。
- `/retro-game-remake` skill `references/01-decompile-oracle.md`：反編當 oracle 通則，本檔是其在 Heineman 引擎與 NULL opcode 的 playbook。
- 血緣：`docs/reference/66_BARDS_TALE_LINEAGE.md`（DW = 沒掛招牌的 Bard's Tale IV）。
