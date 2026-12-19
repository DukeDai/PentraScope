#!/usr/bin/env bash
# 阶段 3 漏洞扫描（nuclei）。排除破坏性与爆破类模板。
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
if [ -d "$ROOT/tools/bin" ]; then PATH="$ROOT/tools/bin:$PATH"; fi
mkdir -p scan

[ -f recon/alive.txt ] || { echo "先跑 make recon"; exit 1; }
command -v nuclei >/dev/null 2>&1 || { echo "缺少 nuclei"; exit 1; }

RPS="$(yq -r ".limits.max_rps // 10" scope.yaml 2>/dev/null || echo 10)"
CONC="$(yq -r ".limits.max_concurrency // 5" scope.yaml 2>/dev/null || echo 5)"

TPL_ARGS=()
if [ -d "$ROOT/tools/nuclei-templates" ]; then
  TPL_ARGS=(-t "$ROOT/tools/nuclei-templates")
fi

echo "== nuclei：排除 dos / intrusive / brute-force / heavy / fuzz =="
nuclei -l recon/alive.txt "${TPL_ARGS[@]}" \
  -severity info,low,medium,high,critical \
  -etags dos,intrusive,brute-force,heavy,fuzz \
  -rl "$RPS" -c "$CONC" -bs 10 \
  -jsonl -o scan/nuclei.jsonl || true

if [ -f scan/nuclei.jsonl ]; then
  jq -r '[.info.severity, .["template-id"], .host, .["matched-at"]] | @tsv' scan/nuclei.jsonl \
    | sort > scan/nuclei.tsv || true
  echo "命中：$(wc -l < scan/nuclei.tsv | tr -d " ") 条，见 scan/nuclei.tsv"
fi

echo ""
echo "扫描结果只是线索：每条必须人工验证并写 finding。"
