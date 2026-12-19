#!/usr/bin/env bash
# 环境自检：工具链 + scope 校验。未通过不得进入 recon / scan。
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1
# 优先使用工作区内工具链（scripts/vendor-tools.sh 安装的）
if [ -d "$ROOT/tools/bin" ]; then PATH="$ROOT/tools/bin:$PATH"; fi
FAIL=0
ok()   { printf "[OK]   %s\n" "$1"; }
bad()  { printf "[FAIL] %s\n" "$1"; FAIL=1; }
warn() { printf "[WARN] %s\n" "$1"; }

echo "== 工具链 =="
for t in yq nmap subfinder katana nuclei ffuf dalfox jq curl python3; do
  if command -v "$t" >/dev/null 2>&1; then
    ok "$t -> $(command -v "$t")"
  else
    if [ "$t" = "nmap" ] && [ -f scripts/portscan.py ]; then
      warn "nmap 未安装：改用 scripts/portscan.py（TCP connect，限速）"
    else
      bad "$t 未安装（make install 或 bash scripts/vendor-tools.sh）"
    fi
  fi
done

if command -v httpx >/dev/null 2>&1; then
  # 先整体取输出再匹配：pipefail 下 grep -q 提前退出会让 httpx 收到 SIGPIPE 而误报
  hver="$(httpx -version 2>&1 || true)"
  case "$hver" in
    *projectdiscovery*|*ProjectDiscovery*) ok "httpx (ProjectDiscovery) -> $(command -v httpx)" ;;
    *) warn "当前 httpx 不是 ProjectDiscovery 版（多半是 Python 库）；用 pd-httpx 或把 $HOME/.pdtm/go/bin 放到 PATH 最前" ;;
  esac
fi

if [ -f "$ROOT/tools/sqlmap/sqlmap.py" ]; then
  ok "sqlmap -> $ROOT/tools/sqlmap/sqlmap.py（python3 运行）"
else
  bad "sqlmap 未安装（bash scripts/vendor-tools.sh）"
fi

echo ""
echo "== scope.yaml =="
if [ ! -f scope.yaml ]; then
  bad "scope.yaml 不存在"
elif command -v yq >/dev/null 2>&1; then
  for k in .meta.owner .meta.authorization_ref .meta.authorized_at .meta.emergency_contact .window.start .window.end .limits.max_rps; do
    v="$(yq -r "$k // \"\"" scope.yaml 2>/dev/null)"
    if [ -n "$v" ] && [ "$v" != "null" ]; then ok "$k = $v"; else bad "$k 未填写"; fi
  done
  n="$(yq -r ".targets | length" scope.yaml 2>/dev/null || echo 0)"
  if [ "$n" -gt 0 ] 2>/dev/null; then ok "targets = $n"; else bad "targets 为空"; fi
  oos="$(yq -r ".out_of_scope | length" scope.yaml 2>/dev/null || echo 0)"
  if [ "$oos" -gt 0 ] 2>/dev/null; then ok "out_of_scope = $oos"; else warn "out_of_scope 为空：建议显式列出排除项（CDN / 支付 / 第三方）"; fi
else
  warn "未安装 yq，跳过 scope 校验"
fi

echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "结果：可以进入 recon / scan"
else
  echo "结果：存在未通过项，禁止发起主动请求"
fi
exit "$FAIL"
