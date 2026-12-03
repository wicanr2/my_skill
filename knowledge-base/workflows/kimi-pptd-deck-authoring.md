---
name: kimi-pptd-deck-authoring
description: 用 open-kimi-ppt 的 PPTD 格式做簡報，以及瀏覽器匯出管線失效時改用 python-pptx 自行產 pptx 的替代路徑。觸發：「用 kimi ppt 做簡報」「PPTD」「.pptd / .page」「pptd 轉 pptx」「export_pptx.py 失敗」「deckStatus === ready 逾時」「timed out waiting for download」「匯出對話框沒就緒 / 找不到下载按鈕」「PPT 產不出來」，或任何要交付 .pptx 而 open-kimi-ppt 匯出卡住的情況。
---

# 用 PPTD 做簡報，以及匯出失敗時怎麼辦

## 格式與管線分開

- PPTD 是格式：本機 YAML，一個 `.pptd` 主檔加多個 `.page`，可版控、可 diff、可程式產生。
- Kimi 的匯出是管線：把 PPTD 餵進遠端公開編輯器，用瀏覽器端的 OOXML writer 產檔，不可靠。
- 兩者可拆開：PPTD 寫內容，python-pptx 產 `.pptx`。

## 三條輸出路徑

| 路徑 | 依賴 | 實測 |
|---|---|---|
| `scripts/export_pptx.py` | 遠端編輯器 + agent-browser + Chrome | 三個階段都會失敗（見下） |
| `scripts/export_images.py` | 同上 | 可用，偶爾逾時，重跑即可 |
| 自寫 python-pptx 轉換器 | 只有本機 docker | 確定性，無遠端依賴 |

## 匯出失敗的三個階段

```
① wait --fn document.documentElement.dataset.deckStatus === "ready"
   ✗ Wait timed out after 60000ms          → deck 根本沒載進編輯器

② [open-kimi-ppt] generating PPTX in the browser
   download capture reported a timeout      → 載進去了，但產檔/下載沒完成
   timed out waiting for download; observed files:
     .../payload.json  .../export_host.html  → 下載目錄空的

③ export dialog did not become ready        → 匯出對話框找不到「下载」按鈕，
                                               snapshot 只有幾個無名稱 button
```

三個階段隨機出現，容易誤以為偶發而一直重試。

### [HARD] 下結論前先做正對照

不憑失敗訊息判斷是自己的簡報有問題。用 skill 自帶範例跑一次：

```bash
cp -r <skill>/example/yu7-ppt /tmp/ctrl && rm -f /tmp/ctrl/yu7.pptx
cd /tmp/ctrl && python3 <skill>/scripts/export_pptx.py yu7.pptd --output ctrl.pptx
```

範例在完全相同階段失敗，就是環境或上游問題。正對照本身可能只跑到階段 ①（偶發），要重試到它走過 ① 才算數。

已排除的假設：

- 不是 CJK 字型內嵌太慢，`--no-embed-fonts` 一樣失敗。
- 不是簡報太大，自帶範例（8 張圖 / 7.6 MB）也失敗。

## 替代路徑：python-pptx

確定性、全程本機。第一步要連網裝套件，第二步不用。`linuxserver/libreoffice:latest` 未鎖版，換機器時先記下 `docker image inspect` 的 digest。

```bash
# ① PPTD → PPTX
timeout 600 docker run --rm --memory 2g --cpus 2 --pids-limit 256 --log-opt max-size=10m --log-opt max-file=3 \
  -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$(pwd)":/work -w /work \
  ghcr.io/astral-sh/uv:python3.12-bookworm-slim \
  uv run --no-project --with python-pptx --with pyyaml python pptd_to_pptx.py deck.pptd deck.pptx

# ② PPTX → PDF（指定 UserInstallation 才能以非 root 執行）
timeout 600 docker run --rm --network none --memory 2g --cpus 2 --pids-limit 256 --log-opt max-size=10m --log-opt max-file=3 \
  -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$(pwd)":/work -w /work \
  --entrypoint libreoffice linuxserver/libreoffice:latest \
  -env:UserInstallation=file:///tmp/lo --headless --convert-to pdf deck.pptx
```

轉換器：`knowledge-base/workflows/kimi-pptd-to-pptx.py`。涵蓋 text（含富文字）、shape、line（含箭頭虛線）、table，不含 image 與 chart。

### 座標

PPTD 規格 1px = 1pt，原點左上。`960×540` 正好是 16:9（13.333×7.5 in），直接 `Pt(x)`，不需比例換算。

```python
prs.slide_width  = Pt(960)
prs.slide_height = Pt(540)
slide = prs.slides.add_slide(prs.slide_layouts[6])   # 6 = 空白版面
```

### [HARD] python-pptx 沒有 API、必須自己寫 XML 的五件事

1. 東亞字型：`font.name` 只設 latin，中文掉回預設字型。要自己加 `a:ea`：

   ```python
   rPr = run._r.get_or_add_rPr()
   for tag in ("a:ea", "a:cs"):
       el = rPr.find(qn(tag))
       if el is None:
           el = rPr.makeelement(qn(tag), {}); rPr.append(el)
       el.set("typeface", "Microsoft JhengHei")
   ```

2. 表格逐邊框線：`cell` 沒有 border API。寫 `a:lnT/lnR/lnB/lnL`，必須 insert 到 `tcPr` 開頭（OOXML 順序要求）。不要的邊明確填 `a:noFill`，否則沿用預設樣式。
3. 關掉預設表格樣式：python-pptx 加的表格帶首列強調與斑馬紋。畫線前把 `tblPr` 的 `firstRow/bandRow/lastRow/firstCol/lastCol/bandCol` 全設 `"0"`，並移除 `a:tableStyleId`。
4. 切換動畫位置：`<p:transition>` 必須是 `<p:sld>` 的直接子元素，排在 `cSld` / `clrMapOvr` 之後（CT_Slide 順序）。塞進 `cSld` 裡 Office 會直接忽略，而 `grep '<p:fade>'` 驗不出差別。驗收看子元素順序，字串搜得到不代表位置正確。
5. 連接線箭頭與字距：箭頭在 `line._get_or_add_ln()` 上加 `<a:tailEnd type="stealth"/>`。字距用 `rPr` 的 `spc` 屬性，單位 1/100 pt。

折線：PPTD 的 `line` 用 `viewBox` + `points`，可為折線。拆成多段直線連接器畫，箭頭只加在最後一段，比造自由形狀幾何簡單，PowerPoint 相容性也最好。

## 四個會安靜出錯的坑

1. 圖檔不放進 PPTD 專案目錄。匯出器把專案底下所有 jpg/jpeg/png/gif/svg 當簡報資源打包成 data URL。例：留著 `.qa-images/` 時 log 出現 `prepared 15 local image resource(s), 3008411 bytes`，而簡報一張圖都沒有。看到這行就核對數字對不對得上真正用到的圖。QA 圖算到 `/tmp` 或別處。
2. 遠端 chart 渲染會整張消失：同一份 PPTD 連續匯出兩次，第二次長條圖變空白，`.page` 裡元素好好的。需要圖表就用原生 `shape` 畫長條（一條基線加幾個 `rect` 加直接標值），確定性，也能去掉預設圖表的框線、圖例、格線（技術類簡報風格指南要求移除）。
3. 字型替代撐寬版面：PPTX 裡的字型名在對方機器不一定存在（LibreOffice 容器沒有微軟正黑體），替代字型通常更寬。標題不排到剛好填滿版心，留餘裕。中文 `Microsoft JhengHei`、西文 `Arial` 相對安全（交付對象多為 Windows）。
4. `.page` 是產物，不手改。用產生器把內容與版面常數寫成程式，改產生器再重跑。手改下次重跑就被蓋掉，diff 也沒意義。

## 驗證（三層都要）

結構驗證對內容溢出完全無感：例如三段文字換行後需約 90pt，框只有 76pt，文字往下畫蓋掉頁尾，結構驗證仍是 0 錯 0 警。bounds 檢查看的是框，看不到內容。

1. 結構驗證（本機沒有官方 checker，自己寫）：必填欄位、`bounds` 在頁內、`$` 主題引用解得開、`elementId` 唯一、表格 `columnWidths`/`rowHeights` 加總為 1、合併儲存格後每列填滿、chart 的 `cols` 唯一且 `rows` 長度相符。
2. 內容溢出估算（少跑幾輪 render）：依字寬估換行數，CJK 字約 1 個字身，西文與數字約 0.55，再比對框高。判讀分兩級，否則無害超框會被當雜訊關掉：
   - 投影底部越過頁尾帶（如 960×540 的 500px）：會被看見，要修。
   - 只超出框高但沒撞到任何元素：可忽略。
3. 視覺驗證（前兩層抓不到的缺陷全在這一關）：

   ```bash
   pdftoppm -r 110 -jpeg deck.pdf preview        # 再把 preview-*.jpg 拼成總覽
   ```

   逐頁看：文字有無溢出文字框、元素有無出界、有無被上層遮擋、對比夠不夠、排版是否一致。

`export_images.py` 也能算圖，但算的是編輯器的渲染。最終交付是 python-pptx 產的檔，要驗的是那個檔轉出的 PDF。

## PPTD 格式速查

```yaml
# deck.pptd
version: v2
size: [960, 540]
theme:
  colors: {ink: "#1A1A17", accent: "#B4472B"}      # 引用寫 "$ink"
  textStyles:
    h1: {fontSize: 27, color: "$ink", bold: true}   # 引用寫 style: "$h1"
  tableStyles:
    cmp: {cellStyle: {...}, firstRowStyle: {...}}   # 引用寫 style: "$cmp"
pages: [pages/01_cover.page]
```

```yaml
# pages/01_cover.page
elements:                       # 陣列順序 = 圖層，越後面越上層
  - elementId: t1               # 同頁內唯一
    elementType: text           # text|shape|line|image|icon|table|chart
    bounds: [x, y, w, h]        # px，原點左上
    content:
      style: "$h1"
      align: [left, top]        # [水平, 垂直]
      wrap: false               # 單行文字建議明確設 false
      text: |
        <p>富文字：<strong>粗</strong>、<span style="color:$accent">上色</span></p>
```

- `shape` 不支援內嵌文字，要另外疊文字框。
- `line` 的 `viewBox` 比例要等於 `bounds` 比例，否則線被拉伸。
- 表格 `columnWidths` / `rowHeights` 是比例不是 px，各自加總必須為 1。
- 合併儲存格：被覆蓋的位置直接從 `rows` 陣列省略，不放 `null`。

## 手動匯出的後路

真的需要官方 writer：`npx open-kimi-ppt-skills serve`，開 `http://127.0.0.1:55173/` 授權整個 PPTD 專案目錄，在自己的瀏覽器手動匯出。需 Chromium 系瀏覽器才有寫入權限（資料夾上傳的退路是唯讀）。
