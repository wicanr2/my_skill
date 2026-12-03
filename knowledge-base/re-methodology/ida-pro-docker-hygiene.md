# IDA Pro Docker 非 root 長期作業清單

適用：IDA Pro 9.4、`.i64`、IDC、DOS 反組譯、專案內 `tools/ida.sh`。環境與能力矩陣見 [`../retro/ida-pro-9.4.md`](../retro/ida-pro-9.4.md)，本文件不固定最新 tag。

## 固定的故障形狀

`ida-pro-9.4-ver2` 把 `ida.reg`、`ida-config.json` 與 `idapro.hexlic` 只放在 `/root/.idapro/`。容器改用專案擁有者 UID/GID 後，`idat` 回報：

```text
Cannot continue without a valid license
```

原因是 image 的授權佈署只支援 root。`.i64` 與 IDC 沒有問題。

## 每次開工前

1. 讀專案 `AGENTS.md`、`tools/ida.sh` 與本清單。
2. 沿用專案指定的 IDA image revision，不另建重複 image。
3. 容器寫入前，用唯讀掛載檢查 `.i64`、輸出目錄的 UID/GID。
4. 可寫容器一律設定 `-u "$(id -u):$(id -g)"`、`--network none`、`--memory`、`--cpus`、`--pids-limit`、`--rm`。
5. 先跑 `idat -v` 或最小已知可用 IDC，確認當前 UID 看得到授權，不等長時間分析後才發現。
6. 執行後立即抽查 `.i64`、匯出檔及目錄擁有權為目前使用者。
7. 舊 16-bit DOS 資料庫的 IDC 查詢視為可能污染 DB 的一次性作業：每個證據查詢都從唯讀 EXE 在新的 `/tmp/<task>/` 重建 `.i64`，取得輸出後不再把該副本當可重用資料庫。不對正式 `.i64` 跑新寫或未驗證的 IDC。

## IDC 與 IDAPython 的能力判定

- 單一 image 的靜默失敗不推廣成「IDA 9.4 或 16-bit DOS 不支援 IDAPython」。用專案指定 image 跑最小腳本，以輸出檔存在、非空、schema 正確、輸入雜湊相符作正對照。exit code、stdout、stderr 單獨都不是成功證據。
- IDAPython 可用與否取決於 image 內 `libpython`、IDA Python 設定與最終執行 UID。可用時優先採用，不可用才用 IDC 作有界替代，並記錄實際 image 與探針結果。根因與修法見 `knowledge-base/retro/ida-pro-9.4.md` 的 IDAPython 一節。
- 不在共用知識固定「目前可用」的 image tag。先讀專案 `tools/ida.sh` 與可重現 Dockerfile，工具鏈更新後由同一最小探針重新裁決。

## 玩法忠實度稽核

目的是判斷 remake 是否忠實時，讀 [`retro-remake-gameplay-parity-audit.md`](retro-remake-gameplay-parity-audit.md)。函式數、具名符號數只描述導航面積，不換算成逆向完成度。每個 IDA 探針要能回填一列「玩家機制、原版、remake」矩陣，只產出反編譯文字不算進度。

## 既有 root-owned `.i64`

- 不對儲存庫、`workplace/ida/`、`$HOME` 遞迴 `chown`。
- 只需查詢時，把原 `.i64` 唯讀掛載，在 `/tmp/<task>/` 以目前 UID/GID 複製一份，只對使用者擁有的副本執行 IDA。
- 要修復正式資料庫時，只針對已確認的個別檔案重建或修權並立即再驗證，不擴大到整個目錄。

## image 修正方式

不用 root runtime 當長期解法。建立有明確版本與 Dockerfile 的後繼 revision：

1. `FROM` 現有專案 image。
2. build 階段把 IDA runtime 所需的設定與授權複製到 image 內已有使用者的 `~/.idapro/`。
3. 目錄與檔案改為該 UID/GID 擁有，授權檔 `0600`。
4. runtime 仍由包裝器顯式傳入目前 UID/GID，不依賴 image 預設 root。
5. 驗收三道機械檢查：版本、最小 IDC 產檔、輸出擁有權。

授權檔不進專案儲存庫、log、截圖或報告。Dockerfile 只記錄 image 內的搬移步驟，不含授權內容。

## 失敗診斷順序

| 症狀 | 處置 |
|---|---|
| `Cannot continue without a valid license` | 查當前 UID 的 `~/.idapro` |
| IDC exit 1 無輸出 | 查 `#include <idc.idc>` 與參數傳遞 |
| exit 0 但沒有檔案 | 確認腳本有明確 `fopen` 寫檔，並查可寫目錄 |
| `Failed to initialize IDA as library` | 用另一份已知正常 `.i64` 正對照，分辨輸入損壞還是 image／授權問題 |
| 查詢成功一次後，下一支 IDC 才出現 error 4 | 不在同一副本重試，從唯讀 EXE 新建另一個一次性 DB |

## 專案已知實例

`~/cht/大時代的故事` 原用 `ida-pro-9.4-ver2`，其 `workplace/ida/WAR.EXE.i64` 是 root-owned。長期修正：

- `tools/ida-user.dockerfile` 定義 `ida-pro-9.4-ver3`，`tools/ida.sh` 使用 ver3 並加非 root 與資源界限。
- 既有 root-owned DB 不動，一律走安全入口：

  ```sh
  tools/ida.sh query tools/ida_xref.idc WAR.EXE.i64 byte_6FE7E
  ```

  `query` 從同名 `WAR.EXE` 在 `/tmp` 重建一次性 DB，以目前 UID/GID 執行，把 `.txt` 證據收到 `workplace/ida/user-output/`，再清理暫存。`raw ... WAR.EXE.i64` 會失敗即關閉，防止直接寫正式 DB。
