param([string]$DataDirectory='D:/HarmonyNext/MySQLCare',[int]$Port=3307)
$mysqlProgram='C:/Program Files/MySQL/MySQL Server 9.1/bin/mysqld.exe'
if(!(Test-Path -LiteralPath (Join-Path $DataDirectory 'mysql'))){throw 'MySQL data directory is not initialized'}
$mysqlArguments=@('--no-defaults',('--datadir="'+$DataDirectory+'"'),("--port="+$Port),'--bind-address=127.0.0.1','--mysqlx=0')
Start-Process -FilePath $mysqlProgram -ArgumentList $mysqlArguments -WindowStyle Hidden
