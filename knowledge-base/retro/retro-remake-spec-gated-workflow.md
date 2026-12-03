# 復古 remake：RE → 規格 → 實作閘門

```text
RE 證據 → DRAFT spec → 證據審查 → READY spec
        → 正式實作 → 同狀態驗證 → CONFORMED spec
```

- `DRAFT`：仍有會改變行為的未知。只允許研究與可丟棄 probe。
- `READY`：證據已支持 typed input、state transition、邊界、output 與 acceptance test。
- `CONFORMED`：實作同時通過內部測試與所有適用的原版 oracle。
- `SUPERSEDED`：新證據推翻舊規格。保留舊證據與訂正理由，不重寫歷史。

只有 `READY` spec 能授權正式的行為、格式、玩家路徑或忠實度變更。實作遇到缺案時退回 `DRAFT`，不把假說寫進 production code 或 golden test。純 refactor 不改行為時，不需新增 RE spec，但維持現有契約與測試。

`READY` 最少記錄：scope／excluded scope、input hash、工具及地址空間、原始地址／offset／bytes／xref 或實驗、推論等級、typed behavior、failure mode、玩家垂直路徑、存檔影響、內部測試、原版 oracle、已知差異、停止線、權利邊界。

## 已知差異

每列標理由類別與到期條件，分兩區，不混，也不留在正文當自有規則：

- **刻意不照做**：解出來但不照做。每列寫原版怎麼做、remake 怎麼做、為什麼。
- **remake-owned**：原版對應程序沒解出來或不存在。這是會過期的標籤，原版程序解出來那一刻就改成上一區或直接照做。兩種理由要分清：「呼叫端還沒追」與「原版根本不存在」。SunDog 多數早期標成 remake-owned 的項目，原版其實都寫得很清楚。

原版素材由 runtime 讀玩家自備檔案，還是一次性解成自包含資產，也在這裡明寫。選項見 `knowledge-base/retro/retro-remake-source-selection-and-byte-signatures.md` 第五節。

## 抽樣驗證契約

目標為玩家可見行為 99% 近似、95% 信心度時，先定義母體與分層，再用單側 95% Clopper–Pearson 精確二項信賴下限。下限至少 0.99 才通過。零失敗至少需要 299 個具代表性且近似獨立的觀察。固定 smoke path 與手挑 boundary cases 仍是工程 gate，但未按抽樣設計取得時不計入信心度宣稱。

正常玩法造成隊伍全滅時，立即停止該條路徑，不再送死亡後輸入。記錄 `party_wiped`、最後有效步驟、seed、save hash、原版與 remake 結果。雙方在同狀態、同原因、相近時機全滅符合 parity。只有一方全滅，或原因／時機明顯不同，則失敗。合法全滅樣本留在分母，未執行的死亡後步驟不另算失敗。

## RND() 固定種子對拍

dosgolem 在 `~/cht/dosgolem`（自製無頭決定性 DOS 執行器）。用法與能力邊界讀該專案 `CLAUDE.md` 與 `README.md`。它支援的程式逐案擴充，「規則要求用它」不等於「它已支援這一支」。沒涵蓋時回頭用 DOSBox，並在收據標明基準不同。

- 測試涉及 `RND()` 或其他亂數判定時，用 dosgolem 固定原版測試 seed，remake 也固定測試 seed，以可重播的相同初始狀態與等價輸入對拍。
- 收據記錄兩側 seed、設定方式、工具／程式版本、初始狀態、輸入、比較結果。seed 在執行前固定，不反覆重擲或挑碰巧通過的結果當驗收。
- 不強求未受控的正式執行、即時時鐘初始化或自然運行的真實 `RND()` 逐次對拍。不把跨整段流程的精確骰序、重擲次數、亂數內部呼叫次數一致列為預設完成閘門，也不為此持續深挖原版亂數內部實作。
- 相同 seed 數字不保證不同亂數實作產生相同結果。比較前確認比較點的狀態與亂數條件可比。必要時以明示的受控亂數輸入隔離待驗規則，並在收據標示方法。固定 seed 本身不是對拍通過的證據，不得用它掩蓋規則、狀態轉移或玩家可見結果的差異。
- 固定 seed／受控亂數僅屬測試條件，不把正式遊戲永久鎖成測試結果。局部常式對拍不取代正常玩家路徑驗收。完成聲明限於實際驗證的範圍。
