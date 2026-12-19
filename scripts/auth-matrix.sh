#!/usr/bin/env bash
# 角色权限矩阵：同一批接口用不同角色重放，找未授权 / 越权候选。
# 输入：recon/auth-matrix.tsv，每行 method<TAB>完整URL（可第三列 body，仅写方法用）
# 令牌：环境变量 TOKEN_ANON / TOKEN_USER / TOKEN_READONLY / TOKEN_SUPER
# 强度：默认只发 GET / HEAD；写方法需 scope.limits.allow_write_tests=true
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
if [ -d "$ROOT/tools/bin" ]; then PATH="$ROOT/tools/bin:$PATH"; fi
mkdir -p scan

IN="recon/auth-matrix.tsv"
[ -f "$IN" ] || { echo "缺少 $IN"; exit 1; }
RPS="$(yq -r ".limits.max_rps // 10" scope.yaml 2>/dev/null || echo 10)"
ALLOW_WRITE="$(yq -r ".limits.allow_write_tests // false" scope.yaml 2>/dev/null || echo false)"
DELAY="$(awk -v r="$RPS" 'BEGIN{printf "%.3f", (r>0 ? 1/r : 0)}')"

OUT="scan/auth-matrix.tsv"
printf "role\tmethod\turl\tcode\tbytes\ttime\n" > "$OUT"

for role in anon user readonly super; do
  up="$(printf "%s" "$role" | tr "a-z" "A-Z")"
  eval "tok=\${TOKEN_$up:-}"
  while IFS="$(printf '\t')" read -r method url body; do
    [ -n "${method:-}" ] || continue
    case "$method" in
      GET|HEAD) ;;
      *)
        if [ "$ALLOW_WRITE" != "true" ]; then
          echo "  跳过写方法：$method $url"
          continue
        fi
        ;;
    esac
    args=(-sS -o /dev/null -w "%{http_code}\t%{size_download}\t%{time_total}" -X "$method" --max-time 30)
    if [ -n "$tok" ]; then args+=(-H "Authorization: Bearer $tok"); fi
    if [ -n "${body:-}" ]; then args+=(-H "Content-Type: application/json" --data "$body"); fi
    res="$(curl "${args[@]}" "$url" 2>/dev/null || echo "000\t0\t0")"
    printf "%s\t%s\t%s\t%s\n" "$role" "$method" "$url" "$res" >> "$OUT"
    sleep "$DELAY"
  done < "$IN"
done

echo "矩阵已写入 $OUT"
echo ""
echo "== 候选（低权限角色拿到 2xx）=="
awk -F "\t" 'NR>1 && ($1=="anon" || $1=="user" || $1=="readonly") && $4 ~ /^2/ {printf "%-9s %-6s %-4s %s\n", $1, $2, $4, $3}' "$OUT" | sort -u
echo ""
echo "注意：2xx 不等于越权。逐条对照业务预期（该角色本该看到吗？）再定结论。"
