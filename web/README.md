# 知颐 Web CMS 与共享后端 · 1.3.0

Web 仅系统管理员使用。老人和子女使用 App，身份校验、绑定权限、指标、用药、食谱和聊天数据由 Node.js API 与 MySQL 统一管理。

## 启动

需要 Node.js 22.13+ 的 22.x、MySQL 8.0+（本机验证 9.1）。先创建空数据库和专用账号，按 [.env.example](.env.example)设置 web/.env；DB_PASSWORD 必填，远程 TLS 可设置 DB_SSL_CA。数据库必须事先存在，服务启动只执行 database/mysql.sql 建表，不写样本。

```powershell
npm ci
npm run build
npm start
```

默认 http://127.0.0.1:3001/ 。PORT 可更改端口；npm run dev 启动 Vite 5173 与后端3001。Windows 可使用“启动后台.bat”，须先完成数据库配置。没有数据库或连接失败时启动报错，不提供本地/演示回退。

首次在页面设置管理员账号，密码10—128位，无默认密码。管理员可管理档案、绑定和参考食谱。App 登录页可点“注册账号”选择身份。老人注册时建立本人档案，在“我的”生成并复制绑定码。子女可在注册时或登录后凭码绑定，无需管理员审核。老人/子女不能登录 CMS。

## 后端文件

- server/server.mjs：环境加载、HTTP/静态服务、生命周期。
- server/database.mjs：MySQL连接池、请求连接与事务。
- server/admin.mjs：认证、权限、CMS和移动业务路由。
- server/assistant.mjs：DeepSeek意图解析与异常处理。
- server/assistant-data.mjs：指标校验和查询参数白名单。
- database/mysql.sql：当前业务表与视图，只有建表语句。
- server-files.code-workspace：在 VS Code 中集中打开后端目录。

账号、密码哈希、会话摘要、档案、健康记录、用药、食谱、聊天与审计写入同一个 MySQL 库。旧 SQLite 和 demo 启动入口已退出代码；私人旧库不自动导入。

## 测试与小康配置

npm test 包含4项模型适配单测，以及1项真实 MySQL 隔离库集成测试；后者覆盖多个完整业务流程。设置 TEST_DB_ADMIN_USER / TEST_DB_ADMIN_PASSWORD，使测试账号可创建和删除 care_test_* 数据库。测试库完成后删除，不向业务库写测试资料。本机脚本可读取 Git 忽略的 .local/mysql-admin.json；其他电脑自行通过环境变量配置，未配置时集成测试明确跳过，不能声称全部验收通过。

DeepSeek Key 仅放 web/.env 的 DEEPSEEK_API_KEY，不放客户端、VITE变量或Git。未配置时业务仍可运行，小康提示未开通。当前默认模型以 .env.example 为准。问答只发送用户确认的文字，不自动上传数据库查询结果或档案。

详细见 [启动](../docs/setup.md)、[后台契约](../docs/admin-contracts.md)、[移动契约](../docs/mobile.md)、[发布验收](../docs/release-1.3.0.md)。
