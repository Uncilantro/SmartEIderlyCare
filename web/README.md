# 知颐 智慧养老健康平台

## 当前开发版：管理员后台

演示联调可执行 `npm run demo`，访问 http://127.0.0.1:3309/ 。使用独立 .local/integration.sqlite，首次建立 demo_admin、demo_elder、demo_child，初始密码 DemoCare2026!。常规 npm start 无默认账号。完整运行及已验证边界见[双端联调](../docs/mobile.md)。

Web 是管理员专用 CMS，六个页面：后台概览、账号与绑定、老人档案、身体指标记录、食谱内容、操作日志。食谱支持草稿、编辑、发布和下架，已发布适用内容在 App 同步。移除前台角色切换、设备、模拟上报、旧预警处置及清库入口；App 已接入[移动接口](../docs/mobile.md)。

在本目录执行 npm ci、npm run build、npm start，访问 http://127.0.0.1:3001/ 。首次访问创建自己的管理员（账号3—32位、密码10—128位，无默认密码）。老年端/子女账号不能登录后台。开发仍使用 npm run dev。管理员可以管理账号、重置密码、启停与绑定，不能查看原密码。

数据库仍为database/zhiyi.sqlite；启动增量执行database/admin-schema.sql、mobile.sql、recipes.sql，不清空原数据。新数据库不再复制demo-seed.sqlite，只初始化虚构档案及指标，不初始化硬件或通用账号。DB_PATH可指定独立数据库；不要把实际账号/密码或运行库提交Git。

测试：npm test（临时库、自动清理，不操作个人运行库）。新接口见 [后台契约](../docs/admin-contracts.md)，新需求见 [软件需求说明书v1.1.0](../docs/requirements.md)。管理页面可查询现有指标；App 支持指标录入、用药提醒、参考食谱和自动老年模式，小康语音助手延后。

当前只绑定本机127.0.0.1，非公开部署方案。身体指标最多显示最近200条，日志最多100条，页面提供手动刷新。管理员登录采用会话Cookie，密码scrypt哈希；无自助忘记密码流程，管理员可为其他账号重置密码。

## v1.0.0 发布历史（以下入口与接口不再适用于开发版）

根据课程项目《智慧养老系统软件需求说明书》制作的本地全栈演示版。`src/` 是 React 前端，`server/` 是 Node.js API，`database/demo-seed.sqlite` 是随仓库提供的 SQLite 示例库。首次运行时会复制为 `database/zhiyi.sqlite`，后续操作写入该运行库。演示人物和监测数据均为虚构。

## 一键运行

需要 Node.js **22.13 或更新的 22.x 版本**。进入仓库的 `web/` 目录执行：

```bash
npm install
npm run build
npm start
```

打开 `http://127.0.0.1:3001/`。`npm start` 同时提供构建后的前端页面和 `/api` 接口，数据库首次运行时自动创建并写入演示记录。Windows 也可双击 `启动演示.bat`，脚本会安装依赖、构建并启动服务。

开发模式执行 `npm run dev`，前端通常位于 `http://127.0.0.1:5173/`，后端位于 `http://127.0.0.1:3001/`。Vite 将 `/api` 请求转发到后端。

## 文件结构

| 路径 | 内容 |
|---|---|
| `src/` | 前端页面、样式、演示初始数据及预警判定逻辑 |
| `server/server.mjs` | HTTP API、数据校验、静态页面服务 |
| `database/schema.sql` | 老人档案、设备、监测、预警、通知与设置的表结构 |
| `database/demo-seed.sqlite` | 可直接查看的 SQLite 示例库，包含 4 位虚构老人 |
| `database/zhiyi.sqlite` | 首次启动时生成的运行库，不提交 Git |
| `dist/` | 已构建页面，`npm start` 直接提供该目录 |
| `预览截图/` | 桌面和手机页面截图 |

## 已打通的流程

- 查看健康监测和历史趋势，按老人筛选，导出 CSV。
- 模拟设备上报：后端验证设备绑定、授权和数值范围，保存监测记录，按规则生成预警，并建立模拟通知记录。
- 查看预警、填写备注、标记跟进或完成处置；结果写入数据库。
- 新增老人档案、模拟设备在线状态、调整预警阈值；刷新或重启服务后记录仍保留。
- 查看基于监测记录生成的健康摘要。
- 切换演示角色查看相应页面，启用大字号与语音播报。
- 点击侧栏“恢复演示数据”可将数据库恢复为初始虚构样本。

主要 API：`GET /api/health`、`GET /api/state`、`POST /api/readings`、`PATCH /api/alerts/:id`、`POST /api/elders`、`PATCH /api/devices/:id`、`PUT /api/rules`、`POST /api/reset`。

## 当前边界

这是课程演示系统。角色切换只控制前端展示，尚无账号登录或服务端授权；数据库也没有健康数据加密。可穿戴设备、短信、APP 推送和社区医疗接口尚未真实接入，设备状态与通知结果均为模拟。请勿输入真实个人健康资料，不能用于实际医疗判断或预警值守。

界面参考用户提供的 `taste-skill-main/skills/soft-skill`。图标采用 [MIT 许可的 Phosphor Icons](https://github.com/phosphor-icons/react)；模块划分参考过 [CareNest Admin](https://github.com/eldhoaby/CareNest-Admin)，没有复制其源码或素材。
