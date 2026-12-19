# <ID> <漏洞标题>

- 严重度：P0 / P1 / P2 / P3 / I
- CVSS v3.1：<向量>（评分）
- 状态：待确认 / 已确认 / 已修复 / 部分修复 / 不适用
- 影响面：Web / API / 后台
- 影响资产：<host + 路径 / 接口>
- 发现时间：YYYY-MM-DD HH:MM (CST)
- 复测时间：—

## 描述
一句话说清是什么问题、为什么是问题。

## 复现步骤
1.
2.
3.

最小 PoC（请求）：

```http
GET /api/v1/orders/12345 HTTP/1.1
Host: example.com
Authorization: Bearer <测试账号 A 的 token>
```

- 预期：403 / 仅本人数据
- 实际：200，返回他人订单

## 证据
- evidence/<ID>-req.txt
- evidence/<ID>-resp.txt
- evidence/<ID>-screenshot.png

## 影响
可造成什么后果，影响范围多大（多少用户 / 多少数据）。

## 修复建议
1. 短期：
2. 长期：

## 复测结论
- 结论：
- 证据：
