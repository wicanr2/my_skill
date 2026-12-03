# 未完成項是資料：每條掛一個 verify

markdown 的 `- [ ]` 會長出過期斷言。與 `63` 同主題：`63` 要求先 grep，本檔把那個 grep 寫進資料，讓機器每次問。

> 案例（2026-09-10 Pool remake）：清單寫「臭雲術（`22h`）還沒接」，派發那格早已接上、測試全綠，缺的只是盤面雲團物件。這條斷言活了好幾輪，每輪都被當成「還剩什麼」的依據。

## 做法

未完成項的權威是一份 JSON（`docs/worklist.json`），markdown 那一節由工具產生。

```json
{
  "schema": "<專案>-worklist/1",
  "layers": { "feature": "玩家會撞到的", "verification": "接了但沒驗過" },
  "items": [
    {
      "id": "wandering-monsters",
      "layer": "feature",
      "title": "地圖上沒有怪物群",
      "body": "…現況與證據…",
      "blocked_by": "…卡在什麼（可選）…",
      "acceptance": "…怎樣算做完…",
      "verify": {
        "kind": "present",
        "paths": ["cmd/game/encounter.go"],
        "pattern": "還沒有地圖上的怪物群",
        "note": "程式裡的自承還在"
      }
    }
  ]
}
```

`verify` 為真代表「仍未完成」，為假代表東西做好了而條目沒改。

| kind | 語意 | 欄位 | 綁什麼 |
|---|---|---|---|
| `present` | pattern 找得到 → 仍未完成 | `paths`、`pattern` | 程式碼裡的自承註解 |
| `absent` | pattern 找不到 → 仍未完成 | `paths`、`pattern` | 型別名、函式名 |
| `json_len` | 某 JSON 欄位長度 ≤ max → 仍未完成 | `path`、`field`、`max` | 進度型清單 |
| `manual` | 一律仍未完成並標出 | 無 | 沒有機器訊號 |

`verify` 腳本：`paths` 可為檔或目錄，掃產品程式碼副檔名，跳過 `_test.` 與 `test_` 開頭的檔，pattern 用 regex。有任何一條判為「可能已完成」就 exit 1。Go 完整版（render、schema 檢查、九條測試）在 `Pool-of-Radiance-cht` 的 `cmd/pool-worklist`。

## 硬規則

- [HARD] 不用 SQLite 或二進位格式。`git diff` 要看得出哪條斷言何時改成什麼。
- [HARD] 不硬湊 pattern。沒有訊號就標 `manual`，`note` 寫將來接上時該綁什麼。
- [HARD] `manual` 一律回「仍未完成」並在報表標出。
- [HARD] verify 只看產品程式碼，不掃測試檔。測試會提到還沒接上的東西，`absent` 會誤判已完成。
- [HARD] verify 的測試要有正反對照：訊號在時報未完成，拿掉訊號後要開口。

## 綁什麼穩

由穩到不穩：數量（`json_len`）、型別／函式名（`absent`）、自承註解（`present`）、`manual`。

pattern 寫完當場對現在的樹 grep 一次，看清楚中了誰、沒中誰：

- 太窄或綁到猜想的名字會永遠為真。例：規格寫「雲團節點」就綁 `CloudNode|cloudNodes`，程式裡叫 `Cloud`、`CloudList`。
- 太寬會誤判已完成。例：`\.RemoveAt\(` 撞到 `EffectList` 的同名方法，要綁接收者 `Clouds\.RemoveAt\(`。
- `paths` 排掉定義處，否則自己中自己。

## 收尾

- markdown 那節由 `render` 產生，開頭寫「不要手改」。
- 做完就從 JSON 移走或標完成，不在 markdown 打勾。
- 每輪抓到的過期斷言記在同一處（日期、哪條、錯在哪）。

## 開工：先登記 issue，再寫 spec，才動工

使用者 2026-09-23 明示（retro-runtime-study R26）。

- 登記：每條工作先建 GitHub issue，寫標題、milestone／範圍、worklist id。`worklist.json` 的 `issue` 欄對到它，關 issue 前先跑 `tools/worklist.py`。同主題開新一輪在原 issue 留開題留言。
- spec：範圍、查證來源與合法性標準、完成條件、不做什麼。落在可版本化文件。花錢或花額度的動作寫「待使用者決定」。
- 動工與收尾照各 repo 契約：閘門、審查、worklist 確認、commit、push。
