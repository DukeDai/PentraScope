#!/usr/bin/env bash
# 手工验证取证：把一次请求的完整往返（含请求头与响应头）落到 evidence/。
# 用法: bash scripts/evidence.sh <ID> <name> <curl 参数...>
# 例:   bash scripts/evidence.sh F-001 idor -H "Authorization: Bearer $TOKEN" https://api.example.com/orders/2
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
mkdir -p evidence

if [ "$#" -lt 3 ]; then
  echo "用法: bash scripts/evidence.sh <ID> <name> <curl 参数...>"
  exit 1
fi

ID="$1"; NAME="$2"; shift 2
OUT="evidence/$ID-$NAME.txt"

{
  echo "# time: $(date "+%Y-%m-%d %H:%M:%S %Z")"
  echo "# curl: $*"
  echo "---- 往返（> 请求  < 响应）----"
  curl -sS -v --max-time 30 "$@"
} > "$OUT" 2>&1

echo "证据已保存：$OUT"
echo "---- 头部摘要 ----"
grep -E "^[<>] " "$OUT" | head -40 || true
echo "---- 响应体（前 40 行）----"
grep -vE "^[*>] |^\*|^\{|^\}" "$OUT" | tail -40 || true
echo ""
echo "提醒：证据里的 token / cookie / 真实用户数据在进报告前必须脱敏。"
