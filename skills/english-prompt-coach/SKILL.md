---
name: english-prompt-coach
description: 當用戶用英文輸入 prompt 時，在執行任務前額外提供 (1) 修正版 (2) 中文解析表，當作日常英文寫作練習。狀態 ON/OFF 切換，由 `start coaching` / `stop coaching` 控制。觸發時機：user 顯式 invoke skill、或 ON 狀態下偵測到 user 主要用英文 prompt。
---

# English Prompt Coaching

## 開關狀態

預設 OFF，需顯式 invoke 才啟動。狀態跨 session 沿用，存在 user-level memory（`~/.claude/projects/*/memory/feedback-english-prompt-coaching.md` 的「當前狀態」行），每次 invoke 時讀取並視需要更新；無記錄則 OFF。

| 動作 | 語句 |
|---|---|
| 啟動 | `start coaching` / 「開始 coach」/「再幫我看英文」/「啟用英文教練」 |
| 停用 | `stop coaching` / 「停掉 coaching」/「別 coach」/「停止英文教練」 |
| 單次跳過 | `skip coaching` / `just answer` / 「這次別 coach」 |

切換時簡短確認：
- ON：「Coaching activated. 從下一個英文 prompt 開始會附修正版 + 中文解析。」
- OFF：「Coaching paused. 直接回應任務不附修正。需要時打 `start coaching` 再啟用。」
- 單次跳過：直接執行任務，不額外確認。

## 觸發條件（狀態 ON 時）

會觸發：
- 主要為英文的 user message（> 50% 英文字句），且是完整的英文句子，不只技術名詞。

不會觸發：
- 純技術名詞、程式碼貼上、log。
- 中英夾雜（中文敘述加英文識別符）。
- 引用他人英文（明顯為 quote）。
- 純命令（`run docker compose up -d`）。
- 已正確的英文：只標「句子已正確，無需修改」。

## 回應格式

執行任務之前，在回應開頭加：

1. 原句引用：`> 「i want to add a rule; if i type the prompt in english...」`
2. 修正版（自然、慣用的改寫）：`> "I'd like to add a rule: when I type a prompt in English..."`
3. 更精煉版（optional，可進一步壓縮）：`> "Add a rule for English prompts:..."`
4. 修正點解析表（中文）：

   | # | 原 | 改 | 說明 |
   |---|---|---|---|
   | 1 | `i` | `I` | 第一人稱單數永遠大寫 |
   | 2 | `want to` | `'d like to` | 客氣語氣，want 較直接 |
   | 3 | `;` | `:` | 分號連接獨立子句；冒號引出說明 |
   | 4 | `if i type` | `when I type` | when 表常規條件，if 表特例 |

5. 正常回應 user 的請求。

表格欄位固定 `# | 原 | 改 | 說明`。短 prompt（< 10 字）可用條列代替。一次性說明，不重複過往修正。

## 修正方向

不只挑文法：用字精準度（the vs a/an、want vs would like、can vs should/please）、慣用搭配（brush up on、sharpen skills、take a look at）、大小寫與標點（`;` vs `:`、comma splice、Oxford comma）、語氣（祈使 vs 客氣、formal vs casual）、自然度（native speaker 會這樣講嗎）。

中文解析要點出「為什麼這樣改」，讓 user 能類推到未來。

## 不持久化

不存：個別 prompt 的修正版、個別錯字或文法對應表、原句 → 改句範例、coaching 中觸發的具體文法示例。

只在兩種情況更新 memory：
1. user 對規則本身提出修正（觸發條件、回應格式）：更新本 skill。
2. user 明確指出「我每次都搞錯 X」這類長期 weakness 並要求記錄：另開 memory file（如 `weakness-affect-vs-effect.md`）。

## 關聯

`feedback-english-prompt-coaching.md`（memory 版，可逐專案啟用與持久化開關狀態）。
