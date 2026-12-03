---
name: esc-cancel-f10-quit-autosave
description: 互動式 app（GUI／TUI／遊戲）離開語意鐵則：ESC 只 cancel/back，F10（或 Ctrl+Q）才離開，離開前跳 Yes/No 並自動存檔。觸發：input handler、選單導航、quit 鍵、存檔系統、離開前確認、按錯鍵丟進度。
---

# ESC = cancel only · F10 = quit + auto-save + confirm dialog

來源：[wizardry-1-cht v1.25.3](https://github.com/wicanr2/wizardry-1-cht/commit/e70dfe2)。ESC 在 EdgeOfTown 直接 `return false`，QA agent 兩次誤觸丟掉 60 分鐘進度。

## 鐵則

1. **ESC 只取消，不結束。**

   | 場景層級 | ESC 行為 |
   |---|---|
   | 子選單／對話框／picker | 關閉，回上層 |
   | 場景級（戰鬥、商店、旅館） | 回上一個 scene |
   | 最外層選單 | 回 Title，不 kill main loop |
   | Title | 不做事或進確認流程，不直接 exit |

2. **F10（或 Ctrl+Q）是唯一的離開手勢。** 選單的離開項、視窗關閉、Alt+F4／Cmd+Q 都路由到同一個 quit-dialog state。
3. **離開前必跳 Yes/No。** 置中 modal，暗化背景，寫明會自動存檔到哪。Y／Enter 存檔退出，N／ESC 取消。不用「確定／取消」雙按鈕。
4. **Yes 先存檔再 exit。** 存檔失敗要顯示錯誤並留在遊戲，不可默默吞掉。title 或尚未進遊戲時可不存。

驗收：smoke test 證明任何場景的 ESC 都不會結束主迴圈。

不適用：一次性 CLI、以 ESC 切模式的應用（Vim）、chat 介面、沒有狀態的 viewer。
