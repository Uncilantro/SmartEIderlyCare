# 智慧养老项目知识库

当前版本 1.3.0；默认分支main，统一使用[GitHub](https://github.com/Uncilantro/SmartEIderlyCare)，旧Gitee停用。

角色：老人、子女、系统管理员。App服务前两者，Web仅管理员CMS。当前数据库为MySQL，双端通过同一后端共享业务数据，已移除本地持久化和演示数据入口。首次空库无默认账号。

推荐阅读顺序：

1. [项目现状](project.md)和[需求说明书](requirements.md)。
2. [启动及跨电脑协作](setup.md)。
3. [接口与数据库总入口](contracts.md)、[CMS契约](admin-contracts.md)、[移动接口](mobile.md)。
4. [任务交接](handoff.md)、[成员与AI接手](join.md)。
5. [当前验收与变更](release-1.3.0.md)，历史发布见release-1.1.0.md及release-1.0.0.md。

AI先读根目录[AGENTS.md](../AGENTS.md)。历史任务条目保留当时情况，当前运行以setup、contracts和最新交接为准。需求中的规划不等于已实现。

Git同步代码、需求和表结构，不同步个人数据库、运行进程、密码、签名或私人聊天。修改前检查git status并保留未提交工作；个人分支+PR评审，不自动清库、强推或合并。
