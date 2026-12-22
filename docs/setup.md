# 启动与跨电脑协作

## 食谱与健康科普

新环境启动后，由固定管理员在“食谱与科普”点击“导入默认科普”发布 12 篇内置内容。重复导入不修改已有文章。移动端仍需要登录并关联已授权档案。

当前版本为1.3.0。Node.js 22.13+的22.x，MySQL 8.0+（本机9.1），鸿蒙默认DevEco6.0/API20。当前数据库是 MySQL；DB_PATH、SQLite及 npm run demo 已停用，无样本和默认密码。

## 数据库与后端

1. 安装并启动 MySQL。通过 Navicat 或 MySQL 客户端创建空库 smart_elderly_care，字符集 utf8mb4、排序规则 utf8mb4_unicode_ci。
2. 创建专用数据库用户，授权此业务库；应用不使用 root。自动建表需此库的建表/建视图及读写权限，不需要全局管理权限。
3. 复制 web/.env.example 为 web/.env，填写 DB_HOST、DB_PORT、DB_NAME、DB_USER、DB_PASSWORD。需要TLS时填写受信CA文件路径 DB_SSL_CA。密钥仅存在本机忽略文件。
4. 在 web 执行 npm ci、npm run build、npm start。默认 http://127.0.0.1:3001/ ，开发模式 npm run dev，Vite 5173代理后端3001。
5. Web 仅允许固定账号 `admin` 登录。启动前在本机 `web/.env` 设置 `CARE_ADMIN_PASSWORD`（10 到 128 位），启动时同步密码并使旧密码对应的会话失效。请勿提交 .env。App 登录页可点“注册账号”选择身份。老人注册时建立本人档案，在“我的”生成并复制绑定码。子女可在注册时或登录后凭码绑定，无需管理员审核。首次初始化仅配置管理员，食谱需管理员创建并发布后才可被App查询。

数据库不存在或不可用会阻止启动，不自动创建样本或切换数据库。建表以 web/database/mysql.sql 为准；旧库不自动迁移或导入。个人旧文件和备份不删除、不参与运行。跨电脑共享数据必须配置为同一已授权后端，复制源码不等于同步数据库。

## 本机当前运行（2026-12-15）

本机原MySQL91服务未改动；因当前进程无服务启动权限，使用已安装的 mysqld 在独立目录 D:/HarmonyNext/MySQLCare 启动实例，地址127.0.0.1:3307。数据库 smart_elderly_care，应用用户 care_app。密码在本机 web/.env，管理凭据在Git忽略的.local/mysql-admin.json，均不上传。首次建库不写入样本，已有账号保留。

重新启动此已初始化实例可在 web 执行：

```powershell
./scripts/start-mysql.ps1
$env:PORT='3309'
npm start
```

先确认3307未被已有实例占用，不重复启动。本脚本只启动实例，不初始化数据目录、不创建用户或重置密码。Web当前访问 http://127.0.0.1:3309/ ，App设备3001映射电脑3309。关闭本轮终端/电脑后需重新启动服务。

Navicat已打开；如需查看，手动新建MySQL连接，主机127.0.0.1、端口3307、用户care_app，密码从本机.env填写，TLS使用同一CA。Navicat窗口已打开不等于自动保存了连接或密码。

## 鸿蒙

DevEco打开harmony并选择API20模拟器。SDK及签名各自配置，不提交。在PowerShell按实际路径执行：

```powershell
$careHdc='C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe'
& $careHdc list targets
& $careHdc fport ls
& $careHdc rport tcp:3001 tcp:3309
```

最后一条适用于本机3309；后端使用默认端口时改为tcp:3001。先核对已有映射，不覆盖其他任务的映射。App地址固定127.0.0.1:3001。运行 entry 后可直接注册或使用已有老人、子女账号登录。

## 验证和协作

npm test：4项模型适配单测+1项真实MySQL隔离库集成测试。集成测试需要可创建/删除测试数据库的独立测试管理凭据 TEST_DB_ADMIN_USER / TEST_DB_ADMIN_PASSWORD；本机自动读取忽略的.local/mysql-admin.json。未配置时该项明确跳过。测试创建care_test_*空库，写入测试夹具并在结束后删除，不使用业务库。生产运行不使用测试规划器或夹具。

修改前检查git status、分支和remote，保留未提交修改。每人个人分支+PR，不强推、不覆盖他人库，不同步真实健康数据和凭据。共享接口变动更新contracts/mobile/admin-contracts及handoff；需要对比问题时提供脱敏操作步骤和错误，不能提交运行库。发布前再次核查.env、签名和数据库文件未进入暂存区。

常见问题：页面旧需重新build；数据库报错核对MySQL进程/端口/授权/TLS；App连接失败检查设备映射和后端；401需要用有效账号重新登录。日志不得输出密钥或含健康内容的SQL参数。
