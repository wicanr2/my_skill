# msdostest：567 款老遊戲的 DOSBox-X 實測設定

DOS 程式要跑原版當 oracle，優先用 dosgolem（`~/cht/dosgolem/`，使用者定案 2026-09-10）。它是無頭、決定性、可當 Go 套件 import 的 DOS 執行器，能逐指令觀測、讀執行時記憶體、攔函式、存還原狀態，這些 DOSBox 給不了，而對拍要的正是這些。

dosgolem 跑不動或行為可疑時，去讀 DOSBox-X 原始碼（`~/cht/DOSBox-X-MCP-Debugger/dosbox-src/`）把 dosgolem 修對，不改回跑 DOSBox。2026-09-10 的例子：`src/dos/dos_memory.cpp` 的 `DOS_AllocateMemory` 明寫「剛好夠就整塊給、不另外切 MCB」，據此定位 `MemTop` 與 `setPSPBlock` 各少算一段，《Dungeon Master》DOS 版因此跑不起來。

本檔是擴充參考，兩個用途仍有效：

1. 設定與素材索引：machine／memsize／cputype 是「這款遊戲要什麼硬體」的實測答案，可當 dosgolem 該模擬到什麼程度的規格。`__DOWNLOAD__` 是合法素材來源。
2. PC-98：342 個 PC-98 設定在別處很難找，dosgolem 目前不涵蓋 PC-98。

## 來源與查法

```
https://github.com/joncampbell123/msdostest
```

DOSBox-X 作者 joncampbell123 維護的 MS-DOS／PC-98 軟體測試庫，567 個遊戲目錄，其中 342 個是 PC-98（目錄名帶 `pc98`）。repo 不含遊戲檔，只有設定與網址。每個目錄：

| 檔案 | 內容 |
|---|---|
| `dosbox.conf` | 實測可跑的設定（machine、memsize、cputype、cycles、autoexec 掛載與開機指令） |
| `__DOWNLOAD__` | 素材的合法下載網址（多半指向 archive.org 的 Neo Kobe 或 dosgamesarchive 收藏） |
| `__PASS__` | 通過測試的時間戳加 DOSBox-X commit hash |
| `__FAIL_STAGING__`／`__NOTES_STAGING__` | 失敗紀錄與備註（有問題的遊戲才有） |

```sh
# 列出全部目錄（日文羅馬字、英文名、開發商名都試一次）
gh api repos/joncampbell123/msdostest/git/trees/HEAD --jq '.tree[].path' > tree.txt
grep -iE 'garyou|hokusho|sangoku' tree.txt

# 取設定
D=<目錄名>
gh api repos/joncampbell123/msdostest/contents/$D/dosbox.conf --jq '.content' | base64 -d
gh api repos/joncampbell123/msdostest/contents/$D/__DOWNLOAD__ --jq '.content' | base64 -d
```

目錄命名：`<遊戲羅馬字名>-<開發商>-<來源收藏>-ia`。開發商欄位可反查公司名，例如《臥竜伝》查到 `garyouden-sangoku-seiha-no-kei-hokusho-neo-kobe-pc98-ia`，確認開發商是 Hokusho（ホクショー）。

## PC-98 設定樣板

```ini
[dosbox]
memsize=8
machine=pc98
pc-98 sound bios=true
cascade interrupt ignore in service=true

[cpu]
core=normal
cputype=486
cycles=20000

[autoexec]
imgmount 2 "遊戲.hdi" -t hdd -fs none
boot -l c
```

1. `machine=pc98` 只有 DOSBox-X 有，原版 DOSBox 與 DOSBox Staging 都不支援。
2. `pc-98 sound bios=true`：沒開的話 FM 音源（YM2203／OPN）多半不出聲。
3. `cascade interrupt ignore in service=true`：PC-98 的 8259 串接行為與 PC/AT 不同，不開會有中斷相關的當機。
4. `imgmount` 掛 `.hdi` 硬碟映像，開機 `boot -l c`。手上是 `.fdi` 磁片就改 `imgmount 0 a.fdi b.fdi … -t floppy` 加 `boot -l a`。遊戲有 `HDINST.EXE` 之類的硬碟安裝程式時，裝成 HD 映像比每次換片省事。

## 即時制老遊戲：固定 cycles

`core=normal` 加固定 `cycles`（不是 `cycles=auto`）才有可重現的執行速度。即時制遊戲沒有這一條就沒有 oracle：同一串按鍵每次跑到的遊戲內時間點不同，截圖對不起來、bug 重現不了。

`cycles=auto` 是預設值，也是可重現性的敵人。js-dos 與各種打包版附的 `dosbox.conf` 幾乎都是 `cycles=auto`，那是給玩家玩的設定，不要沿用。

## headless 容器裡的 DOSBox-X 不因 SIGTERM 結束

遊戲還在跑時送 SIGTERM，DOSBox-X 會彈 `xmessage` 確認框（"You are currently running a program or game. Are you sure to quit anyway now?"）並等一個永遠不會來的答案。`kill "$PID"; wait "$PID"` 就此掛住，容器永遠不退出，即使 `docker run --rm`、擷取工作早已做完。

症狀看起來完全正常：`docker ps` 有一排同名容器、CPU 各 0.1%、輸出檔一張不少，只有數量慢慢累積。查法 `docker top <容器>`，會看到 `xmessage -buttons Yes:1,No:0 …`。

兩道一起做：

```ini
[dosbox]
quit warning=false          ; 不要跳確認框
```

```sh
kill "$PID" 2>/dev/null || true
for _ in $(seq 1 20); do kill -0 "$PID" 2>/dev/null || break; sleep 0.25; done
kill -9 "$PID" 2>/dev/null || true      # 5 秒還在就直接砍
```

通則：在 headless 環境跑任何 GUI 程式，先問它結束前會不會問問題。會問就沒有人按確定。

## 使用紀律

- 設定抄進自己專案的 repo，註明出處與抓取日期，不每次上網查。
- `__PASS__` 的時間戳與 commit hash 代表當時的 DOSBox-X master 可跑。版本差太多仍可能要調，設定是起點不是保證。
- 打包者（js-dos、各種「免安裝版」）附的 `machine=`／`cycles=` 反映打包者的選擇，不代表原版需求。以這個 repo 的設定為準。

## 相關

- `knowledge-base/retro/ida-pro-9.4.md`：反組譯環境。
- `skills/re-retro-cht-rulebook/SKILL.md`：老遊戲中文化／remake 路由。
- `rules/64-re-screenshot-oracle.md`：用實機截圖當 oracle 反推資料位置。
