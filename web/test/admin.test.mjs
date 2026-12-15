import test from 'node:test';
import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { DatabaseSync } from 'node:sqlite';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
test('后台身份、绑定、密码与旧数据保留', async t => {
  const folder = mkdtempSync(path.join(tmpdir(), 'care-admin-test-'));
  const dbPath = path.join(folder, 'test.sqlite');
  let child;
  async function start() {
    child = spawn(process.execPath, ['server/server.mjs'], { cwd: root, env: { ...process.env, PORT: '0', DB_PATH: dbPath }, stdio: ['ignore', 'pipe', 'pipe'], windowsHide: true });
    return await new Promise((resolve, reject) => {
      let output = '';
      const timer = setTimeout(() => reject(new Error('服务器启动超时')), 10_000);
      child.stdout.on('data', chunk => { output += chunk; const port = output.match(/127\.0\.0\.1:(\d+)/); if (port) { clearTimeout(timer); resolve(`http://127.0.0.1:${port[1]}`); } });
      child.once('error', error => { clearTimeout(timer); reject(error); });
      child.once('exit', code => { clearTimeout(timer); reject(new Error(`服务器提前退出 ${code}`)); });
    });
  }
  async function stop() { if (child && child.exitCode === null) await new Promise(resolve => { child.once('exit', resolve); child.kill(); }); }
  t.after(async () => { await stop(); rmSync(folder, { recursive: true, force: true }); });
  let base = await start(), cookie = '';
  async function call(url, { method = 'GET', input, auth = true, headers = {} } = {}) {
    const response = await fetch(base + url, { method, headers: { 'Content-Type': 'application/json', ...(auth && cookie ? { Cookie: cookie } : {}), ...headers }, body: input === undefined ? undefined : JSON.stringify(input) });
    return { status: response.status, data: await response.json(), cookie: response.headers.get('set-cookie')?.split(';')[0] };
  }
  const admin = { username: 'test_admin', displayName: '测试管理员', password: 'test-password-2026' };
  let adminId;
  await t.test('初始化与未登录保护', async () => {
    const home = await fetch(base); assert.equal(home.status, 200); assert.match(await home.text(), /智慧养老管理后台/);
    const head = await fetch(base, { method: 'HEAD' }); assert.equal(head.status, 200); assert.equal(await head.text(), '');
    assert.equal((await call('/api/admin/accounts')).status, 401);
    assert.equal((await call('/api/auth/status')).data.needsSetup, true);
    assert.equal((await call('/api/auth/setup', { method: 'POST', input: { ...admin, password: '123' } })).status, 400);
    const created = await call('/api/auth/setup', { method: 'POST', input: admin });
    assert.equal(created.status, 201); cookie = created.cookie; adminId = created.data.user.id;
    assert.ok(cookie); assert.equal(created.data.user.role, 'admin');
    assert.equal((await call('/api/auth/setup', { method: 'POST', input: admin })).status, 409);
    assert.equal((await call('/api/auth/me')).data.user.id, adminId);
    assert.equal((await call('/api/admin/accounts')).data.accounts.length, 1);
  });
  let familyId, elderAccount;
  await t.test('账号、关系和档案校验', async () => {
    const elders = (await call('/api/admin/elders')).data.elders;
    assert.equal(elders.length, 4); assert.ok(elders.every(e => !('deviceId' in e)));
    const family = await call('/api/admin/accounts', { method: 'POST', input: { username: 'family_test', displayName: '测试家属', role: 'family', password: 'family-password', elderIds: [elders[0].id, elders[1].id] } });
    assert.equal(family.status, 201); familyId = family.data.account.id;
    assert.equal(family.data.account.elderIds.length, 2);
    const elder = await call('/api/admin/accounts', { method: 'POST', input: { username: 'elder_test', displayName: '测试老人', role: 'elder', password: 'elder-password', elderIds: [elders[0].id] } });
    assert.equal(elder.status, 201); elderAccount = elder.data.account;
    assert.equal((await call('/api/admin/accounts', { method: 'POST', input: { username: 'elder_other', displayName: '冲突老人', role: 'elder', password: 'elder-password', elderIds: [elders[0].id] } })).status, 409);
    assert.equal((await call('/api/admin/accounts', { method: 'POST', input: { username: 'FAMILY_TEST', displayName: '重复账号', role: 'family', password: 'family-password', elderIds: [] } })).status, 409);
    assert.equal((await call('/api/admin/accounts', { method: 'POST', input: { username: 'bad_binding', displayName: '错误绑定', role: 'family', password: 'family-password', elderIds: ['missing'] } })).status, 400);
    assert.equal((await call('/api/admin/accounts')).data.accounts.length, 3, '失败创建必须回滚');
    const patch = await call(`/api/admin/accounts/${familyId}`, { method: 'PATCH', input: { displayName: '更新家属', active: false, elderIds: [elders[1].id] } });
    assert.equal(patch.status, 200); assert.equal(patch.data.account.active, false); assert.deepEqual(patch.data.account.elderIds, [elders[1].id]);
    const profile = { name: '测试档案', age: 72, sex: '女', area: '', address: '', contact: '测试联系人', phone: '', history: '虚构慢性病', relation: '', consent: false };
    assert.equal((await call('/api/admin/elders', { method: 'POST', input: { ...profile, age: 72.5 } })).status, 400);
    const added = await call('/api/admin/elders', { method: 'POST', input: profile });
    assert.equal(added.status, 201); const record = added.data.elders.find(e => e.name === profile.name);
    assert.equal(record.consent, false);
    assert.equal((await call(`/api/admin/elders/${record.id}`, { method: 'PATCH', input: { ...profile, consent: true } })).status, 200);
    assert.equal((await call(`/api/admin/accounts/${adminId}`, { method: 'PATCH', input: { displayName: '测试管理员', active: false, elderIds: [] } })).status, 400);
  });
  await t.test('移除旧硬件及无鉴权接口，查询与跨站保护', async () => {
    for (const url of ['/api/state', '/api/devices/D001', '/api/readings', '/api/reset', '/api/rules']) assert.equal((await call(url, { method: url === '/api/state' ? 'GET' : 'POST', input: url === '/api/state' ? undefined : {} })).status, 404);
    const all = await call('/api/admin/readings'); assert.equal(all.data.total, 7);
    const filtered = await call('/api/admin/readings?elderId=E001&from=2026-10-19&to=2026-10-19');
    assert.equal(filtered.data.total, 3); assert.ok(filtered.data.readings.every(r => r.elderId === 'E001' && !('fall' in r)));
    assert.equal((await call('/api/admin/readings?from=2026-12-15&to=2026-01-01')).status, 400);
    assert.equal((await call('/api/admin/accounts', { method: 'POST', input: {}, headers: { Origin: 'https://other.example' } })).status, 403);
    const accounts = JSON.stringify((await call('/api/admin/accounts')).data); assert.ok(!accounts.includes('password'));
    assert.ok((await call('/api/admin/audit')).data.logs.some(l => l.action === '创建档案'));
  });
  await t.test('移动端权限、指标共享及分时打卡',async()=>{
    const mobile=async(route,input={},token='')=>call('/api/mobile/'+route,{method:'POST',input,auth:false,headers:{Authorization:'Bearer '+token}})
    const login=await mobile('login',{username:'elder_test',password:'elder-password'})
    assert.equal(login.status,200)
    const token=login.data.token
    const state=async()=> (await mobile('state',{},token)).data
    const elderId='E001'
    assert.equal((await state()).list.length,1)
    assert.equal((await mobile('record',{elderId:'E002',key:'test',heart:80},token)).status,403)
    for(let i=0;i<2;i++)assert.equal((await mobile('record',{elderId,key:'once',glucose:5.2},token)).status,200)
    assert.equal((await mobile('record',{elderId,key:'once',glucose:6.2},token)).status,409)
    assert.equal((await mobile('plan',{elderId,key:'once',name:'错误复用',dose:'测试',times:'08:00'},token)).status,409)
    assert.equal((await mobile('record',{elderId,key:'bad-pair',systolic:120},token)).status,400)
    assert.equal((await mobile('record',{elderId,key:'bad-pair',systolic:120,diastolic:80},token)).status,200)
    const web=(await call('/api/admin/readings')).data
    const saved=web.readings.find(r=>r.glucose===5.2)
    const localDay=new Date(Date.parse(saved.time)+8*3600000).toISOString().slice(0,10)
    assert.ok((await call('/api/admin/readings?from='+localDay+'&to='+localDay)).data.readings.some(r=>r.id===saved.id))
    assert.equal(web.total,9)
    assert.ok(web.readings.some(r=>r.glucose===5.2&&r.heart===null))
    assert.equal((await mobile('plan',{elderId,key:'p',name:'测试计划',dose:'测试说明',times:'08:00,20:00'},token)).status,200)
    const day=(await state()).day, planId=(await state()).plans[0].id
    const take={elderId,day,planId,slot:'08:00'}
    for(let i=0;i<2;i++)assert.equal((await mobile('take',take,token)).status,200)
    assert.deepEqual((await state()).plans[0].taken,['08:00'])
    const update=async elderIds=>call('/api/admin/accounts/'+familyId,{method:'PATCH',input:{active:true,displayName:'子女',elderIds}})
    await update([elderId,'E002'])
    const family=(await mobile('login',{username:'family_test',password:'family-password'})).data.token
    assert.equal((await mobile('state',{},family)).data.list.length,2)
    assert.equal((await mobile('take',take,family)).status,403)
    await update([])
    assert.equal((await mobile('state',{},family)).status,401)

    const recipe={title:'测试参考食谱',tags:'',breakfast:'早餐参考',lunch:'午餐参考',dinner:'晚餐参考',note:'仅供参考',published:false}
    assert.equal((await call('/api/admin/recipes',{method:'POST',input:recipe,auth:false})).status,401)
    assert.equal((await call('/api/admin/recipes',{method:'POST',input:{...recipe,title:''}})).status,400)
    assert.equal((await call('/api/admin/recipes',{method:'POST',input:recipe})).status,201)
    const recipeId=(await call('/api/admin/recipes')).data.recipes[0].id
    assert.equal((await mobile('recipes',{elderId},token)).data.recipes.length,0)
    assert.equal((await mobile('recipes',{elderId:'E002'},token)).status,403)
    assert.equal((await call('/api/admin/recipes/'+recipeId,{method:'PATCH',input:{...recipe,published:true}})).status,200)
    assert.equal((await mobile('recipes',{elderId},token)).data.recipes[0].title,recipe.title)
    await call('/api/admin/recipes/'+recipeId,{method:'PATCH',input:{...recipe,published:true,tags:'不匹配病史,'}})
    assert.equal((await mobile('recipes',{elderId},token)).data.recipes.length,0)
    await call('/api/admin/recipes/'+recipeId,{method:'PATCH',input:recipe})
    assert.equal((await mobile('recipes',{elderId},token)).data.recipes.length,0)
    assert.ok((await call('/api/admin/audit')).data.logs.some(l=>l.targetType==='recipe'))
    await mobile('logout',{},token)
    assert.equal((await mobile('state',{},token)).status,401)
  })
  await t.test('密码哈希、注销与非管理员拒绝登录', async () => {
    const secondAdmin = await call('/api/admin/accounts', { method: 'POST', input: { username: 'admin_other', displayName: '第二管理员', password: 'second-admin-password', role: 'admin', elderIds: [] } });
    const secondLogin = await call('/api/auth/login', { method: 'POST', input: { username: 'admin_other', password: 'second-admin-password' } });
    assert.equal(secondLogin.status, 200);
    assert.equal((await call(`/api/admin/accounts/${secondAdmin.data.account.id}`, { method: 'PATCH', input: { displayName: '第二管理员', active: false, elderIds: [] } })).status, 200);
    assert.equal((await call('/api/auth/me', { headers: { Cookie: secondLogin.cookie } })).status, 401, '停用使其他已登录会话失效');
    assert.equal((await call(`/api/admin/accounts/${familyId}/password`, { method: 'PATCH', input: { password: 'new-family-password' } })).status, 200);
    const before = cookie;
    const reset = await call(`/api/admin/accounts/${adminId}/password`, { method: 'PATCH', input: { currentPassword: admin.password, password: 'changed-admin-password' } });
    assert.equal(reset.status, 200); assert.equal(reset.data.requiresLogin, true);
    assert.equal((await call('/api/auth/me')).status, 401);
    assert.equal((await call('/api/auth/login', { method: 'POST', input: { ...admin, password: 'changed-admin-password' } })).status, 200);
    const logged = await call('/api/auth/login', { method: 'POST', input: { ...admin, password: 'changed-admin-password' } });
    cookie = logged.cookie; assert.notEqual(cookie, before);
    assert.equal((await call('/api/auth/login', { method: 'POST', input: { username: 'elder_test', password: 'elder-password' } })).status, 403);
    assert.equal((await call('/api/auth/logout', { method: 'POST', input: {} })).status, 200);
    assert.equal((await call('/api/auth/me')).status, 401);
    const db = new DatabaseSync(dbPath);
    const saved = db.prepare('SELECT password_hash,password_salt FROM accounts WHERE id=?').get(adminId);
    assert.notEqual(saved.password_hash, 'changed-admin-password'); assert.equal(saved.password_hash.length, 128); assert.equal(saved.password_salt.length, 32);
    // 放入旧设备历史数据，重启后应保留而不暴露。
    db.prepare('INSERT INTO devices VALUES(?,?,?,?,?)').run('LEGACY', '历史设备', 'E001', '离线', 0); db.close();
  });
  await t.test('重启后账号、绑定、旧数据保留', async () => {
    await stop(); base = await start();
    assert.equal((await call('/api/auth/status')).data.needsSetup, false);
    const login = await call('/api/auth/login', { method: 'POST', input: { ...admin, password: 'changed-admin-password' } }); cookie = login.cookie;
    assert.equal(login.status, 200);
    assert.equal((await call('/api/admin/elders')).data.elders.length, 5);
    assert.deepEqual((await call('/api/admin/accounts')).data.accounts.find(a => a.id === elderAccount.id).elderIds, elderAccount.elderIds);
    const db = new DatabaseSync(dbPath); assert.equal(db.prepare('SELECT COUNT(*) AS n FROM devices').get().n, 1); db.close();
  });
});
