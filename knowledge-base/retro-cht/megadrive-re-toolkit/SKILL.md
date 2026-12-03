---
name: megadrive-re-toolkit
description: Mega Drive／Genesis ROM 做一次完整音樂逆向的步驟：從 Z80 溝通點推到曲目、選曲分派、呼叫端與場景，並以動態追蹤升級成已證實。觸發：「這片 ROM 怎麼播音樂」「哪一首是城鎮音樂」「音樂配哪個場景」「逐首擷取配樂」「字串錨點能不能當證據」。
---

# Mega Drive 音樂逆向流程

來源：MM2（《Might and Magic II》Mega Drive 版，EA，1991）。完整案例在 `~/cht/mm2/docs/research/md-music-scenes.md`。

## [HARD] 音樂與場景的對照用反組譯推，不用人耳

「聽起來像城鎮」不能重跑，換一個人就換一個答案。要的是程式在什麼情況下播這一首。推不出來就寫「未定」並說明卡在哪，不用聽的補上再標成結論。

## 推導鏈

	1. 找 Z80 溝通點      掃 $A11100（BUSREQ）
	2. 找命令介面        movea.l #$A00000,aN 之後的 d(aN) 寫入
	3. 找播放入口        寫命令之前那支上傳資料、設指標的函式
	4. 找曲目集合        用資料的自我描述結構掃全 ROM
	5. 找選曲分派        誰寫「要播哪一首」的 RAM 變數
	6. 找呼叫端與 case   直接呼叫與 thunk 呼叫
	7. 給場景語意        呼叫端所屬函式，加附近的字串錨點
	8. 動態驗證          走到那個畫面，記 case、呼叫端、截圖
	9. 逐首擷取          GDB stub 指定曲目，ROM 不改

1 到 6 的機制與掃描判準見 `knowledge-base/retro/megadrive-architecture-re.md`，8 見 `knowledge-base/retro/megadrive-blastem-dynamic-debug.md`，9 見 `knowledge-base/retro/megadrive-vgm-music-extraction.md`。

## 步驟 4：結構條件優先於指標表

條件見 architecture §3(d)。指標表可能不存在：MM2 掃出 18 首，其中兩首（`0x0BAE7C`、`0x0B60CC`）全 ROM 沒有呼叫端。

## 步驟 6：[HARD] 呼叫端連 thunk 一起掃

MM2 的選曲 `sub_B620` 有 39 個呼叫端：11 個直接，28 個走 thunk（位移 558，`4E AD 02 2E`）。只掃直接呼叫會得到「21 個 case 只有 7 個被用到」。

- 先在 thunk 表找目標函式的位移，再掃 `4E AD <位移>`。
- 參數壓在堆疊上（`moveq #N,d0; move.l d0,-(sp)`），入口的 `d0` 只是碰巧等於 case。

## 步驟 7：字串錨點是強推論

編譯器把字串排在使用它的程式碼附近，所以呼叫端附近的句子可以當錨點。

- 先掃精確引用：絕對指標（`2F3C`／`4879`／`207C` 後接位址）、PC 相對（`4?FA` lea、`487A` pea）。落空才看鄰近。MM2 兩種都幾乎零命中，文字走索引表。
- 判準是整批一致：戰鬥字串聚在戰鬥 case、設施字串聚在設施 case。單一一筆可能只是排在附近。
- 同一組詞可能有兩份。MM2 的 `goes down!` 隊員版（`0x1CB0D`，前面有空格）與怪物版（`0x1D587`）相隔很遠，靜態錨點把 case 6、8 的語意標反，跑起來才分得出來：case 6 是隊員死亡，case 8 是擊倒敵人。
- 「某個字串附近沒有呼叫端」推不出「這個場景不會發生 X」。MM2 的旅店有自己的曲子（case 11）。
- 跨平台印證可以升級：MM2 的地圖編號區間與 DOS 版吻合，是兩份獨立資料。

## 步驟 8：升級成已證實

在分派函式下中斷點，把遊戲走到那個畫面，記 case 與回傳位址，配截圖。不必解出文字索引表。

戰鬥結算要正反兩個方向各跑一次。MM2 用同一場遭遇（六隻 `Fool`），打贏時 case 6 命中 0 次、case 8 命中 6 次，打輸時 case 6 命中 4 次、case 8 命中 3 次。

## 腳本（mm2 專案）

	tools/ida_funcs.idc        匯出全部函式邊界
	tools/ida_context.idc      某位址屬於哪支函式、誰呼叫它
	tools/md_music_scenes.py   呼叫端、case、曲目、字串錨點整條推導
	tools/md_music_dump.sh     逐首擷取（GDB stub、VGM、轉 WAV）
	tools/md_trace.sh          下中斷點、真實時間按鍵腳本、截圖
	tools/md_town_route.py     從地圖檔的牆位元 BFS 算走法
	docker/blastem/            固定版 BlastEm 與 libvgm 的擷取環境

通用工具與方法論在 `~/megadrive-debugger`（`github.com/wicanr2/megadrive-debugger`，含給 AI agent 的角色定義）。
