# 当前接口与数据库

> 开发版已改为管理员后台，当前接口见 [后台接口契约](admin-contracts.md)。下面仅保留 v1.0.0 历史；旧 state、readings 写入、elders、设备、规则、reset、alerts 路由均已移除，不得继续据此调用。老人和子女通过[移动接口](mobile.md)登录。

依据本机db41f66的server.mjs、schema.sql整理。请求使用application/json。修改字段前先与调用方确认并更新本文。

| 方法与路径 | 输入及行为 | 成功响应 |
|---|---|---|
| GET /api/health | 服务检查 | 200，ok、database |
| GET /api/state | 获取演示状态 | 200，状态对象 |
| POST /api/readings | elderId、heart、systolic、diastolic、oxygen、temp；fall布尔值 | 201，data为状态对象，alert为判定结果 |
| PATCH /api/alerts/:id | status为跟进中或已处理；note可选 | 200，状态对象 |
| POST /api/elders | name、contact、age、consent=true；可附sex、area、address、phone、history、relation | 201，状态对象 |
| PATCH /api/devices/:id | 切换在线/离线状态，不是按请求体设置指定状态 | 200，状态对象 |
| PUT /api/rules | heartLow、heartHigh、systolicHigh、oxygenLow、tempHigh、interval全部提供 | 200，状态对象 |
| POST /api/reset | 清空并恢复演示数据 | 200，状态对象 |

目前响应并非统一包裹结构，不能假定每个接口都有data。完整状态字段和错误结构以server.mjs的state、send及错误处理实现为准；新增调用前补充双方需要的精确样例。

上报要求老人存在、已授权、绑定设备在线。API使用elderId，SQL列使用elder_id，不混用。当前新增老人不自动绑定设备，因此新档案不能立即上报。

```json
{"elderId":"替换为state中已有且设备在线的老人ID","heart":80,"systolic":120,"diastolic":80,"oxygen":98,"temp":36.5,"fall":false}
```

这是虚构请求样例，需要替换ID。数值范围由后端校验，属于软件演示规则，不是医疗建议。

## 实际数据库

| 表 | 主键与关系 | 用途 |
|---|---|---|
| elders | id TEXT | 老人资料、授权状态、device_id普通字段 |
| devices | id TEXT，elder_id→elders.id | 设备绑定、状态、电量 |
| readings | id TEXT，elder_id→elders.id | 一条记录同时包含多项健康指标 |
| alerts | id TEXT，elder_id→elders.id | 等级、详情、处置状态及备注 |
| notifications | id TEXT，alert_id→alerts.id、elder_id→elders.id | 模拟通知 |
| settings | key TEXT | value保存JSON配置 |

完整字段、约束与索引见web/database/schema.sql。当前alerts没有reading_id、rule_id；elders.device_id未声明外键。实验14概念模型中的表名和外键不能直接当作已落地结构。

改动前填写：变更原因、旧/新请求响应样例、受影响的前后端调用、已有数据如何兼容、迁移/回滚方法、验证结果。不要通过私自替换运行库处理冲突。
