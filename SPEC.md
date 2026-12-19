# SPEC — 网站渗透测试（Web / API / B 端后台）

本文件是本次测试的**合同**。改范围、改方法、改交付物，必须先改本文件；改了脚本不改本文件 = 违规。

## 1. 目标
对自有 Web 站点、API、B 端管理后台做**授权**渗透测试，产出可复现、可复测的漏洞清单与修复建议。

## 2. 范围（唯一真相）
范围只在 `scope.yaml` 定义。
- `scope.yaml` 未填写完整 → **不得发起任何主动请求**（纯被动侦察除外）。
- 范围外的域名 / IP / 路径一律不碰，扫到只记录不测试。
- 授权信息（授权人、书面凭证、窗口期）缺失 → 停止，不测。

## 3. 覆盖面
| 面 | 覆盖基线 |
|---|---|
| Web 前台 | OWASP WSTG v4.2 适用项（docs/checklist-web.md） |
| API | OWASP API Security Top 10 2023（docs/checklist-api.md） |
| B 端后台 | 认证 / 会话 / 授权（水平+垂直）/ 审计 / 导出 / 上传（docs/checklist-admin.md） |

## 4. 方法与强度
阶段固定顺序：授权与范围 → 资产测绘 → 威胁建模 → 漏洞发现 → 最小影响验证 → 报告 → 复测（docs/methodology.md）。

强度原则：
- **低影响优先**：先被动后主动；先只读后写入；写入类验证必须单点、可回滚、提前说明。
- 速率受 `scope.yaml: limits` 约束，脚本硬编码上限，不允许临时放大。
- 每条发现必须留原始请求/响应证据（evidence/），无证据 = 不成立。

## 5. 禁止动作（硬红线）
1. 拒绝服务 / 压力测试 / 资源耗尽类载荷。
2. 批量数据导出、拖库、写入或删除非测试数据。
3. 植入持久化（后门、计划任务、webshell）、留置文件不清理。
4. 社会工程、钓鱼、短信/邮件骚扰、物理渗透。
5. 对第三方 SaaS、CDN、支付通道、供应商接口做测试。
6. 绕过业务风控做真实交易（下单、支付、提现）。
7. 使用高危 nuclei 模板标签（dos / intrusive / brute-force / heavy）。

## 6. 停止条件（任一触发即停手并上报）
- 目标 5xx 比例异常升高，或响应时间劣化超过 3 倍。
- 触发风控、账号被锁、收到告警或对方运维联系。
- 误伤生产数据，或发现真实用户敏感数据泄露面扩大。
- 授权窗口到期。

## 7. 严重度分级
| 级别 | 定义 | 例子 |
|---|---|---|
| P0 严重 | 可接管系统或任意读写核心数据 | RCE、认证绕过、SQL 注入拖库、任意文件读 |
| P1 高 | 可越权访问他人/他人租户敏感数据或提权 | 水平/垂直越权、IDOR、后台未授权接口 |
| P2 中 | 需条件组合或影响受限 | 存储型 XSS、CSRF、业务逻辑缺陷、信息泄露 |
| P3 低 | 最佳实践偏差、危害有限 | 缺失安全头、Cookie 属性、版本泄露 |
| I 提示 | 无直接危害的观察 | 架构建议、冗余端点 |

## 8. 交付物
- `findings/<ID>-<slug>.md`：每条漏洞一份，含证据、复现步骤、影响、修复建议、CVSS。
- `reports/pentest-report-<date>.md`：汇总报告。
- `evidence/`：原始请求/响应、截图、日志（脱敏）。
- 复测结论写回对应 finding。

## 9. 状态
- [ ] scope.yaml 填写完成并获书面授权
- [ ] 工具链就绪（scripts/env-check.sh 全绿）
- [ ] 资产测绘完成（recon/assets.md）
- [ ] 威胁建模完成（recon/threat-model.md）
- [ ] Web / API / 后台 三面发现完成
- [ ] 报告交付
- [ ] 复测完成

## 10. 版本库边界
提交（框架与结论）：
- `SPEC.md`、`README.md`、`Makefile`、`.gitignore`
- `docs/**`、`scripts/**`
- `scope.example.yaml`（模板，不含真实目标）
- `recon/assets.md`、`recon/threat-model.md`（脱敏后）
- `findings/**`、`reports/**`（脱敏后，且只放私有库）

不提交（凭证、目标数据、第三方二进制）：
- `scope.yaml`（真实目标、授权人、凭证编号）
- `.secrets.env`、任何 token / cookie / 口令 / 私钥
- `evidence/**`（原始请求响应，含会话令牌与真实用户数据）
- `scan/**`（原始扫描输出）
- recon 原始产物（`subdomains.txt`、`httpx.jsonl`、`nmap.*`、`endpoints.txt`、`katana.txt` 等）
- `tools/**`（第三方二进制与 nuclei 模板，约 600 MB，用 `scripts/vendor-tools.sh` 复现）

规则：报告与 finding 中出现的账号、手机号、订单号、token 一律脱敏；把 evidence 贴进 issue 或聊天群之前必须先脱敏。
