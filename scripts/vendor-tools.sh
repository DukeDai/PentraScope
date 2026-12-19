#!/usr/bin/env bash
# 备选安装路径：不装进系统，直接把工具链下到工作区 tools/bin。
# 适用：沙箱禁止写 /opt/homebrew，或不想改动系统。
# 用法：bash scripts/vendor-tools.sh   （之后脚本自动优先用 tools/bin）
# 特性：直连失败自动切镜像；断点续传；已完好文件跳过。
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
mkdir -p tools/dl tools/bin

ARCH="$(uname -m)"
case "$ARCH" in
  arm64) PD_ARCH="macOS_arm64"; FFUF_ARCH="macOS_arm64"; DALFOX_ARCH="macos-aarch64" ;;
  x86_64) PD_ARCH="macOS_amd64"; FFUF_ARCH="macOS_amd64"; DALFOX_ARCH="macos-x86_64" ;;
  *) echo "未知架构：$ARCH"; exit 1 ;;
esac

MIRROR="https://gh-proxy.com/"

ok_zip() { [ -f "$1" ] && unzip -tq "$1" >/dev/null 2>&1; }
ok_tgz() { [ -f "$1" ] && tar -tzf "$1" >/dev/null 2>&1; }

dl() {
  url="$1"; out="$2"; kind="$3"
  dest="tools/dl/$out"
  if [ "$kind" = "zip" ] && ok_zip "$dest"; then echo "  已完好 $out"; return 0; fi
  if [ "$kind" = "tgz" ] && ok_tgz "$dest"; then echo "  已完好 $out"; return 0; fi
  echo "  下载 $out"
  for base in "" "$MIRROR"; do
    for attempt in 1 2 3; do
      if curl -sSL -C - --connect-timeout 20 --max-time 900 --retry 3 --retry-delay 5 -o "$dest" "$base$url"; then
        if [ "$kind" = "zip" ] && ok_zip "$dest"; then return 0; fi
        if [ "$kind" = "tgz" ] && ok_tgz "$dest"; then return 0; fi
      fi
      echo "    第 $attempt 次失败（${base:-直连}）"
    done
  done
  echo "  下载失败：$out"
  return 1
}

echo "== 1/4 下载 =="
dl "https://github.com/projectdiscovery/nuclei/releases/download/v3.11.1/nuclei_3.11.1_${PD_ARCH}.zip" nuclei.zip zip
dl "https://github.com/projectdiscovery/subfinder/releases/download/v2.17.0/subfinder_2.17.0_${PD_ARCH}.zip" subfinder.zip zip
dl "https://github.com/projectdiscovery/httpx/releases/download/v1.13.1/httpx_1.13.1_${PD_ARCH}.zip" httpx.zip zip
dl "https://github.com/projectdiscovery/katana/releases/download/v1.9.0/katana_1.9.0_${PD_ARCH}.zip" katana.zip zip
dl "https://github.com/ffuf/ffuf/releases/download/v2.3.0/ffuf_2.3.0_${FFUF_ARCH}.tar.gz" ffuf.tar.gz tgz
dl "https://github.com/hahwul/dalfox/releases/download/v3.3.0/dalfox-v3.3.0-${DALFOX_ARCH}.tar.gz" dalfox.tar.gz tgz

echo "== 2/4 解包 =="
for z in nuclei subfinder httpx katana; do
  if ok_zip "tools/dl/$z.zip"; then
    unzip -o -q "tools/dl/$z.zip" -d tools/bin || echo "  解包失败 ${z}"
  else
    echo "  跳过 ${z}（压缩包不完整）"
  fi
done
for t in ffuf dalfox; do
  if ok_tgz "tools/dl/$t.tar.gz"; then
    tar -xzf "tools/dl/$t.tar.gz" -C tools/bin || echo "  解包失败 ${t}"
  else
    echo "  跳过 ${t}（压缩包不完整）"
  fi
done

# dalfox 压缩包内带目录，摊平到 tools/bin
for d in tools/bin/dalfox-*/; do
  if [ -f "$d/dalfox" ]; then cp "$d/dalfox" tools/bin/dalfox || true; fi
done

echo "== 3/4 sqlmap（GitHub 源码包，纯 Python，免安装）=="
if [ -f tools/sqlmap/sqlmap.py ]; then
  echo "  已存在 tools/sqlmap/sqlmap.py"
else
  SQLMAP_URL="https://github.com/sqlmapproject/sqlmap/archive/refs/heads/master.zip"
  curl -sSL --connect-timeout 20 --max-time 600 -o tools/dl/sqlmap.zip "$SQLMAP_URL" \
    || curl -sSL --connect-timeout 20 --max-time 600 -o tools/dl/sqlmap.zip "$MIRROR$SQLMAP_URL" \
    || echo "  sqlmap 下载失败"
  if ok_zip tools/dl/sqlmap.zip; then
    mkdir -p tools/dl/sqlmap-x tools/sqlmap
    unzip -o -q tools/dl/sqlmap.zip -d tools/dl/sqlmap-x || true
    cp -R tools/dl/sqlmap-x/sqlmap-master/. tools/sqlmap/ 2>/dev/null || true
  else
    echo "  sqlmap 压缩包不完整，跳过"
  fi
fi

chmod +x tools/bin/* 2>/dev/null || true

echo "== 4/5 nuclei 模板（走镜像下到工作区）=="
if [ -d tools/nuclei-templates/http ]; then
  echo "  已存在 tools/nuclei-templates"
else
  NT_URL="https://github.com/projectdiscovery/nuclei-templates/archive/refs/heads/main.zip"
  for base in "$MIRROR" ""; do
    for attempt in 1 2 3 4; do
      curl -sSL -C - --connect-timeout 20 --speed-limit 15000 --speed-time 30 --max-time 3000 \
        -o tools/dl/nuclei-templates.zip "$base$NT_URL"
      if ok_zip tools/dl/nuclei-templates.zip; then break 2; fi
      echo "    模板第 $attempt 次失败（${base:-直连}），续传重试"
    done
  done
  if ok_zip tools/dl/nuclei-templates.zip; then
    mkdir -p tools/dl/nt-x tools/nuclei-templates
    unzip -o -q tools/dl/nuclei-templates.zip -d tools/dl/nt-x || true
    cp -R tools/dl/nt-x/nuclei-templates-main/. tools/nuclei-templates/ 2>/dev/null || true
  else
    echo "  模板压缩包不完整，跳过"
  fi
fi

echo "== 5/5 验证 =="
for b in nuclei subfinder httpx katana ffuf dalfox; do
  if [ -x "tools/bin/$b" ]; then
    v="$("tools/bin/$b" -version 2>&1 | head -1)"
    printf "[OK]   %-10s %s\n" "$b" "$v"
  else
    printf "[FAIL] %-10s 缺失\n" "$b"
  fi
done
if [ -f tools/sqlmap/sqlmap.py ]; then
  printf "[OK]   %-10s %s\n" "sqlmap" "$(python3 tools/sqlmap/sqlmap.py --version 2>&1 | head -1)"
else
  printf "[FAIL] %-10s 缺失\n" "sqlmap"
fi

echo ""
echo "nmap 需要系统级安装，二选一："
echo "  1) 你在自己终端跑：brew install nmap"
echo "  2) 用 scripts/portscan.py（纯 Python TCP connect，限速）"
