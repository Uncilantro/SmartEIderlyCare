import { spawn, execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import fs from 'node:fs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const port = 3309;
const base = `http://127.0.0.1:${port}`;
const dbPath = path.join(root, '.local', 'integration.sqlite');
fs.mkdirSync(path.dirname(dbPath), { recursive: true });
let child;
try { await fetch(`${base}/api/health`, { signal: AbortSignal.timeout(800) });
  throw new Error('3309 端口已使用。请停止自己的旧联调服务后重试，脚本不会替换其他进程。');
} catch (error) { if (error.message.includes('端口已使用')) throw error; }
child = spawn(process.execPath, ['server/server.mjs'], { cwd: root, env: { ...process.env, PORT: String(port), DB_PATH: dbPath }, stdio: 'inherit', windowsHide: true });
const stop = () => child?.kill();
process.on('SIGINT', stop); process.on('SIGTERM', stop);
let cookie = '';
async function api(route, input) {
  const response = await fetch(`${base}/api/${route}`, { method: input ? 'POST' : 'GET', headers: { 'Content-Type': 'application/json', Cookie: cookie }, body: input ? JSON.stringify(input) : undefined });
  if (!response.ok) throw new Error(`联调初始化失败 ${response.status} ${await response.text()}`);
  if (response.headers.has('set-cookie')) cookie = response.headers.get('set-cookie').split(';')[0];
  return response.json();
}
try {
  let ready = false;
  for (let i = 0; i < 40; i++) {
    if (child.exitCode !== null) throw new Error('后端启动失败');
    try { ready = (await api('health')).mobileApi === 1; if (ready) break; } catch {}
    await new Promise(resolve => setTimeout(resolve, 250));
  }
  if (!ready) throw new Error('未取得服务健康响应');
  if ((await api('auth/status')).needsSetup) {
    const password = 'DemoCare2026!';
    await api('auth/setup', { username: 'demo_admin', displayName: '联调管理员', password });
    await api('admin/accounts', { username: 'demo_elder', displayName: '演示老人', password, role: 'elder', elderIds: ['E001'] });
    await api('admin/accounts', { username: 'demo_child', displayName: '演示子女', password, role: 'family', elderIds: ['E001', 'E002'] });
    console.log('已创建虚构联调账号 demo_admin / demo_elder / demo_child，初始密码 DemoCare2026!');
  } else console.log('沿用独立联调库的现有账号，密码和数据保持不变。');
  const hdc = process.env.HDC_PATH || 'C:/Program Files/Huawei/DevEco Studio/sdk/default/openharmony/toolchains/hdc.exe';
  if (fs.existsSync(hdc)) {
    const targets = execFileSync(hdc, ['list', 'targets'], { encoding: 'utf8', windowsHide: true }).trim().split(/\r?\n/).filter(x => x && !x.includes('[Empty]'));
    if (targets.length === 1) {
      const mappings = execFileSync(hdc, ['-t', targets[0], 'fport', 'ls'], { encoding: 'utf8', windowsHide: true });
      if (!mappings.includes('tcp:3001')) console.log(execFileSync(hdc, ['-t', targets[0], 'rport', 'tcp:3001', 'tcp:3309'], { encoding: 'utf8', windowsHide: true }));
      else console.log('检测到已有 3001 映射，请核对目标端口为 3309。');
    } else console.log('模拟器尚未连接或连接了多个设备，后台已就绪。设备启动后按 docs/mobile.md 配置映射。');
  }
  console.log(`Web 和 App 共用联调服务 ${base} ，仅使用 web/.local/integration.sqlite。`);
} catch (error) { stop(); throw error; }
