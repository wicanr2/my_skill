# 有 reference 的專案：驗收對 reference 實測

port、remake、遷移、重寫、對齊規格或原版時用。編譯過、測試綠、`git diff` 乾淨、subagent 回報完成，都只反映內部自洽。

> 出處：dq3 精訊 remake（2026-07）。對拍測試全綠並打包了可玩檔，實玩時流程驅動層整個缺席。

- [HARD] 宣稱「X 完成」前問：終端使用者不碰任何後門，能走到、用到 X 嗎？不能就不算完成。
- [HARD] oracle 優先序：人親自實測 > reference 實機／錄影／原版 > 文件／攻略／規格 > agent 的分析宣稱。每個機制動手修之前，先用 reference 跑一次該機制。
- 分階段驗收算數（使用者 2026-08-16 修正）：把流程切段，每段用 debug 進入點直入並各自對 reference 驗證，全部通過即算跑完。debug hook 列成覆蓋率清單，寫明哪段由哪個入口驗過。
  - 殘留風險：debug 旗標注入的是合成起始狀態。段間狀態交接（存檔、旗標、隊伍、pending transaction）本身要列為一段。
- UI 與視覺產物 dump 出來肉眼比對 reference。「資料對但顯示錯」測試照樣綠。
- 使用者的實測回報是最高優先的 spec 來源，主動請使用者實測。
- 深挖前先問：這是往「對 reference 一致」，還是讓某機制內部自洽？後者登進 worklist。
- spec 齊（reference 行為已定、資料已定位）才動手實作。
- subagent 交回一律獨立核實：重跑測試、看 diff、抽查關鍵邏輯、視覺 dump。
