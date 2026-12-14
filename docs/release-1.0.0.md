# v1.0.0 发布与验证记录

发布日期：2026-12-15。统一仓库：Uncilantro/SmartEIderlyCare；分支main；标签v1.0.0。

## 内容

整合web前端、Node.js后端、SQLite建表定义及虚构示例库，harmony鸿蒙客户端及数据库设计SQL，原需求文档和协作知识库。保留GitHub原初始提交。个人数据库、SDK路径、签名、依赖缓存和构建缓存不上传。

## 实际验证

- Web：Windows / Node.js v22.14.0，npm ci成功，依赖审计0漏洞；npm run build成功（Vite7.3.7）。
- Web：临时3301端口启动本地后端；GET /api/health返回ok=true，GET /api/state返回七个数据字段，首页HTTP200。运行库独立生成并被Git忽略。
- 鸿蒙：此前在本机英文路径副本使用DevEco6.0 / API20完成assembleHap、hdc安装及EntryAbility启动；本次逐个比对仓库所有ArkTS .ets文件，均与该实测副本一致，默认构建配置沿用该副本。
- 鸿蒙尚未完成人工登录及各业务页面遍历；原交付提及的41项业务测试未在本次迁移重新执行。API24配置未在本机验证。其他Windows电脑需自行验证环境。

- 远程已有harmonyos-app分支（61bc2f6），11个ArkTS源码文件与本次整合内容一致；该分支保留不改写，后续统一从main协作。

## 当前限制

鸿蒙通过Preferences存储本地数据，没有接入Web后端。两端未共享数据库。SQL设计文件不等于App已自动建库。无真实设备、短信、支付或统一服务端鉴权。本版本为课程演示基础版本。

建议组员将仓库克隆到英文路径D:/Projects/SmartEIderlyCare；DevEco打开harmony目录，各自配置SDK和签名。按docs/join.md接手，不分享账号凭证。
