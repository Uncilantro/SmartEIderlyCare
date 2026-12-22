# Web 后台接口契约

## 文章插画

文章接口返回 cover 图库键，空串表示不配图。客户端通过 /ui/guides/{cover}.jpg 加载。管理员保存时省略 cover 则保留原设置，空串移除封面。新表 recipe_covers 存放显式选择，原文章不需回填；回退可保留该表。

## 食谱与健康科普

仅管理员可 POST /api/admin/recipes 和 PATCH /api/admin/recipes/:id。栏目 category 与慢病可见标签 tags 分开。article 正文最多 4000 字，source 最多 500 字，可只写正文，也可填写完整三餐。published 为 false 时不向 App 下发。POST /api/admin/recipes/import 在事务内按固定 ID 补齐未导入的文章并记录审计，不覆盖已有编辑或下架状态。

## 固定管理员与概览更新

仅固定 admin 账号可登录 CMS。启动时使用本机 web/.env 的 CARE_ADMIN_PASSWORD 初始化或同步该账号，前端及接口禁止新增或修改管理员，移动端注册不变。后台 accounts 返回 usage，依据现存记录对指标录入、计划创建、服药确认、提问账号及已绑定子女分别去重。新增趋势按北京时间统计移动账号。readings 返回 actorId 标记操作账号。食谱按授权、启用状态和病史标签显示适用账号，未统计阅读次数。

## 子女关联的并发修改

CMS 修改子女绑定列表时，随 elderIds 提交打开编辑器时的 expectedElderIds 数组。后端发现当前关联与快照不同则返回 409，刷新并核对后再提交。窗口重新获得焦点时，空闲且未编辑的页面会刷新。

更新：2026-12-15，开发中未发布。所有请求/响应为 JSON，失败返回 `{ "error": "可读说明" }`。除健康检查、初始化状态和登录外，均需管理员 Cookie 会话。旧接口已经移除，见 [接口总入口](contracts.md)。

## 身份与账号

| 方法与路径 | 输入/行为 | 成功响应 |
|---|---|---|
| GET /api/health | 服务状态 | `{ok:true}` |
| GET /api/auth/status | 兼容状态查询 | `{needsSetup:false}` |
| POST /api/auth/setup | 已移除 | 404 |
| POST /api/auth/login | username、password；仅admin | `{user}`，建立会话 |
| GET /api/auth/me | 当前有效管理员 | `{user}` |
| POST /api/auth/logout | 空对象 | `{ok:true}`，撤销会话 |
| GET /api/admin/accounts | 全部账号 | `{accounts:[Account],usage}` |
| POST /api/admin/accounts | username、displayName、password、role（仅 elder 或 family）、elderIds | 201，`{account:Account}` |
| PATCH /api/admin/accounts/:id | displayName、active布尔值、elderIds数组；均须提供 | `{account:Account}` |
| PATCH /api/admin/accounts/:id/password | 仅可重置移动账号密码 | `{ok:true,requiresLogin:boolean}` |

Account字段：`id,username,displayName,role,active,createdAt,elderIds`。role：admin/elder/family，分别为系统管理员、老人、子女。账号名称大小写不敏感，3—32位字母数字下划线点短横线，首字符不含点和短横线；密码10—128位，不能全为空格。

创建账号样例（密码占位符需换成自行设置的密码）：

```json
{"username":"family_demo","displayName":"演示子女","role":"family","password":"自行设置至少10位密码","elderIds":["E001"]}
```

老人账号须绑定且仅绑定一份档案，每份老人档案最多一个老人账号；子女可绑定零到多个，admin不能绑定。创建与绑定事务一致；角色/账号名不可通过PATCH修改。修改自己密码验证当前密码，不能停用自己。停用账号、重置密码会撤销其已有会话；更新他人账号与绑定也撤销该账号会话。

密码使用独立盐和scrypt哈希；接口不返回原密码、哈希或盐。会话使用随机令牌，服务端仅保存SHA256摘要，Cookie设置HttpOnly、SameSite=Strict，有效期8小时。当前只用于HTTP本机开发；公网HTTPS/Secure Cookie及部署配置尚未实现。

写请求要求application/json；拒绝浏览器跨站来源，Host仅接受localhost/127.0.0.1。登录按来源每分钟限 10 次。管理员配置仅在服务启动时同步。

## 档案、记录与审计

| 方法与路径 | 输入/行为 | 成功响应 |
|---|---|---|
| GET /api/admin/elders | 老人档案，无硬件字段 | `{elders:[Elder]}` |
| POST /api/admin/elders | Elder除id外全字段 | 201，`{elders:[Elder]}` |
| PATCH /api/admin/elders/:id | 同创建字段，全量更新 | `{elders:[Elder]}` |
| GET /api/admin/readings | 可选elderId、from、to（YYYY-MM-DD，含首尾） | `{readings:[Reading],total,limit:200}` |
| GET /api/admin/audit | 最近100条 | `{logs:[Audit]}` |

Elder：`id,name,age,sex,area,address,contact,phone,history,consent,relation`；age为1—120整数（兼容表单数字字符串），sex为男/女/其他，consent为布尔值，name/contact必填，其余文本可为空字符串。姓名/联系人最多40字符、社区80、住址200、健康史1000、电话和关系30。采集授权可为false，子女可凭老人签发的有效绑定码自助绑定，管理员仍可维护或解除关系；当前无电子授权证据工作流。

Reading：`id,elderId,elderName,time,heart,systolic,diastolic,oxygen,temp,glucose`。含鸿蒙录入的单项记录，未测字段为 null。按北京时间筛选。见[移动接口](mobile.md)。

Audit：`id,operator,action,targetType,targetId,createdAt`。记录账号创建、修改/绑定、重置密码、登录和档案变更；不保存密码或健康请求正文。档案变更日志目前只有操作对象，不是字段级授权凭证。

错误状态码：参数非法400、未登录/失效401、权限/跨站403、资源不存在404、重复账号/绑定/重复初始化409、请求过大413、Content-Type错误415、登录限流429。内部错误500不向前端暴露数据库细节。

## 数据库

当前使用MySQL，唯一有效DDL为web/database/mysql.sql，首次初始化固定管理员，不创建业务样本。旧SQLite备份离线保留，不自动迁移。修改表结构须另附迁移/回滚方案，不可直接用旧代码读取当前MySQL。测试在单独care_test_*库运行并清理，详见setup.md。

## CMS 食谱管理（2026-12-15）

Web 仅管理员可登录，老人和子女使用 App。GET /api/admin/recipes 返回 {recipes:Recipe[]}；POST /api/admin/recipes 创建，PATCH /api/admin/recipes/:id 编辑，均需管理员会话与同源请求。字段 title（1—80）、tags（0—120，英文或中文逗号分隔）、breakfast/lunch/dinner/note（各1—500）、published（布尔值）。创建201、编辑200返回 {ok:true}，不存在404。草稿不向移动端开放，取消发布即下架。创建/修改/发布写审计。recipes表定义已统一到mysql.sql。食谱匹配与移动接口见 mobile.md。

## 开发迭代：小康代理

移动问答新增POST /api/mobile/assistant，鉴权、限流、请求/响应及配置见[移动接口](mobile.md)。管理员CMS不提供密钥填写或查看接口；密钥由服务器环境维护，无数据库表变化。

## v1.2.0

MySQL中新增assistant_drafts及assistant_messages；确认后的指标与手工录入共享measurements/all_readings，由现有CMS指标接口查询。确认助手录入写入后台审计。移动接口及错误码见mobile.md。
