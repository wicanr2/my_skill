---
name: dev-setup-bundle
description: 把一個專案的開發環境打包成可攜的 dev-setup 壓縮檔，讓另一台電腦解開後能重建 build/打包環境，並用 `claude -r` / `--continue` 接續同一個 Claude 對話與記憶。觸發：使用者說「打包開發環境」「dev-setup」「把專案搬到另一台機器繼續」「讓 claude -r 在別台接續」「開發環境包含素材重新打包」「session handoff bundle」「previous-work.md」。
---

# dev-setup bundle：可攜開發環境與 `claude -r` 跨機接續

目標是另一台電腦解開後無縫接續，關鍵是在別台下 `claude -r` / `--continue` 接上同一個 Claude 對話與記憶。少了這層只是備份，不是 handoff。

## 必含三層

1. 可重建的環境：source（含完整 `.git` 所有分支）、所有 Dockerfile、build / 打包 / 除錯腳本、素材（原始資料、字型、工具）。
2. 工作狀態交接：`SETUP.md`（怎麼重建環境）、`previous-work.md`（做到哪、為什麼、未做項、記憶摘要）。
3. Claude session：`claude-session/`，把 `~/.claude/projects/<encoded-cwd>/` 整個帶過去（對話記錄 `*.jsonl` 加 `memory/`）。

## 打包

```bash
# cwd /home/me/proj → ~/.claude/projects/-home-me-proj（絕對路徑、`/`→`-`、開頭加 `-`）
cp -a ~/.claude/projects/<encoded-cwd> ./claude-session/projects/

tar --zstd -cf dev-setup-YYYYMMDD.tar.zst \
  --exclude='*/build' --exclude='*/run-conf' --exclude='__pycache__' --exclude='*.AppImage' \
  <source-dirs> <docker-*/> <packaging-scripts> <assets...> \
  SETUP.md previous-work.md claude-session
```

各專案 `build/` 產物與 docker images 可重建，不入包。但有 Dockerfile 不等於可重建，打包前逐一檢查外部依賴：

```bash
grep -nE 'curl|wget|git clone|ADD +https?://' <docker-dirs>/Dockerfile tools/Dockerfile.*
```

- 沒有 Dockerfile（inline build 出來的）：先補一份再打包。
- 依賴會消失的來源（nightly build、快照 URL、沒有 tag 的 branch HEAD、已封存 release）：把檔案下載存進 `docker/<name>/vendor/` 一起打包，Dockerfile 改成「有存檔就用、沒有才回退下載」。vendor 放 `.gitkeep`，否則乾淨 clone 後 `COPY vendor/` 失敗。這類 image 多半釘死版本，釘死通常有理由：換版就換行為（模擬器換音色與時序、編譯器換 codegen），既有產物失去可比較的基準。
- 依賴穩定來源（官方 base image、釘死 commit 的 git repo、套件管理器）：照舊排除，新機器重建。

每個 image 都要有執行時自動重建的路徑（腳本裡 `docker image inspect` 不中就 `docker build`）。沒有這層的 image 被清掉時不會有任何錯誤訊息，下一次執行才失敗，且失敗的樣子像別的問題。

## `claude -r` 跨機接續（寫進 previous-work.md 與 SETUP.md）

`claude -r` 的 session 清單依當前工作目錄編碼分目錄，跨機要對得上：

- 新機器把專案放到相同絕對路徑，還原 `claude-session/projects/<dir>` 到 `~/.claude/projects/<dir>`，再 `cd <proj> && claude --continue`（接最近）或 `claude --resume`（挑清單）。
- 路徑不同（不同 user/home）：把 `~/.claude/projects/<dir>` 改名成新路徑的編碼，或直接 `claude --resume <SESSION-UUID>`（用 UUID 不卡路徑，同 repo 任意目錄都找得到）。
- 最小集：`<UUID>.jsonl` 加 `memory/`。專案檔要存在於該路徑，git 與驗證才會動。
- 不需搬：全域 `~/.claude/settings.json`、`~/.claude.json`。MCP 與登入在新機重設。
- 最近一次 session 的 UUID 明寫在 `previous-work.md`，接手者一行 `claude --resume <UUID>` 即可。

## previous-work.md 內容

專案現況快照（分支 HEAD、成品清單、GitHub / patch 狀態）、本次做的工作（依主題）、工具鏈 / harness、待辦與開放項目、鐵則與硬約束、在別台接續（`claude -r` 步驟加最近 UUID）、記憶索引。

## 隱私

對話記錄 `*.jsonl` 含完整對話。dev-setup 屬私用（可能含版權素材或客戶名），勿公開散布。分享給他人前先評估是否抽掉 `claude-session/` 與機敏素材。

## 來源

- freesynd-cht（極道梟雄 / Syndicate 繁中化）2026-06 收尾：source + Dockerfile + 素材重建包、`previous-work.md`、`claude-session` 讓另一台機器 `claude -r` 接續。`claude -r` 機制經 Claude Code docs（Sessions）確認。
- 外部依賴一條來自 mm2（Might and Magic II 繁中化）2026-09：BlastEm 固定版 image 被清掉後，`docker/blastem/Dockerfile` 雖在，卻依賴 retrodev.com 的 nightly，會被上游輪替刪除。把 5.8 MB tarball 存進 `vendor/` 後 image 才可拋棄。
