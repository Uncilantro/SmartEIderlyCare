# Web 后台接口契约

更新：2026-12-15，开发中未发布。所有请求/响应为 JSON，失败返回 `{ "error": "可读说明" }`。除健康检查、初始化状态和登录外，均需管理员 Cookie 会话。旧接口已经移除，见 [历史接口](contracts.md)。

## 身份与账号

| 方法与路径 | 输入/行为 | 成功响应 |
|---|---|---|
| GET /api/health | 服务状态 | `{ok:true}` |
| GET /api/auth/status | 是否需要首位管理员 | `{needsSetup:boolean}` |
| POST /api/auth/setup | username、displayName、password；仅无管理员时开放 | 201，`{user}`，建立会话 |
| POST /api/auth/login | username、password；仅admin | `{user}`，建立会话 |
| GET /api/auth/me | 当前有效管理员 | `{user}` |
| POST /api/auth/logout | 空对象 | `{ok:true}`，撤销会话 |
| GET /api/admin/accounts | 全部账号 | `{accounts:[Account]}` |
| POST /api/admin/accounts | username、displayName、password、role、elderIds | 201，`{account:Account}` |
| PATCH /api/admin/accounts/:id | displayName、active布尔值、elderIds数组；均须提供 | `{account:Account}` |
| PATCH /api/admin/accounts/:id/password | password；改自己需currentPassword | `{ok:true,requiresLogin:boolean}` |

Account字段：`id,username,displayName,role,active,createdAt,elderIds`。role：admin/elder/family，分别为系统管理员、老人、子女。账号名称大小写不敏感，3—32位字母数字下划线点短横线，首字符不含点和短横线；密码10—128位，不能全为空格。

创建账号样例（密码占位符需换成自行设置的密码）：

```json
{"username":"family_demo","displayName":"演示子女","role":"family","password":"自行设置至少10位密码","elderIds":["E001"]}
```

老人账号须绑定且仅绑定一份档案，每份老人档案最多一个老人账号；子女可绑定零到多个，admin不能绑定。创建与绑定事务一致；角色/账号名不可通过PATCH修改。修改自己密码验证当前密码，不能停用自己。停用账号、重置密码会撤销其已有会话；更新他人账号与绑定也撤销该账号会话。

密码使用独立盐和scrypt哈希；接口不返回原密码、哈希或盐。会话使用随机令牌，服务端仅保存SHA256摘要，Cookie设置HttpOnly、SameSite=Strict，有效期8小时。当前只用于HTTP本机开发；公网HTTPS/Secure Cookie及部署配置尚未实现。

写请求要求application/json；拒绝浏览器跨站来源，Host仅接受localhost/127.0.0.1。登录与初始化共用同来源每分钟10次限流。初始化无内置通用密码，不允许重复初始化。

## 档案、记录与审计

| 方法与路径 | 输入/行为 | 成功响应 |
|---|---|---|
| GET /api/admin/elders | 老人档案，无硬件字段 | `{elders:[Elder]}` |
| POST /api/admin/elders | Elder除id外全字段 | 201，`{elders:[Elder]}` |
| PATCH /api/admin/elders/:id | 同创建字段，全量更新 | `{elders:[Elder]}` |
| GET /api/admin/readings | 可选elderId、from、to（YYYY-MM-DD，含首尾） | `{readings:[Reading],total,limit:200}` |
| GET /api/admin/audit | 最近100条 | `{logs:[Audit]}` |

Elder：`id,name,age,sex,area,address,contact,phone,history,consent,relation`；age为1—120整数（兼容表单数字字符串），sex为男/女/其他，consent为布尔值，name/contact必填，其余文本可为空字符串。姓名/联系人最多40字符、社区80、住址200、健康史1000、电话和关系30。采集授权可为false，子女关系须在核验授权后由管理员登记；当前无电子授权证据工作流。

Reading：`id,elderId,elderName,time,heart,systolic,diastolic,oxygen,temp,glucose`。含鸿蒙录入的单项记录，未测字段为 null。按北京时间筛选。见[移动接口](mobile.md)。

Audit：`id,operator,action,targetType,targetId,createdAt`。记录账号创建、修改/绑定、重置密码、登录和档案变更；不保存密码或健康请求正文。档案变更日志目前只有操作对象，不是字段级授权凭证。

错误状态码：参数非法400、未登录/失效401、权限/跨站403、资源不存在404、重复账号/绑定/重复初始化409、请求过大413、Content-Type错误415、登录限流429。内部错误500不向前端暴露数据库细节。

## 数据兼容与回滚

沿用schema.sql现有表，增量执行admin-schema.sql，新增accounts、account_elders、admin_sessions、admin_audit。旧运行库不清空，不迁入鸿蒙Preferences；不再复制示例库，新库只写虚构档案和指标种子。原有硬件/告警表及其数据保留为历史，不由新接口暴露。

回滚可停止服务后切回旧代码，新增表不影响旧代码读取；旧代码缺少后台鉴权，不应当作新版后台继续运行。迁移前可将个人库备份到Git之外。测试只使用系统临时目录独立数据库，正常启动才会给个人运行库增加后台表。

## CMS 食谱管理（2026-12-15）

Web 仅管理员可登录，老人和子女使用 App。GET /api/admin/recipes 返回 {recipes:Recipe[]}；POST /api/admin/recipes 创建，PATCH /api/admin/recipes/:id 编辑，均需管理员会话与同源请求。字段 title（1—80）、tags（0—120，英文或中文逗号分隔）、breakfast/lunch/dinner/note（各1—500）、published（布尔值）。创建201、编辑200返回 {ok:true}，不存在404。草稿不向移动端开放，取消发布即下架。创建/修改/发布写审计。recipes.sql 为幂等新增表，不删除旧数据。食谱匹配与移动接口见 mobile.md。
