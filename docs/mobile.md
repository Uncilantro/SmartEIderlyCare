# 知颐 · 鸿蒙端联调

## 一键演示联调（2026-12-15）

在 web 目录执行 `npm ci`、`npm run build`、`npm run demo`。演示服务使用 http://127.0.0.1:3309/ 和独立的 web/.local/integration.sqlite，不修改个人 zhiyi.sqlite。端口被占用时会报错，不替换其他进程。后台已在本机运行。

首次启动演示库会创建虚构账号 demo_admin、demo_elder、demo_child，初始密码均为 `DemoCare2026!`。系统管理员登录 Web，另外两个账号登录 App。后续启动沿用账号和密码，不自动重置。常规 npm start 仍由用户自行设置管理员，不创建这些演示账号。

模拟器仅连接一台时，脚本自动尝试建立设备3001到电脑3309的反向映射。已有映射时只提示核对，保留原映射。本次未连接模拟器，待连接后按下文配置映射和安装已编译 HAP。

本轮通过实际 HTTP 和 Web 构建页面的模拟 DOM 验证老人提交心率82后，Web点击刷新新增对应记录，子女查询同一老人返回同一条记录。模拟 DOM 不验证页面视觉。当前设备未连接，未重跑鸿蒙真机或模拟器实际点击。API20 assembleHap已通过。

新增mobile_requests表，将录入或计划与请求编号、内容指纹在同一事务保存。同键同内容重试返回成功，同键不同内容或跨操作复用返回409。失败的参数校验不占用请求键。移动端补充非JSON错误响应提示，401仍清除当前登录。

适用当前开发分支，DevEco 6.0 / API20。旧版 Preferences 记录仍在原存储中，新版不自动导入，也不使用旧版固定账号。Web 与 App 连接同一台电脑上的同一后端才能共享数据。只使用虚构演示资料。

## Windows 启动

1. 在 web 目录依次执行 `npm ci`、`npm run build`、`npm start`。正常服务监听 127.0.0.1:3001。已有 v1.0 运行库会增量建表，先在 Git 外备份。不要将运行库、签名或密码提交。
2. 打开 http://127.0.0.1:3001/ ，首次自行设置系统管理员。进入老人档案，为测试老人登记采集授权。在账号与绑定中创建老人账号并关联一份本人档案，再创建子女账号并关联一到多份老人档案。密码至少 10 位。系统管理员只能使用 Web。
3. 启动一个 API20 模拟器。按实际安装位置在 PowerShell 运行以下命令。端口映射只需在设备重新连接或映射不存在时建立。

```powershell
$careHdc = 'C:\Program Files\Huawei\DevEco Studio\sdk\default\openharmony\toolchains\hdc.exe'
& $careHdc list targets
& $careHdc fport ls
& $careHdc rport tcp:3001 tcp:3001
```

4. DevEco 打开 harmony，运行 entry。若工程路径含中文导致构建失败，可复制最新 harmony 到独立英文路径编译。小组成员各自配置签名。本机模拟器可运行未签名调试 HAP，真机签名未验收。
5. 用老人账号登录 App，保存一项指标，在 Web 身体指标记录页刷新并按老人查询。子女登录后可选择绑定对象。未授权时先在后台完善档案。修改账号与绑定会撤销对应会话，需要重新登录。

App 地址固定为 http://127.0.0.1:3001 ，依靠 hdc 反向端口映射。映射到测试端口时，Web 也要打开对应测试端口。用 `hdc fport ls` 核对，确认旧映射属于自己的联调后，可用 `hdc rport rm tcp:3001 tcp:旧端口号` 移除并重新映射。实际命令将旧端口号换成数字。无需把服务开放到公网。

## 移动接口

接口位于 web/server/admin.mjs，独立于 Web 管理员 Cookie。路径前缀 /api/mobile/，统一 POST JSON。除 login 外发 Authorization 请求头，值为 Bearer 加空格和登录响应中的 token。令牌仅保存在客户端内存，服务端存摘要，有效期 24 小时。退出清除令牌。服务端每次复核账号、绑定与授权。

| 操作 | 输入 | 结果 |
|---|---|---|
| login | username、password | token、role、name，仅 elder 和 family |
| state | elderId 可省略，默认首个关联对象 | list、id、day、consent、history、records、plans。无授权不返健康内容 |
| record | elderId、key，至少一个有效指标 | heart、systolic 与 diastolic 成对、oxygen、temp、glucose。未测留空，时间取服务端接收时间 |
| plan | elderId、key、name、dose、times | 每日计划，时点如 08:00,20:00，最多六个 |
| toggle | elderId、planId、active 布尔值 | 暂停或恢复 |
| take | elderId、planId、day、slot | 仅老人本人，按北京时间当天及具体时点去重 |
| logout | 空对象 | 撤销移动会话 |

写入成功返回 ok，再请求 state。record、plan 的 key 在同一账号和老人下标识一次提交，重试沿用原键，不同输入必须换键。mobile.sql 新增 mobile_sessions、measurements、med_plans、med_taken 和 all_readings 视图。旧 readings 与新增指标一起查询。Web 日期按北京时间，旧无时区时间按本地日期。App 取最近 60 条，Web 取最近 200 条。没有 App 清库或设备接口。

## 验收边界

- 老人和子女可代管同一档案的指标及用药计划。仅老人能确认已服。每日计划支持新增与暂停恢复，修改用法可先暂停旧计划再新建。尚无自定义起止日期、历史修改和漏服推送。
- 老人手机通过系统代理提醒按时点重复安排，同一时间合并提醒。系统授权、计划保存和已服确认互相独立。计划变更依赖老人 App 再次同步，前台约每分钟刷新，也可在“我的”手动刷新。关闭 App 时没有服务端推送。退出会取消本机提醒。系统提醒开关未做跨登录偏好保存，重新登录存在有效计划时会重新安排。实际锁屏送达、跨日与真机后台行为待验收。
- 食谱由管理员在 CMS 创建、发布或下架，通过 recipes 接口下发。无标签为通用模板，有标签则按档案慢性病关键词匹配任一标签；不依据指标数值自动诊断，不含过敏过滤或大模型生成。页面固定提醒仅供参考；基于具体指标的个性化规则仍待完善。小康语音助手未接入。
- 老版管理、硬件、服务和账单界面已退出新版导航。旧代码与数据库设计文件仅作历史参考。字体及图标许可见 harmony 下 NUNITO-LICENSE.txt 和 PHOSPHOR-LICENSE.txt。

## CMS 食谱同步（2026-12-15）

POST /api/mobile/recipes，Bearer 会话与 state 相同，请求 {elderId}，响应 {recipes:[{id,title,tags,breakfast,lunch,dinner,note,updated_at}]}。仅返回已授权绑定老人的适用已发布内容。每次 state 成功后更新食谱，列表清空再加载，失败显示重试提示。管理员下架后下一次刷新隐藏。
