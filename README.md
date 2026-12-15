# 智慧养老系统 · v1.1.0

## v1.1.0：鸿蒙 App 与 Web CMS 管理员端

最新范围见 [软件需求说明书 v1.1.0](docs/requirements.md)。Web 已改为管理员后台：首次访问设置自己的管理员账号（无默认密码），管理账号/密码/启停、老人与子女绑定、档案与指标查询。App 已实现老年模式、分时用药提醒和参考食谱，启动见[鸿蒙联调](docs/mobile.md)，子女仅管理绑定老人的资料。删除硬件需求；小康语音助手延后。

本版本同时包含移动端、Web CMS、Node.js 后端和 SQLite 增量建表脚本。新增食谱内容创建、编辑、发布与下架，已发布适用内容同步到 App；双端使用青绿暖白与玻璃效果，并接入项目 UI 素材。详细变更见 [CHANGELOG](CHANGELOG.md) 和 [v1.1.0 发布说明](docs/release-1.1.0.md)。当前启动与验收见 [web/README.md](web/README.md)。

最新需求以 [软件需求说明书](docs/requirements.md) 为准；根目录原 Word 文档为旧版历史，不代表 v1.1.0 已实现范围。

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
git clone --branch v1.1.0 https://github.com/Uncilantro/SmartEIderlyCare.git D:/Projects/SmartEIderlyCare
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
