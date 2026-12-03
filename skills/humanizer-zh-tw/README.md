# Humanizer-zh-TW：自然行文與文字修訂

這份技能融合 humanizer 的英文寫作規則與 Humanizer-zh-TW 的繁體中文調整方式，協助整理句子、段落及語氣，保留事實、術語、作者觀點與證據限制。適用於「更適合人閱讀」「像人寫的」「語氣自然」「減少 AI 感」等修訂要求。

主技能名稱維持 `humanizer-zh-tw`。文風特徵僅供編輯參考，無法證明作者身分，也不保證通過 AI 偵測器。

## 文件入口

| 文件 | 用途 |
|---|---|
| [SKILL.md](SKILL.md) | 融合後的規則、繁體中文範例與交付流程 |
| [英文模式與範例](references/english-patterns.md) | 處理英文或需要細例時查閱 |
| [合併紀錄](references/merge-record.md) | 來源雜湊、合併取捨與命名差異 |

## 安裝到 Codex

先複製本儲存庫，再將主技能所需檔案放進技能目錄。以下目標目錄必須尚不存在；已有安裝時，先保留本機修改再更新。

```sh
git clone https://github.com/wicanr2/Humanizer-zh-TW.git
cd Humanizer-zh-TW
mkdir -p ~/.codex/skills
mkdir skills/humanizer-zh-tw &&
cp -R SKILL.md LICENSE agents references skills/humanizer-zh-tw/
```

此方式只安裝主技能。若已使用本機名稱 `humanizer` 的版本，可沿用該安裝並同步融合內容，避免同時安裝兩份用途相同的技能；技能目錄、SKILL 的 name 與預設提示中的名稱應一致。

其他支援 SKILL.md 的工具可將相同檔案放入各自的技能目錄，呼叫方式以該工具為準。

## 使用

在 Codex 中可明確呼叫：

```text
$humanizer-zh-tw 請把這份文件改成自然、適合人閱讀的文字，保留技術細節與來源。
```

也可以直接提出「語氣自然一點」「減少 AI 感」等要求。技能保留自動選用設定。

修訂時會通讀全文、保護程式碼與資料、整理行文，再比對資訊是否遺失或增加。技術文件保留必要的限制；作者原有的第一人稱或觀點可保留，不新增虛構經驗。檔案任務寫回完成稿，回覆簡短摘要。

例如：

> 原句：這不僅僅是一次更新，而是工作方式的革命。更新加入批次處理、快捷鍵和離線模式。
>
> 改寫：這次更新加入批次處理、快捷鍵和離線模式。

## 文字浮水印子技能

[text-watermark-cleaner-zh-tw](https://github.com/wicanr2/Humanizer-zh-TW/blob/main/text-watermark-cleaner-zh-tw/SKILL.md) 是上游儲存庫的獨立技能，本庫未收錄，包含 Python 腳本與 Windows PowerShell 入口。需要時另行安裝該子目錄，先依其指引檢查，再按使用者要求處理。

```powershell
& .\text-watermark-cleaner-zh-tw\scripts\run-text-watermark.ps1 `
  -Mode Inspect -InputPath .\article.md -Json
```

主技能不會在普通文字潤飾後固定追問浮水印處理。自然改寫或不可見字元清理，都不能證明統計式文字浮水印已移除。

## 來源與授權

本專案承接 [op7418/Humanizer-zh](https://github.com/op7418/Humanizer-zh) 與 [kevintsai1202/Humanizer-zh-TW](https://github.com/kevintsai1202/Humanizer-zh-TW)，融合 [blader/humanizer](https://github.com/blader/humanizer) 的規則。既有中文版本也參考 [hardikpandya/stop-slop](https://github.com/hardikpandya/stop-slop)。

繁體中文來源的 MIT 授權保留於 [LICENSE](LICENSE)，英文來源的 MIT 授權保留於 [LICENSE-humanizer](references/LICENSE-humanizer)。文字浮水印子技能的來源與授權見該子目錄。
