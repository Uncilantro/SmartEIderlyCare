# 知颐 智慧养老健康平台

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
