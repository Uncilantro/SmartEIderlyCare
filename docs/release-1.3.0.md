# 知颐智慧养老系统

## v1.3.0 双端与食谱阅读

- 整合原 v1.1.0 分支及本地 v1.2.0 开发成果。旧 harmonyos-app 的旧目录已在 v1.0.0 迁入 harmony，旧 API24 工具链配置保存在 harmony/compatibility/api24。保留迁移后的结构，避免根目录出现第二套工程。
- 移动端新增食谱详情、保留列表位置、每批最多 5 篇、下拉刷新与触底加载。扩展卡片、筛选和阅读栏的半透明效果。系统管理员在 Web 发布，移动端只读。
- 双端使用 Node.js 和 MySQL。含老人注册建档、子女绑定、指标、用药确认、固定管理员、图文科普、按账号和档案隔离的小康助手。Core Speech Kit 语音识别支持点击启停，指标需确认后保存。
- 安装前先备份已有业务库。按 docs/setup.md 配置本地 MySQL 和管理密码，web 下运行 npm ci、npm run build、npm start。旧 SQLite 不会自动导入。未配置模型密钥时不能验证在线对话。
- 本机 npm test 23 项通过（含分页断言），Web 构建通过，DevEco API20 debug assembleHap 成功，未签名。尚需真机验证语音、通知、详情返回位置、玻璃效果与滑动手势。
