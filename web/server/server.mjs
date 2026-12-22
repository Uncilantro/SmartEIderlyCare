import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { createAdminApi } from './admin.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
if(fs.existsSync(path.join(root,'.env')))process.loadEnvFile(path.join(root,'.env'));
const port = Number(process.env.PORT || 3001);
const api = await createAdminApi(root);
const mime = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.ico': 'image/x-icon' };

const server = http.createServer(async (req, res) => {
  try {
    const url = new URL(req.url, 'http://localhost');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    res.setHeader('X-Frame-Options', 'DENY');
    if (url.pathname.startsWith('/api/')) return await api(req, res, url);
    if (!['GET', 'HEAD'].includes(req.method)) return api.error(res, 405, '不支持该请求方法');
    const dist = path.join(root, 'dist');
    const requested = path.resolve(dist, `.${decodeURIComponent(url.pathname)}`);
    if (requested !== dist && !requested.startsWith(dist + path.sep)) return api.error(res, 403, '无效路径');
    const file = fs.existsSync(requested) && fs.statSync(requested).isFile() ? requested : path.join(dist, 'index.html');
    if (!fs.existsSync(file)) return api.error(res, 404, '请先执行 npm run build');
    res.writeHead(200, { 'Content-Type': mime[path.extname(file)] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
    if (req.method === 'HEAD') return res.end();
    const stream = fs.createReadStream(file);
    stream.on('error', () => res.destroy());
    stream.pipe(res);
  } catch (error) {
    api.error(res, error.status || 500, error.status ? error.message : '服务器内部错误');
    if (!error.status) console.error('后端错误',error.code||'UNEXPECTED');
  }
});
server.listen(port, '127.0.0.1', () => console.log(`知颐管理后台：http://127.0.0.1:${server.address().port}`));
function stop() { server.close(async () => { await api.close(); process.exit(0); }); }
process.on('SIGINT', stop);
process.on('SIGTERM', stop);
