# 背景 agent 與容器存活性

開了背景工作，就盯到它結束或收掉。成本與分工見 `45`。

## 禁止

1. 背景 sentinel 迴圈（`until [ -f x ]; do sleep N; done`、`&` 之後輪詢）。曾空轉 16 小時。等待交給 harness 的完成通知、Monitor，或前景有界指令（`timeout`、`gh run watch --exit-status`）。
2. headless dump 沒有上限。一律帶 `--frames N` 或 `timeout`。
3. GUI viewer（`eog`、`feh`、`xdg-open`）。輸出 PNG 後用 Read 看。
4. agent 進 plan mode。prompt 寫「直接執行，不要進 plan mode」。

## 判斷死活

- 看標的物的實況：檔案長大、DB 新紀錄、process 還在。心跳與 agent 說詞只作輔助。
- 輸出檔很小、沒有活躍 process、數分鐘不動，是卡死前兆，立刻介入。
- SendMessage 回 `queued for delivery at its next tool round` 是活著；`resumed from transcript` 是停過；`could not be resumed: No transcript found` 是已死，要重派。
- agent 死掉不一定有通知，它啟動的外部 process 也不會跟著停（例：ffmpeg 繼續錄靜止畫面）。
- 收孤兒用 `kill -INT`，不用 `-9`，讓 ffmpeg 寫完檔尾。已產出的部分改成誠實檔名，再從乾淨狀態重派。

## 派工 prompt 必含

- 有界：做不到就標受阻結束，不掛起。docker 同步前景執行。
- 增量回報進度，讓主 session 能從斷點接手。
- 等 CI 或 build 時寫「前景阻塞執行 `<指令>`，不設 monitor、不背景化」，並給時間上限。
- [HARD] prompt 明文寫出清理邊界：只清理自己建立的 container，禁止任何 docker prune 與 rmi，列出不准改的目錄與不准做的收尾（commit、push、清理、重編）。沒寫進 prompt 就等於允許。
- worktree 隔離需要 cwd 在 git repo 內。合併後移除 agent worktree。

## 共用機器

只動本專案、自己這次建立的資源。`--rm` 容器卻 Up 數小時時，只 `docker kill` 自己建立的；別專案的 container 先回報。
