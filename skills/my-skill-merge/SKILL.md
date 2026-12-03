---
name: my-skill-merge
description: 把本機 `~/.claude/` 的 rules / skills / agents / personas 同步進「公開」GitHub repo `my_skill`,內建機密過濾與去識別化。方向單一:`~/.claude`(私有,含真實客戶名) → `my_skill`(公開清洗版)。先用 denylist 排除客戶機密資產,再對保留的通用資產逐行 sanitize,最後列 diff 等使用者確認才 push。觸發條件:使用者要求「merge ~/.claude 進 my_skill」「同步我的 skill 到 GitHub」「更新 my_skill repo」「把新 rule/skill 推上去」「跑 my-skill-merge」。不做 copy & paste,一律 review 後再併。
---

# my_skill merge skill

把 `~/.claude/` 的通用工作資產同步進公開 repo `my_skill`（`github.com/wicanr2/my_skill`）。`my_skill` 只收與專案、客戶無關的通用資產：通用方法論 rule、可公開的 game-port / 工具 / 自動化 skill、agent persona。

## 最高原則（違反會洩漏客戶機密，不可妥協）

1. 方向單一：`~/.claude`（私有 source）→ `~/my_skill`（公開 target）。絕不反向覆蓋。`my_skill` 的同名檔常是已清洗版，反向會洩漏真實客戶名。
2. review，不 copy & paste。每個要併入的檔案先讀內容、跑 denylist 掃描、sanitize，才寫進 target。
3. 公開即不可逆。寧可漏掉一個通用 skill，不可放進一個機密 skill。
4. 真名只存在私有檔 `~/.claude/.my-skill-merge-private.sh`（不進 repo）。本 SKILL.md、commit、README 一律只用代號（客戶A/B/C、vendor-x、專案X/Y）。新增客戶碼只改私有檔。
5. push 前必停：`git add` + `commit` 後列出 `git diff --staged` 摘要，等使用者確認才 `git push`。
6. 永遠先 `fetch`，不擅自 `pull --rebase`（兩台電腦同時 push 時 rebase 會洗掉遠端 commit）。
   - `git fetch` 後 `git status -sb` 看 ahead/behind。
   - fast-forward 才自動 merge：`git merge --ff-only origin/main`（local clean、remote 領先）。
   - diverged 必停：列出兩邊 commit，問使用者 merge / cherry-pick / 手動 review。
   - `--force`、`--force-with-lease`、`git reset --hard` 都需使用者明確要求。

## 私有設定

執行前先載入：

```bash
source ~/.claude/.my-skill-merge-private.sh
# 提供:
#   $MSM_DENY         denylist 關鍵字 regex(真實客戶/系統名)
#   $MSM_DENY_SKILLS  整資料夾排除的 skill 名單(客戶專屬)
#   msm_sanitize      真名→代號 的 sed 過濾函式(stdin→stdout)
```

私有檔不存在時停止並回報，不用空 denylist 跑。

## 哪些併入、哪些排除

| 類別 | 併入 | 排除 |
|---|---|---|
| Skills | 與客戶/公司無關的通用工具、game-port、自動化、persona-style skill | `$MSM_DENY_SKILLS` 名單內者；`description`/內文命中 `$MSM_DENY` 者 |
| Rules (`~/.claude/rulebook/`) | 編號 ≥ 40 的通用方法論（learning-loop、ubiquitous-language、retro-readme…） | 編號 < 40（個人身分、客戶領域規則、私有 agent 邊界） |
| Agents (`~/.claude/agents/`) | 預設整類不併（現有皆帶客戶/公司 lore）。日後出現確認零客戶 lore 的通用 agent，逐一 review 才議 | 全部 |
| Personas (`~/.claude/personas/`) | 通用人格（研究協作者、技術老師…） | 帶客戶/公司 lore 者 |

對每個「target 沒有、source 有」的候選檔跑 `grep -iEl "$MSM_DENY" "$candidate"`，有輸出即命中、排除並回報原因。同形誤命中（`VmState` 含 "vms"、遊戲 XOR `delta`、vendor 範例字串）要讀上下文確認再決定。

## sanitize 去識別化

保留的通用資產若殘留私有資訊，改寫後才寫入：真實客戶名 → 代號、絕對 home 路徑 → `~`、移除對私有 skill 的交叉引用。對照表在私有檔的 `msm_sanitize`：`msm_sanitize < "$src_skill" > "$target_skill"`。公開可見的代號：`客戶A/B/C`、`vendor-x`、`專案X`、`專案Y`。新出現的客戶名、場域、專案碼，在私有檔 `msm_sanitize` 補一條 `sed` 規則並在 `$MSM_DENY` 補關鍵字，不把真名寫進本檔或 commit。

## 工作流

1. 載入私有設定（不存在則停）。
2. 盤點差集：
   ```bash
   comm -13 <(ls ~/my_skill/skills|sort) <(ls ~/.claude/skills|sort)   # .claude 獨有 = merge 候選
   ```
   `comm -23` 取 my_skill 獨有（不動），`comm -12` 取交集（檢查清洗版是否仍同步）。
3. 候選過濾：先比對 `$MSM_DENY_SKILLS`，再跑 `$MSM_DENY` 掃描，通過者才進下一步。
4. 交集檢查：同名 skill 用 `diff`。差異純為去識別化（my_skill 是清洗版）則保留 my_skill 不動。source 有真正的通用內容更新則手動 sanitize 後併入，不整檔覆蓋。
5. Rules：併入編號 ≥40 的通用 rule，新編號 rule 先掃 denylist。
6. sanitize 後寫入，連同必要的非機密附檔。
7. 更新 README：Skills/Rules/Personas 表格與「結構」樹補上新項，一句話描述沿用 repo 風格（用途加觸發時機）。
8. 全 repo 終掃：`grep -rinE "$MSM_DENY" ~/my_skill --exclude-dir=.git`，只能剩誤命中或本 skill 的代號說明。
9. commit、列 diff、停：
   ```bash
   cd ~/my_skill && git add -A && git status --short
   git commit -m "<繁中說明本次 merge 了什麼、排除了什麼>"
   git diff HEAD~1 --stat
   ```
   回報「併入了什麼 / 排除了什麼（附原因）/ sanitize 了哪些」，等確認才 `git push`。

## commit message

繁體中文，說明併入 X、排除 Y（機密原因）、sanitize 了哪些，一律用代號。結尾帶：

```
Co-Authored-By: Claude <noreply@anthropic.com>
```
