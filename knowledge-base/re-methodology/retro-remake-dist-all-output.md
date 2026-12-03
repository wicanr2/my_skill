# Retro remake：發行輸出集中於 dist-all

2026-08-28 使用者決定：retro remake 的現行平台封包與推廣影片，一律集中在專案根目錄 `dist-all/<版本>/`。`dist/`、`build/`、`work/` 或臨時錄影目錄不得成為第二個現行交付入口。

本檔是 `dist-all/` 子目錄名稱與職責的唯一權威。技能 SKILL.md 與 `retro-remake-end-to-end-playbook.md` 只留指標。建立任何交付目錄前先讀本檔，不憑記憶或既有專案的舊目錄樹推斷版面。

## 最低契約

- `dist-all/<版本>/patch/`：不含未授權原版資料的可散布 patch 封包。
- `dist-all/<版本>/full-local/`：只有本機合法持有來源時才建立，不提交 Git，不冒稱可公開。
- `dist-all/<版本>/promo/`：推廣影片、contact sheet、抽樣幀、FFprobe、音量／靜音檢查、rights metadata 與影片 SHA-256。
- `dist-all/<版本>/smoke/`：各平台實際啟動的畫面與驗收記錄。
- `dist-all/<版本>/SHA256SUMS.json`（或等價 manifest）：該版本所有正式封包的大小與雜湊。
- `dist/` 只可保留歷史或待遷移產物，文件、腳本與交接不得把它列為現行入口。

打包、錄影與 smoke 一律在容器內執行。搬移既有產物前先確認 `dist-all/` 目標不會被覆蓋，搬移後重新核對雜湊與擁有權。
