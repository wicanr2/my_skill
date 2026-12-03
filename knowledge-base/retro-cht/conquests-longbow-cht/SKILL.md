---
name: conquests-longbow-cht
description: >-
  Conquests of the Longbow（羅賓漢傳奇）SCI1 Late 繁中化案例。當任務涉及 Longbow、
  SCI 1.000.510、message 資源、icon bar 或該專案中文化時使用。
---

# Conquests of the Longbow(羅賓漢傳奇)繁中化

方法論基底見 `retro-avg-taiwanese-localization` 與 `scummvm-sci-cht-localization`，本檔只記本專案新增項目。2026-07-18 開工。

## 遊戲檔案指紋

- 版本：Floppy DOS 1.1(King's Quest Collection 1996 收錄版)。
- 引擎：SCI1 Late，interpreter 1.000.510(`SCIDHUV.EXE`)。ScummVM detection id `longbow`。`detection_tables.h` 的 floppy entry 與手邊 zip 逐檔 size 相符。
- 資源：RESOURCE.MAP(6027B)加 RESOURCE.000-005。無 RESOURCE.MSG(非 SCI1.1 分離訊息檔)。
- 有 MT32.DRV(支援 Roland MT-32)。
- 官方他語版：德文版(ADGF_ADDENGLISH)。另有俄文 fan 翻譯版，證明 message 資源可替換。

## SCI1 Late 特徵與未知項

- 文字資源：message(內嵌 RESOURCE.000?，未證實)。
- 介面：icon bar，無 parser。
- pic：bitmap(VGA 256 色)。
- 已知坑：待實測。
- 待補：message 資源格式在 SCI1 Late 是否與 SCI1.1 相同(看 ScummVM `engines/sci/engine/message.cpp` 支援度)。
- 待補：本作有無防拷/手冊問答，決定要不要 kStrCmp hook 或跳門。

## 專案設定

- 工作目錄：`~/scummvm/conquest_of_longbow/workplace`。
- pinned ScummVM commit：`3d408ec3516f7c29314d8ae8fb7916f31c9cd9aa`(沿用 qfg-1)。
- 參考範本：qfg-1(SCI 深水區)、jones_in_the_fast_lane(SCI1 純 VGA，最接近，patches 0001-0005 含 SCI1 detector/config/hi-res/kFormat/button overlay，可大量複用)、kq4(標題疊圖)、space_quest3(crawl 補譯)。
- [HARD] configure 不帶 `--disable-mt32emu`(qfg-1 BUILD.md 是舊例，MT-32 慣例見 `retro-avg-taiwanese-localization`)。複用他專案 binary 前 `grep USE_MT32EMU config.h`，jones 的 binary 是 `#undef`，不可用。
