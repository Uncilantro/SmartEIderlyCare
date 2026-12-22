# 智慧养老系统 · v1.3.0

[v1.3.0 版本说明](docs/release-1.3.0.md) · [Windows 启动说明](docs/setup.md)

角色只有老人、子女、系统管理员。老人和子女使用鸿蒙 App，管理员使用 Web CMS 管理账号、密码、绑定、档案、指标及食谱。两端通过 Node.js API 共享 MySQL 数据。首次启动仅初始化管理员，管理员可导入 12 篇饮食科普。

App 支持手工指标录入、每日分时用药计划与本人打卡、已发布参考食谱、自动大字模式，以及首页小康语音/文字助手。小康支持查询历史指标和食谱、准备指标草稿并经确认保存；对话按账号和老人隔离。Core Speech Kit 负责 ASR/TTS，DeepSeek 由后端调用。食谱支持按栏目和关键词检索，点击卡片进入大字详情，每批最多 5 篇。

| 目录 | 内容 |
|---|---|
| web/ | React/Vite CMS、Node.js API、MySQL 建表定义与测试 |
| harmony/ | ArkTS/ArkUI App，默认 DevEco 6.0 / API20，保留 API24 配置 |
| docs/ | 需求、接口、启动及协作交接 |

先按[启动说明](docs/setup.md)配置 MySQL 与 web/.env，再在 web 执行：

```powershell
npm ci
npm run build
npm start
```

默认访问 http://127.0.0.1:3001/ ，Web 仅允许固定账号 `admin` 登录。启动前在本机 `web/.env` 设置 `CARE_ADMIN_PASSWORD`（10 到 128 位），启动时同步密码并使旧密码对应的会话失效。请勿提交 .env。App 登录页可点“注册账号”选择身份。老人注册时建立本人档案，在“我的”生成并复制绑定码。子女可在注册时或登录后凭码绑定，无需管理员审核。App 联调见[移动接口与运行](docs/mobile.md)。本机当前端口与验收见[交接记录](docs/handoff.md)。

当前唯一业务数据库定义为 [mysql.sql](web/database/mysql.sql)。App 不保存 Preferences、SQLite、离线健康记录或持久登录令牌。旧私人运行库不会自动导入；备份文件保持离线，不参与新运行。Git 仅同步代码和表结构，不同步个人数据库、密码、签名或健康资料。

统一仓库：[GitHub](https://github.com/Uncilantro/SmartEIderlyCare)。组员用个人分支和 PR 协作，先读 [AGENTS.md](AGENTS.md)、[知识库](docs/README.md)、[需求说明书](docs/requirements.md)和[任务交接](docs/handoff.md)。旧 Gitee 已停用。Web 图标许可见 web/PHOSPHOR-LICENSE.txt。

变更与验收：[CHANGELOG](CHANGELOG.md)、[v1.3.0](docs/release-1.3.0.md)。历史发布说明仅描述各自版本，不作为当前启动依据。
