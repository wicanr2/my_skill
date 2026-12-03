# DOS compiler／runtime helper 分流

更新：2026-08-27。適用：未知函式盤點時，決定套用 Watcom、Borland、Microsoft BASIC，或維持 linked support／unknown。

## 先辨識工具鏈，再比 pattern

| 工具鏈 | 高價值正對照 | Stack 形狀 | 常見誤判 |
|---|---|---|---|
| Watcom 32-bit DOS | 32-bit extender、跨子系統 `push demand; call wrapper` | prospective ESP bound check、page-touch 或 stack grow 必須分開 | 把三者都叫 stack probe；把 demand 當 local size |
| Borland Turbo Pascal 16-bit | FLIRT／mangled RTL 名稱、unit／overlay entry | `@__StackCheck` 類以 AX 需求量、SI/SP、reserve、runtime error | `callers=0` 被誤當死碼；overlay entry 沒 direct xref |
| Borland Turbo C++ 16-bit DOS | 內嵌 `Turbo C++ - Copyright 1990 Borland Intl.`、啟動 ABI、多組算術／huge-pointer helper | far／near 參數位置、callee-clean `retf N`／`retn N`、near-to-far bridge | 由 1990 年份宣稱精確版本；把驅動或 LZEXE stub 當 RTL |
| Microsoft BASIC 16-bit | BASIC 專屬錯誤／輸入字串、SUB enter／leave、陣列 helper | 共用 frame helper 內的 prospective SP lower-bound guard | 因 `R6000` 字串改判成 C；把 linked driver 當 BASIC runtime |

pattern 只有在 compiler family、位數、calling convention 與失敗 consumer 一致時才升格。不同 compiler 的 helper 只作負對照，不互借符號名。

## 固定決策順序

1. 固定輸入雜湊、工具版本與位址空間。
2. 確認 compiler family。衝突時保留多 runtime linked-in 的可能。
3. 排除 executable entry、overlay／unit entry、interrupt、callback、export、far-pointer table 與錯誤函式邊界。
4. 保存完整 callee bytes，沿成功臂與失敗臂到 consumer。
5. 抽查至少三個不同 caller，確認 call 位於序言還是產品流程中段。
6. 分成 compiler runtime、linked support、game code、dead code、boundary error、unknown，互斥。「library 身分」與「玩家是否可見」另列一欄。
7. 只有已確認且無產品 side effect 的 helper 才從玩法缺口排除。

## Linked support 不是 compiler runtime

下列訊號優先另開 module 身分，不併入 RTL：

- I/O ports、PIT／PIC／DMA、VGA、Sound Blaster、AdLib。
- interrupt vector 安裝／還原。
- framebuffer、sprite、壓縮、記憶體平面搬移。
- 裝置廠商簽章或公開 driver API。
- 正常玩家路徑直接呼叫且會改畫面、聲音或時間。

它們可能由 C／Pascal／組語編寫，也可能位於 compiler runtime 旁邊。編寫語言與功能分類是兩個欄位。「不是遊戲作者手寫」不推導「remake 不需還原」。

## 全檔未具名函式的雙層台帳

不要求每支內部函式先取得產品名稱才允許模組分類，也不把已確認的模組身分套成每支函式的已確認語意。台帳分開保存：

1. 原始定位：輸入雜湊、工具版本、位址空間、segment、原名、原始位址與 bytes hash。
2. 模組層：compiler-runtime／linked-support／product／data，另列語意、推論等級與來源。
3. 函式層：個別語意與自己的推論等級。沒有 consumer 證據就維持 `unknown`。
4. 可見性：library 身分不推導玩家不可見。繪圖、輸入、音訊與解壓仍屬 parity。
5. 覆蓋閘門：segment、IDA function、間接／far-call target 的總數或集合改變即失敗，要求人審映射，不從舊散文自動補值。

`MSEM87`／`NO87=` 是 Microsoft 16-bit 浮點模擬器家族的高價值簽章。相鄰 dispatcher 若同時有浮點比較、取整與 emulator interrupt protocol，可作模組家族的強推論。除非 library 版本與 symbol map 另有證據，不由簽章批次套入每支歷史函式名。

## 知識入口

- Watcom：`knowledge-base/re-methodology/watcom-stack-runtime-patterns.md`
- Borland／Turbo Pascal：`knowledge-base/re-methodology/borland-turbo-pascal-runtime-patterns.md`
- Borland Turbo C++ 16-bit DOS：`knowledge-base/re-methodology/borland-turbo-cpp-16-runtime-patterns.md`
- Microsoft BASIC：`knowledge-base/re-methodology/microsoft-basic-runtime-patterns.md`
