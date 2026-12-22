# 当前接口与数据库 · 1.3.0

## v1.3.0 食谱阅读

用户点击卡片进入独立详情视图，系统返回键或返回按钮回到原列表。顶部下拉刷新第一页，滑到底或点加载更多按 nextCursor 追加。移动端 recipes 每次最多 5 篇，省略 limit 或传 0 取 5 篇，传入 1 至 30 的整数时按不超过 5 篇返回。失效游标返回 409，需刷新。仅展示获授权且匹配档案的已发布文章。


## 小康自动听写纠错

POST /api/mobile/voice-correct 提交 elderId、message，要求有效移动会话和当前老人授权。App 在停止听写后自动请求，无需确认。服务器只将候选错词、固定上下文词和数值占位符发给 DeepSeek。模型选择候选序号，服务器按原文位置替换，不接受自由改写。返回 text、changed 和可选 unavailable。无候选直接保留，失败允许使用原文。此请求不存聊天、不写指标。用户主动发送问题与保存草稿仍走各自独立接口。

## 文章插画

文章接口返回 cover 图库键，空串表示不配图。客户端通过 /ui/guides/{cover}.jpg 加载。管理员保存时省略 cover 则保留原设置，空串移除封面。新表 recipe_covers 存放显式选择，原文章不需回填；回退可保留该表。

## 食谱与健康科普

在 recipes 之外新增 recipe_articles，recipe_id 为主键且关联 recipes.id，保存 category、article、source。历史食谱无需回填。启动自动建表。回退前备份两表并先下架纯文章，保留扩展表供恢复。接口见 mobile.md 与 admin-contracts.md。

## 固定管理员与概览更新

仅固定 admin 账号可登录 CMS。启动时使用本机 web/.env 的 CARE_ADMIN_PASSWORD 初始化或同步该账号，前端及接口禁止新增或修改管理员，移动端注册不变。后台 accounts 返回 usage，依据现存记录对指标录入、计划创建、服药确认、提问账号及已绑定子女分别去重。新增趋势按北京时间统计移动账号。readings 返回 actorId 标记操作账号。食谱按授权、启用状态和病史标签显示适用账号，未统计阅读次数。

## 绑定码管理

仅签发码的老人本人可调用以下 POST 接口，均提交 elderId 和 code。

- `/api/mobile/invite-status` 返回 active，有效时附 expiresAt。
- `/api/mobile/invite-revoke` 返回 ok 和 revoked，仅撤销仍有效且未使用的码，保留已建立的关系。

CMS 修改子女关联可提交 expectedElderIds 快照，冲突返回 409，见 [后台契约](admin-contracts.md)。

Web和鸿蒙App均通过同一个Node.js后端访问MySQL。Web只用于系统管理员；老人/子女使用移动API。当前接口详情：

- [管理员CMS契约](admin-contracts.md)：初始化、管理员会话、账号密码/绑定、档案、指标、食谱、审计。
- [移动接口契约](mobile.md)：注册、登录、生成和使用绑定码、状态、手工指标、用药、食谱、小康草稿确认与聊天。
- [MySQL表定义](../web/database/mysql.sql)：唯一有效建表来源，只有DDL，不包含初始化账号/档案/健康值或食谱。

旧/api/state、/api/readings写入、/api/reset、设备/模拟上报/预警路由已移除。历史发布说明描述其对应版本，不能据此调用当前系统。

## 数据归属与持久化

| 表或视图 | 用途 |
|---|---|
| accounts / account_elders | 三角色账号、密码哈希和老人绑定 |
| family_invites | 绑定码摘要、签发人、目标档案、过期时间、使用人及使用时间 |
| admin_sessions / mobile_sessions | 两类独立会话摘要 |
| elders | 档案、慢性病及健康资料授权 |
| measurements / all_readings视图 | 单项或组合健康记录，来源仅真实录入 |
| med_plans / med_taken | 用药计划及本人分时打卡 |
| recipes | 管理员创建的草稿/发布食谱 |
| mobile_requests | 手工录入/计划请求的幂等键和内容指纹 |
| assistant_drafts | 当前账号+老人所属的待确认指标草稿 |
| assistant_messages | 当前账号+老人隔离的对话 |
| admin_audit | 管理及数据写入审计 |

App只持有内存令牌/界面状态；不保存本地业务库或离线数据。Web业务请求从服务端读取，不使用浏览器本地持久化。数据库连接中断时显示错误，不伪造成功、不填充空健康值。

时间由服务端生成UTC ISO字符串，查询日期按北京时间。所有值通过参数化SQL；数据库写入与幂等标记在同一事务完成。草稿有效期10分钟，仅所属账号在当前授权老人范围确认，重复或并发确认只写一条记录。账号停用、密码重置及管理员修改绑定撤销已有移动会话；每次调用重新检查权限。

MySQL8.0+，InnoDB，utf8mb4。数据库由运维/开发人员预先创建，后端只建表；没有SQLite回退或种子导入。旧私人库保留离线，未自动迁移，不可将旧SQL设计文件描述为当前已连接的数据。

变更字段或接口时同时交代调用方、旧数据迁移、验证和回滚方案；不要用替换个人运行库解决冲突。当前版本和运行限制见[发布验收](release-1.3.0.md)。
