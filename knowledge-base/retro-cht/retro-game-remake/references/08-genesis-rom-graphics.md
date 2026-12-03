# Genesis / Mega Drive ROM 圖形抽取 (tile / sprite / palette)

格式速查與實戰工具。實證來源：King's Bounty (Genesis，以下稱 KB) 中文化專案（openkb MD 模組，troop/villain palette 修正）。

外部教學（已驗證可用）：
- Tiles & sprites: https://huguesjohnson.com/programming/genesis/tiles-sprites/
- Palettes: https://huguesjohnson.com/programming/genesis/palettes/
- PNG↔tile 工具: https://github.com/yuv422/png2tile（SMS/GG/MD，PNG→tile 為主，抽取用不到）

## 1. Tile 格式（背景 tile 與 sprite cell 共用）

- 8×8 像素、4bpp、每 tile 32 bytes。
- 每 byte 2 像素，高 nibble = 左像素，低 nibble = 右像素。
- 列順序由上而下，每列 4 bytes。
- index 0 慣例為透明色（colorkey）。
- 像素 (x, y) 的 index：`rom[off + y*4 + x/2]`，x 為偶數取 `>>4`，奇數取 `&0xF`。

## 2. Sprite 組成（多 tile 大圖）：column-major

- 一個 sprite = W×H 個 8×8 cell。VDP 的 sprite pattern 是 column-major：先一整欄由上到下，再下一欄，不是 row-major。重製引擎要照 column-major 重組，否則大圖打散。openkb `md-rom.c` 的 `for col(6) for row(4)` 即正確寫法（troop = 48×32 = 6×4 cell）。
- Sprite Attribute Table（SAT）每筆 8 bytes：`+0 word Y` / `+2 byte size(hhvv)` / `+3 byte link` / `+4 word pccvh nnn...（priority/palette/flip/pattern）` / `+6 word X`。pattern 的 bit 13-14 = palette index（共 4 個 palette）。
- 背景 tile（地圖 tileset 等）通常是連續 8×8 cell，依引擎排版而定，不一定 column-major。

## 3. Palette (CRAM)

- 4 個 palette × 16 色 = 最多 64 色同屏，每色一個 16-bit word。
- 硬體位元配置（BGR、每通道 3-bit）：`0000 BBB0 GGG0 RRR0`。R = `(w >> 1) & 7`，G = `(w >> 5) & 7`，B = `(w >> 9) & 7`。
- bit 0/4/8 與高 nibble 恆為 0，找 palette 的特徵是 `(w & 0xF111) == 0`。在 ROM 掃連續 ≥16 個合法色字，且非全 0、至少數種非零。
- 轉 RGB888 用查表 `0 49 87 119 146 174 206 255`，八階不是線性。線性 ×36 看起來正常，但 MM2 與 BlastEm 原生截圖逐像素比只有 24.4% 相符，查表是 98.3%，其餘 1.7% 是另一個平面的火把（`~/cht/mm2` commit `8ff48f0`，2026-08-16）。

## 4. 在 ROM 定位圖形（最花時間的一步）

有些圖未壓縮（KB 的 troop/villain 是 raw 4bpp），可用算繪掃描找。也可能是 LZSS（KB 地形、MM2 的 334 個區塊），掃不到就看 §7、§8。

- 灰階掃結構（palette 無關）：把 ROM 區段當連續 8×8 tile，index→灰（`index*17`），輸出 PNG sheet。程式碼 = 雜點，graphics = 有組織的形狀或條紋。
- 找到候選區後換彩色（套候選 palette）確認是不是要的圖。
- 空白區 = 全 index 0，PNG 只有 1-2 色（`identify` 顯示 `2c`），跳過。
- 已知一個 sprite 的 offset 後，同類資源常等距排列（見 §6 troop 間距）。
- 彩色掃描工具（`romcol rom start_hex num_tiles tiles_per_row pal_hex` → PPM）用 docker 內 gcc 自己編，邏輯就是 §1 解碼加 §3 查表上色。`convert sheet.ppm -filter point -resize 400% out.png` 放大看（nearest 保持像素銳利）。
- `convert +append` 多張小圖常退化成灰階，改輸出單張大 sheet 直接 Read。
- headless docker 用 `convert ppm→png` 加 Read 看圖，不開 GUI viewer（rule 35）。

## 5. 踩雷

- 每類資源可能各自 palette，一個 palette 不一定全 troop 都對。先用一個改善，再逐類找專屬 palette。
- offset 定位是主要成本，格式 30 分鐘搞定，定位每種資源各要視覺迭代。
- sprite 與背景 tile 的排法、壓縮資料的處理見 §2、§7。

## 6. KB Genesis 已知 offset

| 資源 | offset | 備註 |
|---|---|---|
| troop sprite | `0x668EC` | 48×32 (6×4 cell)，每隻 4 frame，間距 `0xC00`（768×4），未壓縮。直接定址 `0x668EC + type*0x300*4` |
| villain 臉 | `0x4B04C` | 同 troop 結構，未壓縮 |
| cursor | `~0x62D6C` | openkb 註記 |
| 世界地圖 cell 資料 | `0x1AA8E` | 4 大陸 × 64×64 cell-type byte（非圖形，值 0..145，引擎 `&0x7F`→0..71） |
| sprite palette | `0x25698` | troop/villain 用，9-bit BGR |
| LZSS 解壓器 | `0x18B0C` | jumptable `$c(a5)`，Okumura LZSS |
| 地形 tile pattern | `0x30E82` | LZSS 壓縮 |
| 地形 cell template | `0x19666` | 每 cell-type 60 bytes |
| 地形 palette | `0x256B8` | 4 line × 16 色 |

地形四項的格式與組法見 §8。

## 7. 反組譯找未知資源（靜態掃描找不到，可能壓縮）

工具：capstone M68K，`Cs(CS_ARCH_M68K, CS_MODE_BIG_ENDIAN|CS_MODE_M68K_000)`，`md.disasm(rom[start:end], start)`。

反查資源 offset：
1. 搜 ROM 內對已知資料位址的 32-bit big-endian 引用（例如 map data），找到讀它的碼。
2. 找 a5 跳表基底：搜全 ROM `movea.l #imm,a5`（opcode `2A7C`）、`lea abs,a5`（`4BF9`）。a5 判定、thunk 與 a5 相對 RAM 變數的機制見 `knowledge-base/retro/megadrive-architecture-re.md` §3。KB 的遊戲 a5 = `0x312`。
3. 陷阱：開機處 `lea $xx(pc),a5` 設的是 Sega 標準初始化表（VDP 暫存器值），不是遊戲跳表。遊戲 a5 在 main init 另設。
4. sprite/graphics 直接定址：`base + index*size`，DMA 進 VRAM（未壓縮）。

KB RE 結果：
- a5+0x96（`0x3A8`）→ `0x18F2A` = memcpy，地圖資料只是被 memcpy 到 RAM（-0x66c0(a5)），不在此處碰 tileset。
- 靜態掃找不到乾淨圖形時，先檢查壓縮與解壓器資料流（`jsr` 進 helper 後 ROM src→RAM），不要先無界暴力掃 base。

## 8. KB Genesis 地形 tileset 完整解碼（LZSS）

靜態掃不到地形圖形 = 自製 Okumura LZSS 壓縮。解壓器 ROM `0x18B0C`（jumptable `$c(a5)`）。

LZSS 參數（逐指令逆自 `0x18B0C`-`0x18BD8`）：
- ring buffer 4096 bytes，初值填 `0x20`，起始寫入位 `r = 0xFEE`。
- src header 8 bytes，`out_size` = header offset+4 的 big-endian long，壓縮流從 `src+8` 起。
- flag byte 用 `>>1` 由 LSB 取 8 個 bit，每 8 bit 重載一個 flag byte（`flags = byte | 0xFF00`）。
- flag bit=1 → literal（1 byte 直出並寫 ring）。
- flag bit=0 → match，讀 2 bytes `b1,b2`：offset = `b1 | ((b2 & 0xF0) << 4)`（12-bit），length = `(b2 & 0xF) + 3`。
- length 的 off-by-one 是關鍵：ASM `cmp d5,d4; bge` 迴圈是 `d5=0..d4` 共 d4+1 次。算成 +2 會每個 match 少拷 1 byte，後續全錯成雜訊。

地形 render pipeline：
1. `pattern = lzss(rom, 0x30E82)[2:]` → 638 個 8×8 Genesis 4bpp chunky tile（skip 2-byte header）。
2. cell template `@ 0x19666`：每 cell-type 60 bytes = 6×5 = 30 個 VDP nametable word（一個 cell = 48×40 px metatile）。bit0-10 = tile index（`&0x7FF`），bit11 = hflip，bit13-14 = palette line，bit15 = priority。
3. map 見 §6（`0x1AA8E`，引擎 `&0x7F` → 0..71）。
4. palette `@ 0x256B8`：4 line × 16 色（9-bit BGR，色階查 §3 的表）。
5. 組 cell：對 30 個 word 取 `pattern[idx]` 8×8 tile，套 hflip 與 palette line，鋪成 48×40。index 0 = 透明，露出底層 plane B 海色，不畫成黑。

驗證：解出來「當 4bpp 看仍像雜訊」時，依序檢查：
- (a) LZSS length off-by-one。
- (b) 是 nametable 不是 pattern：word array 高 byte 多為 0/0x40/0x60 → nametable，有連續同 nibble 純色塊 → pattern。
- (c) palette index 0 是否壓掉內容（改成醒目色重看）。
- (d) chunky vs planar：chunky 對則單 tile grid 乾淨，planar 會每隔一欄出條紋。

落地（openkb `src/lib/md-rom.c`）：`md_lzss_decompress`、快取 `md_terrain_pattern`（解一次）、`md_build_cell`（template 組 metatile）、`GR_TILE`（sub_id=cell-type）／`GR_TILESET`（KB_LoadTileset_TILES）。引擎 map `&0x7F`→0..71 對齊 72-tile 模型，零越界。

引擎 tile rect（free ui.ini `[tile]`=48×34）與 Genesis cell（48×40）差 6px。要對齊需把 ui.ini 改 48×40，否則底 6px 被裁（地形仍可辨識）。
