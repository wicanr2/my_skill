#!/usr/bin/env bash
# 在容器內跑 chrome-headless。目前目錄掛成 /w（可寫），輸入輸出都用 /w/... 路徑。
# 例：chrome-headless.sh --window-size=800,600 --screenshot=/w/a.png file:///w/a.html
#     chrome-headless.sh --no-pdf-header-footer --print-to-pdf=/w/a.pdf file:///w/a.html
set -euo pipefail
IMAGE=${CHROME_IMAGE:-mcr.microsoft.com/playwright:v1.56.1-noble}
BIN=${CHROME_BIN:-/ms-playwright/chromium_headless_shell-1194/chrome-linux/headless_shell}
test -d /usr/share/fonts || { echo "找不到 /usr/share/fonts，中文會缺字" >&2; exit 1; }
exec timeout "${CHROME_TIMEOUT:-120}" docker run --rm --network none \
  --memory 2g --cpus 2 --pids-limit 256 --log-opt max-size=10m --log-opt max-file=3 \
  -u "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$PWD":/w -v /usr/share/fonts:/usr/share/fonts:ro -w /w \
  "$IMAGE" "$BIN" --no-sandbox --disable-gpu --hide-scrollbars "$@"
