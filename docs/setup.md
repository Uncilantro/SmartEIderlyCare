# 启动与跨电脑协作

## 当前开发版 Web 后台

在 web 执行 npm ci、npm run build、npm start，访问 http://127.0.0.1:3001/ 。没有管理员时页面提示创建首位管理员；账号3—32位，密码10—128位，之后仅管理员可进入后台，无默认密码。开发模式仍使用 npm run dev，建议保持 Vite 5173 端口。

旧 /api/state、设备、模拟上报、规则写入与 /api/reset 已移除；以下恢复演示数据说明仅指 v1.0.0 历史。新接口见 contracts.md。DB_PATH 可指定独立 SQLite（用于测试/隔离联调），默认仍为 web/database/zhiyi.sqlite；启动只增加后台表，不删除旧数据。新库只初始化虚构档案和指标，无默认账号或设备样本。

后台只监听127.0.0.1，模拟器按[鸿蒙联调](mobile.md)配置反向映射，未部署公网。测试在 web 执行 npm test，自动使用并清理系统临时目录的独立数据库，不使用个人运行库。

## 新电脑取得项目

每人使用自己的 GitHub 账号，由仓库管理者分配权限，不互传密码或Token。

```powershell
New-Item -ItemType Directory -Force D:/Projects | Out-Null
git clone https://github.com/Uncilantro/SmartEIderlyCare.git D:/Projects/SmartEIderlyCare
cd D:/Projects/SmartEIderlyCare/web
node -v
npm ci
npm run build
npm start
```

沿用仓库运行要求：Node.js 22.13或更新的22.x版本，需要支持node:sqlite。npm ci使用现有package-lock.json安装依赖。上述流程依据已有脚本整理，本次未在另一台电脑实测。

浏览器打开 http://127.0.0.1:3001/ 。终端保持开启，Ctrl+C停止。Windows也可使用web/启动演示.bat。

开发时在web执行npm run dev，同时启动后端和Vite。前端通常为5173端口，冲突时以终端输出为准；/api由Vite转发到本机3001。npm start使用dist，改完前端后需要重新build才能看到变化。

## 两台电脑的数据与地址

建议各自启动完整项目，用相同提交和演示样本复现问题。127.0.0.1指向各自电脑，不是另一位成员的电脑。

现有后端和Vite均只绑定本地地址，直接发送本机URL不能让对方访问。需要共享在线环境时，另开部署任务，确定服务器、认证及数据库，不将当前无认证原型直接暴露公网。

| 文件 | 是否共享 |
|---|---|
| database/schema.sql | 共享建表定义 |
| database/demo-seed.sqlite | 共享虚构示例库 |
| database/zhiyi.sqlite | 各自首次运行生成，已被Git忽略 |

同步代码不会同步两边新增的老人和预警。不要合并或覆盖对方的SQLite运行库；复现问题应提供虚构输入、操作步骤、预期和实际结果。统一示例数据需单独评审种子库或初始化代码变更。

“恢复演示数据”和POST /api/reset会清空当前运行数据并恢复样本，仅在该环境数据可丢弃时使用。

## 每次开发

先确认工作区清洁；已有未提交改动先妥善保存，不直接覆盖。以下分支名为示例。

```powershell
git status
git switch main
git pull --ff-only origin main
git switch -c feature/chenhaozheng-alert-filter
```

登记任务、负责人、拟修改文件和验收条件，再开发。完成后逐个暂存本任务文件、提交并推送自己的功能分支，创建GitHub合并请求，由另一位成员检查后合并。团队确认此流程后采用。

```powershell
# 按实际修改选择文件，不无差别暂存全部目录
git add docs/handoff.md
git commit -m "docs: 更新任务交接"
git push -u origin feature/chenhaozheng-alert-filter
```

pull不能快进时先检查分叉，不使用强制推送或reset --hard覆盖同伴成果。主分支合并后，大家在清洁工作区更新代码，并重新安装必要依赖、构建。

## 常见排查

- node:sqlite报错：核对node -v及实际Node路径。
- 端口冲突：确认占用服务，避免随意结束其他进程；开发代理默认指向3001。
- 页面旧：重新build，确认不是打开旧交付包。
- 数据不同：先比对提交号，再确认运行样本；个人数据库不自动同步。
- 接口报错：交接状态码、脱敏请求和后端输出。
