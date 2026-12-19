# 渗透测试工作区

结构：

```
SPEC.md                 合同：范围、方法、红线、停止条件、交付物
scope.yaml              目标与范围（唯一真相，未填完不测）
docs/                   方法论、ROE、三份检查清单、报告与漏洞模板
scripts/                环境自检、工具安装、侦察、扫描
recon/                  资产测绘产物（子域、存活、端口、指纹、端点）
scan/                   扫描原始输出
findings/               单条漏洞记录
evidence/               证据（请求 / 响应、截图，脱敏）
reports/                汇总报告
```

用法：

```bash
make check          # 环境自检（工具 + scope 校验）
make install        # 安装工具链（会改动系统，需确认）
make recon          # 资产测绘（需 scope 已填）
make scan           # 漏洞扫描（需 recon 完成）
```

顺序永远是：**填 scope → check → recon → 威胁建模 → 发现 → 验证 → 报告**。
没有 scope 就没有主动请求。
