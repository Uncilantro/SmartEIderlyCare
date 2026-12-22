# 组员与AI接手指南

当前产品角色只有老人、子女、系统管理员。前两者使用 App，系统管理员使用 Web。开发前阅读[移动端需求](requirements.md)和[后台契约](admin-contracts.md)。

## 账号和权限

当前地址属于个人账号Uncilantro，并非GitHub组织。公开仓库可以直接克隆；需要直接推送时，将自己的GitHub用户名交给所有者，由所有者在仓库Settings → Collaborators发送邀请，成员接受邀请后生效。没有写入权限时使用Fork和Pull Request。

若另有Organization，由组织管理员通过People邀请，并为相应Team配置仓库权限；仅发提示词、克隆代码或关注账号都不会自动加入组织。AI不能代替你接受个人账号邀请，不共享密码或Token。

## 可直接转发的提示词

```text
我们在Windows电脑上共同开发智慧养老系统，统一GitHub仓库为：
https://github.com/Uncilantro/SmartEIderlyCare.git
当前开发版本v1.2.0，已发布基线版本v1.1.0，旧Gitee不再作为日常提交入口。

如果本机没有项目，克隆到本地；已有项目则先检查remote、分支和git status，不覆盖未提交改动。确认已接受仓库所有者发送的协作者邀请；克隆不会自动加入组织，无写入权限先说明，或使用Fork+PR。

先读AGENTS.md、docs/README.md、docs/project.md、docs/setup.md、docs/contracts.md、docs/handoff.md，以及本次要修改端的README。
web是React/Vite+Node.js+MySQL，harmony是ArkTS/ArkUI App。当前App通过/api/mobile/访问后台，按docs/mobile.md配置hdc反向映射。默认鸿蒙API20，API24配置在compatibility/api24；按本机DevEco版本选择，不上传签名或SDK路径。

接到具体任务后先确认负责人、文件范围和验收条件，再从最新main创建自己的功能分支。共享文件修改前协调；不自动强推、清库、重置、合并或部署。完成后更新任务交接，写明分支/提交、修改内容、实际验证、未验证内容及下一步。通过PR交给另一人评审。

后续对接路线是App通过后端API访问数据库，和Web共享服务端数据；App不直接连接MySQL，也不使用本地业务库。先核对两端字段和权限设计再实现。

使用开源图标，不用表情替代。截图移开鼠标，不含指针及光圈。不得提交真实健康资料、密钥、私人聊天、node_modules、oh_modules、个人运行库或签名文件。
请先给出本机环境检查及接手摘要，再处理我指定的任务。
```
