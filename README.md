# 智慧养老系统 · v1.0.0

统一仓库：https://github.com/Uncilantro/SmartEIderlyCare

本仓库整合知颐Web演示端和社区智慧养老鸿蒙App。原Gitee仓库作为历史来源，后续协作使用本仓库。项目用于课程演示，使用虚构样本。

## 目录与运行

| 目录 | 内容 | 启动 |
|---|---|---|
| web/ | React前端、Node.js后端、SQLite结构及示例库 | Node.js 22.13+的22.x，执行下方命令 |
| harmony/ | ArkTS/ArkUI鸿蒙App源码及SQL设计文件 | DevEco打开该目录，选择API20模拟器运行 |
| docs/ | 协作知识库、接口、任务交接和成员接手提示词 | 从docs/README.md开始 |

```powershell
New-Item -ItemType Directory -Force D:/Projects | Out-Null
git clone https://github.com/Uncilantro/SmartEIderlyCare.git D:/Projects/SmartEIderlyCare
cd D:/Projects/SmartEIderlyCare/web
npm ci
npm run build
npm start
```

打开 http://127.0.0.1:3001/ 。开发模式使用npm run dev。

鸿蒙端当前配置适配本机DevEco 6.0 / API20，已完成编译、模拟器安装与Ability启动。原交付的6.1.1/API24配置位于harmony/compatibility/api24，恢复方法见该目录说明；API24未在本机验证。签名和SDK路径由每位成员本机配置，不随仓库共享。

## v1.0.0边界

- Web使用Node.js API和SQLite；鸿蒙App目前使用Preferences持久化，database中的SQL是设计文件，并未自动建库。
- 两端尚未通过后端共享数据；不能把本版本描述为已完成App与Web数据库联通。
- Web角色切换、设备和通知是演示；App本地演示登录不等于服务端鉴权。无真实医疗设备、短信或支付接入。
- 鸿蒙演示账号elder / 123456、family / 123456、admin / 123456，仅用于本地虚构样本。
- Web的zhiyi.sqlite为各自运行库，不提交；示例库demo-seed.sqlite随仓库提供。不同电脑的数据不会自动同步。

## 协作入口

先读[知识库](docs/README.md)、[成员与AI接手指南](docs/join.md)和[任务交接](docs/handoff.md)。AI先读[AGENTS.md](AGENTS.md)。

当前仓库属于个人账号Uncilantro，不属于Organization。写入协作需要所有者邀请成员的GitHub用户名；有独立组织时，再由管理员发组织/团队邀请。克隆仓库不会自动加入组织。

Web图标许可见web/PHOSPHOR-LICENSE.txt；当前没有为整个项目新增开源许可证。原始来源说明见各端README。
