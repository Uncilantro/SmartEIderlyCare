@echo off
chcp 65001 >nul
cd /d "%~dp0"
where node >nul 2>nul
if errorlevel 1 (
  echo 需要先安装 Node.js 22.13 或更新的 22.x 版本。
  pause
  exit /b 1
)
if not exist node_modules (
  call npm install
  if errorlevel 1 (
    echo 依赖安装失败。
    pause
    exit /b 1
  )
)
call npm run build
if errorlevel 1 (
  echo 前端构建失败。
  pause
  exit /b 1
)
start "" http://127.0.0.1:3001/
call npm start
pause
