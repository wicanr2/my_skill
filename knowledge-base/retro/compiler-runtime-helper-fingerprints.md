# 復古 remake：編譯器與 runtime 輔助函式判讀

解讀大量 unknown functions 前，先辨識 compiler family、linker／executable format、DOS extender／platform runtime、middleware、driver、packer 與自製資產工具，把 toolchain 產物與玩家可見遊戲邏輯分開。目的不是替每個 library routine 命名。

## 證據等級

| 對象 | 強證據 | 不足以證明 |
|---|---|---|
| Compiler | runtime copyright、startup ABI、多種 codegen idiom、FLIRT／signature | copyright 年份不能證明精確版本 |
| Linker／格式 | header、relocation、overlay／fixup、linker string | LE／NE／PE 不能單獨證明 linker 版本 |
| DOS extender／runtime | bundled binary 雜湊與版本字串、startup handoff、imported API | protected-mode helper 不一定是遊戲碼 |
| Middleware／driver | 版本化 config、API wrapper、resource signature | 單一舊 driver 不能代表整套版本 |
| Packer／protector | entry stub、解壓轉移、section layout、精確 marker | 異常 entry point 不必然是 packer |
| 自製工具 | 資產 header、作者／日期、多份真實資源與玩家端 consumer | 格式名稱不能證明 editor 內部實作 |

精確版本只可由精確 version string、release-specific bytes、deterministic signature 或相同工具輸出證實，否則標成 family／range。結論用 `已證實／強推論／假說／未知`。

## 判讀流程

1. 記錄 EXE、extender、setup、driver、config 與代表性資產的 SHA-256。
2. 解析主／次 executable headers。檔案位移、IDA linear address、segment:offset 分欄保存。
3. 字串只作線索，必須由 code／data consumer 證明它屬於實際 shipped path。
4. 以 IDA `.i64` 為主套用已驗證 signatures，匯出原始函式名、flags、xref 與 bytes。Ghidra、Capstone、objdump 只作交叉驗證。
5. 找跨不相關 subsystem 的高 fan-in callee，檢查 body、ABI、success／failure consumer。
6. 分群 prologue／epilogue、allocation、division、string／memory、exception、stack、thunk、I/O 與 middleware wrapper。用 pattern 定性時至少驗三個 caller。
7. 建立非破壞性索引：原始定位、附加語意、推論等級、證據、適用範圍。不可因 caller count、mnemonic shape 或 decompiler 名稱批次改名並升格成事實。
8. 從產品統計排除已證實 runtime calls，再依玩家影響、writer／consumer closure 與現有研究重排 unknowns。unknown function 數量不等於 remake 完成度。

## 常見輔助函式分類

每個候選至少記錄：函式範圍與 raw bytes、原始名稱／flags、三個代表 caller、輸入輸出、preserved registers、stack net effect、global side effects、failure consumer、remake 是否需要等價行為、重新開啟條件。

- Stack：分開 stack-limit check、page-touch probe、stack-grow allocator。
- 算術：確認 signed／unsigned、operand width、overflow 與 calling convention，不因常數相似就叫 RNG 或傷害公式。
- 記憶體／字串：確認 overlap、terminator、far／near pointer 與錯誤路徑。
- Audio：區分遊戲 cue wrapper、middleware API 與硬體 driver。remake 保留 cue 選擇與完成 gate，不逐週期翻譯 DAC／PIT／DMA。
- BIOS／DOS：保留遊戲選定參數與非標準用法，公開平台契約由規格提供。

直接證據證明函式只有 toolchain／runtime 作用且不改玩家狀態時即可停止，不必翻進 remake。仍要繼續追 caller，因為真正的 argument layout、frame allocation 與產品呼叫通常在 helper 之外。

## 產物

- 專案證據筆記：輸入雜湊、工具版本、地址空間、原始定位、bytes、推論等級與 reopen condition。
- 可重用 pattern：只存一般方法與已驗證 signatures，不含私有 binary、授權、原版程式碼或未審查的專案結論。
