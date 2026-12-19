#!/usr/bin/env bash
# 安装工具链（macOS / Homebrew）。会改动系统：确认后再跑。
set -uo pipefail

if ! command -v brew >/dev/null 2>&1; then
  echo "未检测到 Homebrew：https://brew.sh"
  exit 1
fi

echo "== 1/3 Homebrew 基础工具 =="
brew install nmap yq jq ffuf sqlmap dalfox || true

echo "== 2/3 ProjectDiscovery 工具（pdtm）=="
if ! command -v pdtm >/dev/null 2>&1; then
  brew install pdtm || brew install projectdiscovery/tap/pdtm || true
fi
if command -v pdtm >/dev/null 2>&1; then
  pdtm -install subfinder,httpx,katana,nuclei || true
  # 避免与 Python 版 httpx 冲突：建 pd-httpx 包装
  mkdir -p "$HOME/.local/bin"
  echo "#!/usr/bin/env bash" > "$HOME/.local/bin/pd-httpx"
  echo "exec \"$HOME/.pdtm/go/bin/httpx\" \"$@\"" >> "$HOME/.local/bin/pd-httpx"
  chmod +x "$HOME/.local/bin/pd-httpx"
  echo "PD httpx 包装：$HOME/.local/bin/pd-httpx"
fi

echo "== 3/3 nuclei 模板 =="
if command -v nuclei >/dev/null 2>&1; then
  nuclei -update-templates || true
fi

echo ""
echo "完成。跑 scripts/env-check.sh 复验。"
echo "可选（需单独确认）：brew install --cask burp-suite   # 手工抓包与重放"
