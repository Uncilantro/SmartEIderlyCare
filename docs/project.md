# 项目现状与分工

当前版本 1.3.0。当前事实以代码与[验收记录](release-1.3.0.md)为准。

## 范围

只有老人、子女、系统管理员三种角色。老人App自动大字模式；子女仅照护绑定老人；管理员只进入Web CMS管理账号、密码、启停、绑定、档案、指标和食谱。硬件、设备模拟、订单服务及旧预警演示已退出范围。

App 登录页可点“注册账号”选择身份。老人注册时建立本人档案，在“我的”生成并复制绑定码。子女可在注册时或登录后凭码绑定，无需管理员审核。

App支持手工身体指标、每日用药计划/本人分时打卡、参考食谱及首页小康。食谱是管理员维护并发布的标签匹配模板，不宣称根据指标自动生成。小康已接入Core Speech Kit ASR/TTS与后端DeepSeek，支持历史查询、食谱查询、指标草稿确认、账号/老人隔离聊天、长按语音与2秒VAD。

## 当前架构

| 层 | 实现 |
|---|---|
| Web | React19 / Vite7，仅管理员CMS |
| 后端 | Node.js HTTP API，独立Web/App认证和服务端权限 |
| 数据 | mysql2连接MySQL8.0+；本机9.1，业务库无初始样本 |
| App | ArkTS/ArkUI，DevEco6.0/API20；API24配置保留未复验 |
| 语音/模型 | 鸿蒙Core Speech Kit + 后端DeepSeek，密钥仅本机环境 |

旧SQLite、Preferences和演示账号不再参与运行，没有离线业务回退。旧备份不自动导入；代码和数据库连接不是同步私人数据库文件。

## 代码地图

| 文件 | 用途 |
|---|---|
| web/src/main.jsx / admin.css / style.css | CMS页面和视觉 |
| web/server/server.mjs | HTTP入口和环境加载 |
| web/server/admin.mjs | CMS和移动端业务路由 |
| web/server/database.mjs | MySQL连接/事务 |
| web/server/assistant.mjs / assistant-data.mjs | 模型解析、指标和查询校验 |
| web/database/mysql.sql | 当前表结构 |
| harmony/entry/src/main/ets/pages/Index.ets | App页面 |
| harmony/entry/src/main/ets/service/Mobile.ets | API和系统提醒 |
| harmony/entry/src/main/ets/service/Voice.ets / SpeechOutput.ets | ASR、提示音和TTS |

本轮项目AI维护上述文件和相关文档，保留已有未提交工作。组员后续任务须自行确认负责人和文件边界；旧课程分工不代表本轮分配。共享文件编辑前协调，通过个人分支和PR评审。

## 验证边界

真实MySQL隔离库业务测试、Web构建及API20编译已通过。App和CMS启动到空库账号初始化/登录界面；不为了展示创建虚假账号。真机音频质量、API24、锁屏提醒、完整浏览器视觉和公网部署未完成全量验证。没有医疗诊断能力。详细启动、接口、需求、历史交接从[知识库](README.md)进入。
