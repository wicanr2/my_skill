# 01 · 反編當 oracle

## 原則

- 反編結果只當「原版實際怎麼算」的真值參考。抽演算法後在乾淨引擎重寫，不照抄 `FUN_xxx`（無型別、纏繞 MFC／runtime）。
- 推論等級用「已證實／強推論／假說／未知」。分析寫 `docs/ORACLE_MECHANICS.md`，函式索引 `oracle/functions_index.tsv`，字串對應 `oracle/oracle_string_map.txt`。

## 取得 binary

- 優先找官方授權重製版或移植版（LairWare、Alderson Windows port），通常比原 DOS exe 好反編。
- 反編匯出可能含受保護內容，預設留私有研究區。公開 repo 只提交必要位址索引、規格、自製測試與不含原版程式碼的 clean-room 實作。

## 工具

- 有 IDA Pro 專用 image 時，以 `.i64` 的函式邊界、xref、資料流為主。Ghidra headless 只作交叉驗證或專案明確指定。沿用鎖版 image，不在任務中臨時下載未鎖版本。
- Ghidra image、版本、API 陷阱、跳表 override、字串錨定見 `knowledge-base/retro-cht/ghidra-headless-dos-re/SKILL.md`。分析與後處理腳本放同一次 `docker run`，`--rm` 容器沒有持久 project：

```
$GHIDRA/support/analyzeHeadless /tmp/proj proj -import <image.bin> \
  -processor x86:LE:32:default -loader BinaryLoader -loader-baseAddr 0x0 \
  -postScript find.py
```

- flat／raw binary 要自己定 base addr 與 processor。
- protected-mode .EXP 先解標頭（Phar Lap "MP"：pages*512+mod512=size，header para×16=資料起點），把去標頭的 image 以 base 0 匯入。
- Jython（Ghidra 11 以前）腳本第一行加 `# -*- coding: utf-8 -*-` 才能含中文。
- Capstone 用專用 image 內的鎖版。線性掃遇壞 byte 跳 1 續掃。gap-skip 在 data 區可能誤判成指令，須回 IDA 資料庫並以第二工具交叉驗證。

## auto-analysis 進不了遊戲主碼

- 成因：stripped binary 的遊戲邏輯多在 indirect call／jump table 後，從 entry 遞迴只覆蓋 runtime（MetaWare／RUN386 startup、DOS int 21h wrapper）。
- 破法：線索常數。已知機制會用的常數（CD-BIOS 中斷號 `0x93`、埠號、magic），decompile 全部函式後 grep 該常數，從那反查呼叫鏈。
- Ghidra 做法：`DecompInterface` 反編每個 func 後 grep C 文字；`getReferencesTo` 找呼叫端與寫入者；看 caller 的 `PUSH imm`／`MOV` 取常數參數。

## 抽演算法

- RNG：MSVC runtime 為 LCG `seed = seed*0x343fd + 0x269ec3`；Turbo Pascal 乘數是 134775813（見 `knowledge-base/retro/borland-tpov-overlay-re.md`）。其他 compiler 先認 runtime 再套。
- 戰鬥命中、傷害、掉落、狀態效果計時器、亂數機率：抽公式後在引擎重寫，再用回歸對照。
- 字串錨定：先在反編裡找已知文字，回溯誰引用它。

## bytecode VM 的 NULL opcode

反編的 opcode dispatch 表常把部分 op 標 NULL（未逆出），script 跑到即 halt，中後期 quest 物品與旗標取得端常卡在這。NULL op 沒有 C oracle，原版 binary 的反組譯即真值。

1. 查 dispatch 表取 handler 位址。
2. 反組譯原版該位址（.COM 檔案 offset = 位址 − 0x100），逐行 ASM 對映 VM state。
3. 照已實作的孿生 op 借定址，實作並用 vm_selftest 逐指令自證。無 oracle 時這是唯一驗證。
4. 動態 trace 掃全 script 找「用在哪」。取得端常在共享或對話 script，不在地圖格 script，會推翻「逆不出 set 來源」。

- 完整 SOP 與 Heineman 引擎（火龍之戰、Bard's Tale 同血脈）VM 資料區與定址速查：`knowledge-base/retro/dragon-wars-bardstale-opcode-re.md`。Bard's Tale 的遷移屬推論，要在目標 binary 驗證。
- 逆得出標已證實；子程式沒逆出就標部分並記卡點；順手更正「已實作卻仍標 NULL」的 op。
