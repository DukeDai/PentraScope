# 方法论

基线：PTES（流程）+ OWASP WSTG v4.2（Web）+ OWASP API Top 10 2023（API）+ OWASP ASVS L2（验证）。

## 阶段 0 授权与范围
输入：书面授权、scope.yaml。
出口条件：scope 完整、窗口期有效、测试账号可用、应急联络明确。

## 阶段 1 资产测绘（recon）
1. 被动子域（证书透明度 / subfinder），过滤到 scope 内。
2. 存活与指纹：状态码、标题、技术栈、TLS、CDN / WAF 识别。
3. 端口与服务：Top 端口 + 关键服务版本。
4. 爬取与端点：站点爬取、JS 里的接口、API 文档（swagger / openapi / graphql）、robots / sitemap、常见路径。
5. 账号面：注册 / 登录 / 找回 / 邀请流程走一遍。

出口条件：`recon/assets.md` 列出所有 in-scope 资产，`recon/endpoints.txt` 列出已知端点。

## 阶段 2 威胁建模
按资产与业务角色列攻击面：未认证面、认证面、跨租户面、后台面、文件处理面、导出面。
产出 `recon/threat-model.md`：攻击面 → 信任边界 → 可能失效点 → 对应检查项。

## 阶段 3 漏洞发现（三面并行）
- Web：docs/checklist-web.md
- API：docs/checklist-api.md
- B 端后台：docs/checklist-admin.md

每项记录：检查项 / 已测 / 结论（存在 / 不存在 / 不适用 / 待补）。

## 阶段 4 验证（最小影响）
- 每个疑似问题先写最小 PoC：一条请求 + 预期差异。
- 写入类验证先说明并获准，改完回滚。
- 证据落 `evidence/`，finding 引用证据文件。

## 阶段 5 报告
- 每条 finding 一份文件；汇总报告含执行摘要、范围、方法、发现清单、修复优先级、复测建议。

## 阶段 6 复测
- 逐条复验，标注「已修复 / 未修复 / 部分修复」，附复测证据。
