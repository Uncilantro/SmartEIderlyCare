import fs from 'node:fs';import path from 'node:path';import {fileURLToPath}from'node:url';import{spawnSync}from'node:child_process';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
if(fs.existsSync(path.join(root,'.env')))process.loadEnvFile(path.join(root,'.env'));
const local=path.join(root,'..','.local/mysql-admin.json');
if(fs.existsSync(local)){const c=JSON.parse(fs.readFileSync(local));process.env.TEST_DB_ADMIN_USER=c.user;process.env.TEST_DB_ADMIN_PASSWORD=c.password}
const result=spawnSync(process.execPath,['--test','test/assistant.test.mjs','test/white.test.mjs','test/mysql.test.mjs'],{cwd:root,env:process.env,stdio:'inherit',windowsHide:true});process.exit(result.status??1);
