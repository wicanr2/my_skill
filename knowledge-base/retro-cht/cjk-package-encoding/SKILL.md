---
name: cjk-package-encoding
description: CJK 中文化專案打包給玩家時的編碼陷阱與定案做法：Windows zip 中文檔名讓玩家「解開後檔案消失」、.bat 存 CP950、.txt 存 UTF-8 with BOM、CRLF、tar.gz 無此問題、兩段式寫檔會靜默失敗。觸發：「Windows 包解開檔案不見了/中文檔名亂碼」「zip 中文檔名」「.bat 中文顯示亂碼/chcp 950」「記事本開 txt 亂碼/BOM」「打包給 Windows 玩家」「CJK 中文化交付包編碼」「patch 包 readme 用什麼編碼」。
metadata:
  type: reference
---

# CJK 中文化交付包的編碼陷阱

這類問題在 Linux 開發機測不出：本機解得開、看得懂，到了繁中 Windows 檔案卻「不見了」。

## [HARD] Windows zip 不能放中文檔名

症狀：玩家回報解開後 `.bat` 不見，或檔名是一串亂碼。

真因：
- zip 格式沒有檔名編碼欄位。後來用 general purpose flag 的 bit 11(EFS，`0x800`)追加「檔名是 UTF-8」的宣告。
- Info-ZIP `zip`(Linux 標準工具)以 UTF-8 bytes 寫檔名，預設不設該旗標。
- 繁中 Windows 的解壓工具(檔案總管、舊版 WinRAR)見無旗標，就用系統 ANSI(CP950)解讀那串 bytes。運氣好得到亂碼，運氣差則該序列在 CP950 是非法序列，解壓工具直接跳過該檔。

修法(三層一起做)：

| 層 | 做法 |
|---|---|
| 檔名 | 一律 ASCII(`PLAY-XXX.bat`、`README-CHT.txt`)。中文留在檔案內容，例如 `.bat` 開頭 `echo` 幾行中文提示 |
| zip | 非 ASCII 檔名必帶 UTF-8 旗標，打包後驗一次：遍歷 `ZipFile.infolist()`，檔名含 `ord(c) > 127` 時 `flag_bits & 0x800` 必須為真 |
| 內容 | `.bat` 有中文訊息存 CP950、無中文用純 ASCII，都不加 BOM（舊版 `cmd.exe` 會誤判第一個命令），`.txt` 存 UTF-8 with BOM，都用 CRLF |

## `.bat` 存 CP950

`cmd.exe` 讀 `.bat` 用目前字碼頁。啟動器慣例開頭 `chcp 950`，檔案本身也必須是 CP950(Big5)，否則 `echo` 的中文亂碼。UTF-8 加 `chcp 65001` 也可，但舊版 Windows cmd 在 65001 下有批次檔行為異常、字型顯示不出等已知問題，CP950 對繁中玩家最穩。

```python
open(path, 'w', encoding='cp950', newline='\r\n').write("""@echo off
chcp 950 >nul
cd /d "%~dp0"
scummvm.exe --extrapath="%~dp0cht-data" --language=tw
""")
```

CP950 打不出的字(罕用字、簡體字、日文假名)會直接寫檔失敗，逼你在打包階段發現用字問題。

## `.txt` 存 UTF-8 with BOM

`encoding='utf-8-sig'`。Windows 10+ 記事本、VSCode 靠 BOM 辨識，跨語系安全。無 BOM 的 UTF-8，舊版記事本當 ANSI 解讀，中文全亂。CP950 在非繁中語系 Windows 會亂碼，不選。

## 換行一律 CRLF

`newline='\r\n'`。`.bat` 用 LF-only 遇 `goto`/label 會有難查的差異，`.txt` 用 LF-only 在舊記事本擠成一行。

## tar.gz 沒有這個問題

macOS/Linux 的 `.tar.gz` 檔名欄位就是 bytes，沒有宣告編碼，解開原樣還原。macOS 全系統 UTF-8，Finder 直接顯示正確。macOS 包的「啟動.command」「修復-macOS.command」這類中文檔名是安全的，問題出在 zip 格式。

## [雷] 不要「先 cat 再轉檔」兩段式寫檔

`cat > out.txt.tmp <<'TXT'` 之後再用 python 轉 `utf-8-sig`：中間步驟靜默失敗時，`ls` 看得到檔、大小正常，只有拿到 Windows 開才發現編碼錯(實際踩過 BOM 沒寫進去)。

一次寫對：在容器 `ghcr.io/astral-sh/uv:python3.12-bookworm-slim` 內，以 quoted heredoc 餵 `python3 - README-CHT.txt`，shell 不介入內容，python 內 `open(sys.argv[1], 'w', encoding='utf-8-sig', newline='\r\n').write('''...''')`。docker 旗標見 `~/.claude/rules/user-rules.md` 的開發環境一節。

## 收尾檢查(每次打包都跑)

驗編碼不能只看檔案在不在。這類問題的特徵是檔案都在、大小正常，壞的是位元組。

- zip 內無非 ASCII 檔名；不得已有時 `flag_bits & 0x800` 為真。公開版與含遊戲資料的本機完整版都驗。
- `.bat`：`z.read('PLAY-XXX.bat').decode('cp950')` 不丟例外。
- `.txt`：`z.read('README-CHT.txt')[:3] == b'\xef\xbb\xbf'`。
- 兩者 `raw.count(b'\r\n') == raw.count(b'\n')`(無 LF-only 行)。

## 相關

- 交付政策(patch 包不含遊戲資源、Release 資產檔名只能 ASCII)見各專案 `CLAUDE.md` 的打包章節。
- macOS `.app`/`.dmg`、universal binary、Gatekeeper：kb `mac-app-cross-pack`。
- Big5 用字(打不出的字會讓整則譯文被丟棄)：kb `eten-bitmap-font`。
