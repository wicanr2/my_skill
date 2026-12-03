# 復古平台規格優先：硬體與作業系統 API 不重做遊戲 RE

Codex 共用規則。來源方法快照：`knowledge-base/retro-cht/retro-hardware-spec-first/SKILL.md`，原始 SHA-256 `225ec980b67ac0475dbcb028739d16693dcb64380f6e8fb8c5320a9a94d66982`。

## 核心鐵則

反組譯回答「這款遊戲選了什麼值、何時呼叫、如何保存與消費」。公開平台規格回答「硬體或 API 本來如何運作」。標準平台事實直接引用晶片 datasheet、平台 SDK／DDK、作業系統 API 文件或可信硬體手冊，不在每個專案重新用 executable 驗證。

- 專案 RE 文件可引用平台規格作前提，不把重新證明標準 API／硬體語意列成待辦、里程碑或完成 gate。
- 只有遊戲特有的參數、callsite、資料流，以及非標準硬體技巧或未記載的 API 依賴進 RE，並標示證據等級。
- 專案證據與平台文件衝突時，先懷疑位址空間、call convention、版本、模擬器設定或非標準用法。保留衝突並窄追遊戲差異，不重新質疑整個平台規格。

## DOS：DAC／PIT／音效與顯示

預設查規格，不從遊戲反推：

- 8253／8254 PIT 的基準時脈、channel、mode、counter／divisor 與 I/O port 語意。
- PC speaker、Covox／並列埠 DAC、Sound Blaster DSP／DMA／IRQ、AdLib／OPL 暫存器的標準行為。
- VGA／EGA／CGA、垂直回掃、調色盤位元寬及標準顯示暫存器。
- CPU、音效晶片與顯示晶片的公開時脈及分頻公式。

遊戲 RE 只回答：寫了哪個 port／register、選了哪個 divisor／mode、安裝哪個 interrupt handler、每次傳多少資料，以及版本／資料包如何選參數。計算 Hz 時，「平台基準」引用規格，「遊戲 divisor」引用 callsite，兩層證據不混成一個推論。

量測只作對帳。音訊長度、頻譜、模擬器 trace 可驗證數量級或版本差異，不拿寬鬆量測區間重新發明已公開的硬體常數。

## Win16／Windows：訊息、Timer、時間與 GDI

下列標準語意直接引用 Windows SDK／API 文件，不在遊戲 RE 重證：

- `GetMessage`、`PeekMessage`、`TranslateMessage`、`DispatchMessage`、`WaitMessage` 與訊息泵的一般契約。
- `SetTimer`、`KillTimer`、`WM_TIMER`、`GetTickCount`、multimedia timer 的標準參數、回呼與時間單位。
- `InvalidateRect`、`UpdateWindow`、`BeginPaint`／`EndPaint`、`BitBlt`、`StretchBlt` 等 GDI 重畫／blit 契約。
- MCI、waveOut 及標準 Win16 音訊 API 的公開介面語意。

遊戲 RE 只追下列事項，且先證明它會改變玩家行為或交付 gate：

- executable 是否真的 import／call 該 API。
- callsite 傳入的 timer ID、interval、flags、callback、window handle 或矩形。
- API event 到遊戲 state update 的 caller chain。
- 遊戲是否自行累加邏輯 tick、合併／丟棄訊息、補幀或以非標準方式解讀結果。

看到 `SetTimer` 不把遊戲內 counter 稱為毫秒、FPS 或 timer tick，也不為證明 `WM_TIMER` 的標準語意展開整條 executable。遊戲內 counter 是否等於毫秒或畫面幀，由 caller chain、資料流與必要時的動態對帳決定。時間層固定寫成：

```text
平台排程／時間來源（引用 SDK）
    → 遊戲 callsite 參數（專案 RE）
    → 遊戲邏輯 tick／狀態轉移（專案 RE）
    → GDI／音訊提交（平台契約＋專案 callsite）
```

## 文件與實作收尾

1. RE 文件的「平台前提」以連結或書目引用，不複製長篇 API 教學。
2. 規格文件只保存遊戲選擇的參數與可測行為。平台常數集中在具來源的 platform adapter／reference，不散落 magic number。
3. 同一遊戲的 DOS／Win16／其他移植版分開保存平台參數，不因欄位同名共用公式。
4. 平台規格已回答問題後，清除 Markdown、code comment 與 worklist 中的「待反組譯 API／硬體語意」斷言。
