# 計畫書 markdown → docx pipeline（含架構圖嵌入）

規避 LibreOffice 對 SVG 內嵌的 IO abort。

## 前置
- 章節檔在 `$DIR/plan/`，架構圖 `$DIR/architecture.svg`。
- 工具：`chrome-headless`（SVG→PNG）、`linuxserver/libreoffice`、uv image `ghcr.io/astral-sh/uv:python3.12-bookworm-slim`（下文 `$IMG`）。
- docker 一律帶 UID/GID、資源上限與逾時，下文以 `dr` 包裝：

```bash
dr() { timeout 600 docker run --rm --memory 2g --cpus 2 --pids-limit 256 --log-opt max-size=10m --log-opt max-file=3 \
  -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$(pwd)":/work -w /work "$@"; }
```

## 步驟

### 1. 合併章節為單檔（修正圖路徑）
```bash
cd $DIR
{
  echo "# 計畫書標題"; echo
  echo "| 版本 | vX | 日期 | YYYY-MM-DD |"; echo "|---|---|---|---|"; echo
  for f in 00-executive-summary 00-introduction 01-related-work 02-proposed-approach \
           03-implementation 04-discussion 05-schedule 06-conclusion references terminology; do
    cat "plan/$f.md"; echo; echo
  done
} | sed 's#\.\./architecture\.svg#architecture.svg#g' > plan-final.md
```

### 2. 架構圖 SVG → PNG（chrome-headless，2x 解析）
```bash
knowledge-base/workflows/chrome-headless.sh --screenshot=/w/architecture.png \
  --window-size=1100,560 --force-device-scale-factor=2 \
  --default-background-color=FFFFFFFF file:///w/architecture.svg
```

### 3. markdown → HTML
`build_html.py` 讀 `plan-final.md`，套 CSS，extensions 用 `tables/fenced_code/sane_lists/attr_list`，寫 `AI-...-Plan.html`；img 用 `<img src="architecture.svg">` 給瀏覽。
```bash
dr $IMG uv run --no-project --with markdown python build_html.py
```

### 4. HTML → docx（LibreOffice，先 strip img）
SVG 內嵌會 `IO abort Code:27`，先移除 `<img>` 再轉。
```bash
sed 's#<img[^>]*>##g' AI-...-Plan.html > _nofig.html
dr --network none --entrypoint libreoffice linuxserver/libreoffice:latest \
  -env:UserInstallation=file:///tmp/lo --headless --infilter="HTML (StarWriter)" \
  --convert-to 'docx:MS Word 2007 XML' --outdir /work _nofig.html
mv -f _nofig.docx AI-...-Plan.docx && rm -f _nofig.html
```
用 `HTML (StarWriter)` infilter 才會對應 Word 標準 Heading 樣式（可自動生成目錄），預設 Writer/Web 模式排版較陽春。每次用新的容器與 UserInstallation。

### 5. python-docx 插架構圖 PNG
`insert_fig.py`：找含「圖 1」且「系統架構」的段落，在其前 `insert_paragraph_before()` + `add_picture(PNG, width=Inches(6.4))`，置中，save。
```bash
dr $IMG uv run --no-project --with python-docx python insert_fig.py
```

### 6. 驗證
```bash
unzip -p AI-...-Plan.docx word/document.xml | grep -o 'w:val="Heading1"' | wc -l   # 章數
unzip -l AI-...-Plan.docx | grep word/media                                        # 應有 image1.png
unzip -p AI-...-Plan.docx word/document.xml | grep -o '<w:tbl>' | wc -l            # 表格數
```

## 常見坑
- docx 沒圖（`word/media` 空）：LibreOffice 的 HTML filter 不嵌入外部 `<img>`，要走步驟 5 用 python-docx 補插。
- png 太大撐爆版面：`insert_fig.py` 用 `Inches(6.0~6.4)` 控寬。
- 中文字型：HTML CSS 指定 `Noto Sans CJK TC`，SVG `font-family` 同。
