#!/usr/bin/env bash
# 阶段 1 资产测绘。只读、限速。需 scope.yaml 通过 env-check。
# 兼容 macOS 自带 bash 3.2（不用 mapfile / 关联数组）。
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
if [ -d "$ROOT/tools/bin" ]; then PATH="$ROOT/tools/bin:$PATH"; fi
mkdir -p recon

command -v yq >/dev/null 2>&1 || { echo "缺少 yq，先跑 make install"; exit 1; }
[ -f scope.yaml ] || { echo "缺少 scope.yaml"; exit 1; }
RPS="$(yq -r ".limits.max_rps // 10" scope.yaml)"
RATE=$(( RPS * 20 ))

yq -r ".targets[].host" scope.yaml > recon/.hosts
yq -r ".out_of_scope[]?" scope.yaml > recon/.oos
if [ ! -s recon/.hosts ]; then echo "scope.targets 为空"; exit 1; fi

in_scope() {
  h="$1"
  while IFS= read -r o; do
    [ -n "$o" ] || continue
    case "$h" in *"$o"*) return 1 ;; esac
  done < recon/.oos
  return 0
}

echo "== 1/4 被动子域 =="
: > recon/subdomains.raw
while IFS= read -r h; do
  [ -n "$h" ] || continue
  echo "$h" >> recon/subdomains.raw
  if command -v subfinder >/dev/null 2>&1; then
    subfinder -d "$h" -silent 2>/dev/null >> recon/subdomains.raw || true
  fi
done < recon/.hosts
sort -u recon/subdomains.raw > recon/.sub-sorted
: > recon/subdomains.txt
while IFS= read -r s; do
  [ -n "$s" ] || continue
  if in_scope "$s"; then echo "$s" >> recon/subdomains.txt; fi
done < recon/.sub-sorted
echo "  in-scope 子域：$(wc -l < recon/subdomains.txt | tr -d " ")"

echo "== 2/4 存活与指纹 =="
PDHTTPX=""
if [ -x "$ROOT/tools/bin/httpx" ]; then PDHTTPX="$ROOT/tools/bin/httpx"; fi
if [ -z "$PDHTTPX" ] && command -v pd-httpx >/dev/null 2>&1; then PDHTTPX="$(command -v pd-httpx)"; fi
if [ -z "$PDHTTPX" ] && [ -x "$HOME/.pdtm/go/bin/httpx" ]; then PDHTTPX="$HOME/.pdtm/go/bin/httpx"; fi
if [ -n "$PDHTTPX" ]; then
  "$PDHTTPX" -l recon/subdomains.txt -silent -title -tech-detect -status-code \
    -server -ip -tls-grab -json -rl "$RPS" -o recon/httpx.jsonl || true
  if [ -f recon/httpx.jsonl ]; then
    jq -r "[.url, .status_code, .title, (.tech // [] | length)] | @tsv" recon/httpx.jsonl > recon/httpx.tsv || true
    jq -r ".url" recon/httpx.jsonl | sort -u > recon/alive.txt || true
  fi
else
  echo "  缺少 ProjectDiscovery httpx，跳过（make install）"
fi

echo "== 3/4 端口与服务 =="
if command -v nmap >/dev/null 2>&1; then
  # -sT -Pn：无需 sudo，不做主机存活探测
  nmap -sT -Pn -T3 --top-ports 1000 --max-rate "$RATE" \
    -iL recon/subdomains.txt -oA recon/nmap || true
elif [ -f scripts/portscan.py ]; then
  echo "  无 nmap，改用 portscan.py（TCP connect，限速）"
  python3 scripts/portscan.py --hosts recon/subdomains.txt --out recon/ports.txt \
    --concurrency "$(yq -r ".limits.max_concurrency // 5" scope.yaml)" || true
else
  echo "  缺少 nmap 与 portscan.py，跳过"
fi

echo "== 4/4 爬取与端点 =="
: > recon/endpoints.txt
if command -v katana >/dev/null 2>&1 && [ -f recon/alive.txt ]; then
  katana -list recon/alive.txt -silent -d 3 -jc -kf robotstxt,sitemapxml \
    -rl "$RPS" -o recon/katana.txt || true
  if [ -f recon/katana.txt ]; then cat recon/katana.txt >> recon/endpoints.txt; fi
fi
if [ -f recon/alive.txt ]; then
  : > recon/common-paths.txt
  while IFS= read -r u; do
    [ -n "$u" ] || continue
    for p in /openapi.json /swagger.json /api-docs /v2/api-docs /graphql /actuator/health /.well-known/security.txt /robots.txt /sitemap.xml; do
      echo "$u$p" >> recon/common-paths.txt
    done
  done < recon/alive.txt
  if [ -n "$PDHTTPX" ]; then
    "$PDHTTPX" -l recon/common-paths.txt -silent -status-code -mc 200,401,403 \
      -json -rl "$RPS" -o recon/common-paths.jsonl || true
  fi
fi
sort -u recon/endpoints.txt -o recon/endpoints.txt 2>/dev/null || true
echo "  端点数：$(wc -l < recon/endpoints.txt | tr -d " ")"

echo ""
echo "完成。人工整理：recon/assets.md（资产清单）与 recon/threat-model.md（威胁模型）。"
