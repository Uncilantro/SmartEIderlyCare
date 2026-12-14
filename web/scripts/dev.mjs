import { spawn } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const server=spawn(process.execPath,[path.join(root,'server/server.mjs')],{cwd:root,stdio:'inherit'});
const vite=spawn(process.execPath,[path.join(root,'node_modules/vite/bin/vite.js')],{cwd:root,stdio:'inherit'});
function stop(){server.kill();vite.kill()}
process.on('SIGINT',stop);process.on('SIGTERM',stop);
server.on('exit',code=>{if(code)console.error(`后端退出，代码 ${code}`)});
vite.on('exit',code=>{if(code)console.error(`前端退出，代码 ${code}`)});
