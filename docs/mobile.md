# 知颐 · 鸿蒙端联调

## v1.3.0 食谱阅读

用户点击卡片进入独立详情视图，系统返回键或返回按钮回到原列表。顶部下拉刷新第一页，滑到底或点加载更多按 nextCursor 追加。移动端 recipes 每次最多 5 篇，省略 limit 或传 0 取 5 篇，传入 1 至 30 的整数时按不超过 5 篇返回。失效游标返回 409，需刷新。仅展示获授权且匹配档案的已发布文章。


## 小康自动听写纠错

POST /api/mobile/voice-correct 提交 elderId、message，要求有效移动会话和当前老人授权。App 在停止听写后自动请求，无需确认。服务器只将候选错词、固定上下文词和数值占位符发给 DeepSeek。模型选择候选序号，服务器按原文位置替换，不接受自由改写。返回 text、changed 和可选 unavailable。无候选直接保留，失败允许使用原文。此请求不存聊天、不写指标。用户主动发送问题与保存草稿仍走各自独立接口。

## 文章插画

文章接口返回 cover 图库键，空串表示不配图。客户端通过 /ui/guides/{cover}.jpg 加载。管理员保存时省略 cover 则保留原设置，空串移除封面。新表 recipe_covers 存放显式选择，原文章不需回填；回退可保留该表。

## 食谱与健康科普

食谱页只读，按栏目或关键词检索。下拉刷新、上滑到底或点按钮加载更多。POST /api/mobile/recipes 接受 elderId、category、query、cursor、limit，每页 5 条。返回 recipes 与 nextCursor，空串表示到底。未传 limit 时兼容旧版。列表只展示已授权老人匹配的已发布文章。小康查询三餐时跳过纯科普。

## 语音与绑定码验收

点按开始，再点结束。开始后等待 5 秒再说话，中途停顿后继续说，检查是否保持录音。手动结束保留 380 毫秒采音时间，等待识别结果。检查取消或失败后原输入是否保留。口述“高压一百二十八，低压八十二”应可校对为“高压128，低压82”，可还原原文。

在“我的”生成绑定码后，复制前重新核验。撤销后旧码不能用于新绑定，既有关系保留。

当前1.2.0使用真实MySQL；App无Preferences、SQLite、默认账号或演示样本。启动以[setup.md](setup.md)为准，表定义为[mysql.sql](../web/database/mysql.sql)。本机Web端口3309，设备3001映射电脑3309，首次业务库为空。App 登录页可点“注册账号”选择身份。老人注册时建立本人档案，在“我的”生成并复制绑定码。子女可在注册时或登录后凭码绑定，无需管理员审核。令牌仅存内存，聊天与业务记录持久化在MySQL。

## 移动接口

接口位于 web/server/admin.mjs，独立于 Web 管理员 Cookie。路径前缀 /api/mobile/，统一 POST JSON。除 register 和 login 外发 Authorization 请求头，值为 Bearer 加空格和登录响应中的 token。令牌仅保存在客户端内存，服务端存摘要，有效期 24 小时。退出清除令牌。服务端每次复核账号、绑定与授权。

| 操作 | 输入 | 结果 |
|---|---|---|
| register | username、password、displayName、role，老人另传 profile，子女可选 code | 201 返回 ok、username、role，随后登录 |
| invite | 老人本人登录后传 elderId | code、expiresAt，15 分钟有效 |
| bind | 子女登录后传 code | ok、elderId，刷新 state 后即可照护 |
| login | username、password | token、role、name，仅 elder 和 family |
| state | elderId 可省略，默认首个关联对象 | list、id、day、consent、history、records、plans。无授权不返健康内容 |
| record | elderId、key，至少一个有效指标 | heart、systolic 与 diastolic 成对、oxygen、temp、glucose。未测留空，时间取服务端接收时间 |
| plan | elderId、key、name、dose、times | 每日计划，时点如 08:00,20:00，最多六个 |
| toggle | elderId、planId、active 布尔值 | 暂停或恢复 |
| take | elderId、planId、day、slot | 仅老人本人，按北京时间当天及具体时点去重 |
| logout | 空对象 | 撤销移动会话 |

注册仅接受 elder 或 family。老人 profile 包含 age、sex、contact、可选 phone 和 consent=true。账号、档案、绑定及审计在同一事务写入。子女可暂不绑定，若填写无效码则整次注册回滚。绑定码为 12 位十六进制，输入时忽略大小写、空格和短横线。MySQL 只存摘要，重新签发覆盖未使用的码。已使用的码仅允许仍保有关系的同一账号在有效期内重试。复制按钮将码写入本设备剪贴板，不读取原剪贴板内容。

指标和用药写入成功返回 ok，再请求 state。record、plan 的 key 在同一账号和老人下标识一次提交，重试沿用原键，不同输入必须换键。mysql.sql统一定义会话、指标、用药及all_readings视图；视图只读取当前measurements。时间统一UTC，查询日期按北京时间。App 取最近 60 条，Web 取最近 200 条。没有 App 清库或设备接口。

## 验收边界

- 老人和子女可代管同一档案的指标及用药计划。仅老人能确认已服。每日计划支持新增与暂停恢复，修改用法可先暂停旧计划再新建。尚无自定义起止日期、历史修改和漏服推送。
- 老人手机通过系统代理提醒按时点重复安排，同一时间合并提醒。系统授权、计划保存和已服确认互相独立。计划变更依赖老人 App 再次同步，前台约每分钟刷新，也可在“我的”手动刷新。关闭 App 时没有服务端推送。退出会取消本机提醒。系统提醒开关未做跨登录偏好保存，重新登录存在有效计划时会重新安排。实际锁屏送达、跨日与真机后台行为待验收。
- 食谱由管理员在 CMS 创建、发布或下架，通过 recipes 接口下发。无标签为通用模板，有标签则按档案慢性病关键词匹配任一标签；不依据指标数值自动诊断，不含过敏过滤或大模型生成。页面固定提醒仅供参考；基于具体指标的个性化规则仍待完善。小康语音与数据助手见下节。
- 老版管理、硬件、服务和账单界面已退出新版导航。旧本地仓储与过期数据库设计文件已移除。字体及图标许可见 harmony 下 NUNITO-LICENSE.txt 和 PHOSPHOR-LICENSE.txt。

## CMS 食谱同步（2026-12-15）


## 首页小康

- ASR使用 [鸿蒙 Core Speech Kit](https://developer.huawei.com/consumer/cn/doc/harmonyos-references/hms-ai-speechrecognizer/)，中文离线引擎 language=zh-CN、online=1；StartParams.extraParams.recognitionMode=0，内置录音，不自行伪造识别结果。
- module.json5声明MICROPHONE与使用理由，点击时动态申请。Voice.ets管理会话、取消、结束、超时和引擎释放；生命周期与对象切换清理录音。模拟器可能缺少语音能力或模型，识别质量需支持该能力的真机验证。
- POST /api/mobile/assistant，Bearer移动会话，请求 {elderId,message}，message为1～800字；成功 {answer,truncated}。仅已授权绑定对象；单账号每分钟6次、一个在途请求，权限撤销后不回传答案。401失效、403无绑定/授权、409正在回答、429限流、503未配置/额度异常、502上游错误、504超时。
- 发送经用户确认的文字；不自动附带档案或查询结果，不保存录音。聊天按账号与老人保存MySQL，模型只解析当前完整问题。指标先准备草稿，经用户确认后由后端写入；切换老人/账号清除客户端显示并忽略迟到响应。
- 后端读取web/.env：复制.env.example后设置DEEPSEEK_API_KEY和可选DEEPSEEK_MODEL，再重启服务。默认模型deepseek-flash按2026-12-15的 [DeepSeek官方文档](https://api-docs.deepseek.com/) 配置，端点固定https://api.deepseek.com/chat/completions。
- 后端30秒超时，App35秒；无Key时提示尚未开通。TTS已接入，实际声音质量待真机；真实DeepSeek已在此前独立联调验证，不使用测试伪答案代替生产响应。

## v1.2.0 数据助手契约

assistant接口仍为POST {elderId,message}，成功响应 {answer,truncated,draftId?,draftSummary?}。DeepSeek JSON动作只允许chat/read_records/read_recipes/prepare_record，不接受模型提供SQL或目标老人ID。读取真实数据时不再只返回泛化知识。

新增POST /api/mobile/assistant-confirm {elderId,draftId}，移动Bearer认证，返回{ok:true}；确认重复幂等。未找到/属于他人404、过期409、关系/授权不满足403、会话失效401。草稿payload由服务器保存，客户端无法修改待存值。草稿保存在MySQL assistant_drafts表，确认与指标写入在同一事务。

record与草稿确认共用measurementValues校验；用户明确提供的数字才可准备录入。记录时间取确认时服务端时间。查询默认10条、最多30条，日期范围采用北京时间；食谱只返回适用发布内容，最多10份。Key仍仅后端环境。查询结果不自动交给DeepSeek，仅模型解析所需的当前提问出站。一次请求只处理一个动作。

## 账号聊天与语音交互（2026-12-15，1.2.0后续完善）

- 新增assistant_messages表，主键seq及id，account_id/elder_id双维度隔离。当前绑定及资料授权通过后，assistant-history返回当前账号在当前老人下最近40条消息；管理员/其他账号不可读取，撤销关系或授权立即拒绝。
- assistant成功后原子保存用户问题和助手回复；确认指标成功追加保存结果，重复确认不重复追加。退出不删除历史，重新登录可读取本人历史；UI切换对象/账号会先清空缓存、草稿与音频，迟到响应被丢弃。
- POST assistant-clear {elderId}清空本账号此对象的消息及未确认草稿，不删除健康指标，不影响别的账号；有问答进行时返回409，避免清空后旧请求重新写入。
- 模型仍只解析每次输入的完整问题，聊天记录用于服务端存储和App展示，不自动把历史健康数据交给模型，不提供跨轮补齐录入数值。
- Core Speech Kit 使用长语音模式，停顿只分句，取消应用层静音计时和 30 秒上限。设备中断或离开页面仍会停止录音。
- 保留 160/144 大按钮。点按开启，再点结束。手动结束预留 380 毫秒尾音。区分临时和最终子句，保留非空结果。使用 [Core Speech Kit 会话热词](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/hms-ai-speechrecognizer/) 辅助识别健康词汇。录音文字仍需用户确认发送。
- 音频提示由本机PCM短音生成，开始提示在录音前播放，结束提示在引擎释放后播放，避免自己录到提示音；不持续播放干扰用户说话。VAD人声触发动画波形，不冒充真实音量仪表。
- 回答支持Core Speech Kit TTS，默认自动朗读普通回答，可开关、逐条朗读和停止。待保存草稿不自动朗读以免误认为已保存。长回答朗读前1500字符，45秒上限；退后台/切换/开始录音会停止朗读，设备不支持时保留文字。
