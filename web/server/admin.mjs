import fs from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { randomBytes, randomUUID, scryptSync, timingSafeEqual, createHash } from 'node:crypto';
import { seed } from '../src/data.js';

const roles = ['admin', 'elder', 'family'];
const hashToken = token => createHash('sha256').update(token).digest('hex');
const now = () => new Date().toISOString();
function fail(status, message) { throw Object.assign(new Error(message), { status }); }
function text(value, label, max = 100, required = true) {
  if (typeof value !== 'string' || value.trim().length > max || (required && !value.trim())) fail(400, `${label}格式不正确`);
  return value.trim();
}
function password(value) {
  if (typeof value !== 'string' || value.length < 10 || value.length > 128 || !value.trim()) fail(400, '密码须为 10～128 位，不能全为空格');
  return value;
}
function credentials(value) {
  const salt = randomBytes(16).toString('hex');
  return { salt, hash: scryptSync(password(value), salt, 64).toString('hex') };
}
function matches(value, user) {
  return typeof value === 'string' && value.length <= 128 && timingSafeEqual(scryptSync(value, user.password_salt, 64), Buffer.from(user.password_hash, 'hex'));
}

export function createAdminApi(root) {
  const dbPath = process.env.DB_PATH ? path.resolve(process.env.DB_PATH) : path.join(root, 'database', 'zhiyi.sqlite');
  fs.mkdirSync(path.dirname(dbPath), { recursive: true });
  const db = new DatabaseSync(dbPath);
  db.exec(fs.readFileSync(path.join(root, 'database', 'schema.sql'), 'utf8'));
  db.exec(fs.readFileSync(path.join(root, 'database', 'admin-schema.sql'), 'utf8'));
  db.exec(fs.readFileSync(path.join(root,'database','mobile.sql'),'utf8'));
  db.exec(fs.readFileSync(path.join(root,'database','recipes.sql'),'utf8'));
  const all = (sql, ...args) => db.prepare(sql).all(...args);
  const one = (sql, ...args) => db.prepare(sql).get(...args);
  const run = (sql, ...args) => db.prepare(sql).run(...args);
  function transaction(fn) {
    db.exec('BEGIN IMMEDIATE');
    try { const result = fn(); db.exec('COMMIT'); return result; }
    catch (error) { db.exec('ROLLBACK'); throw error; }
  }
  // 初始化标记只写一次：不复制旧设备/告警样本，也不覆盖现有个人运行数据。
  if (!one("SELECT value FROM settings WHERE key='admin_initialized'")) {
    transaction(() => {
      if (!one('SELECT id FROM elders LIMIT 1')) {
        for (const e of seed.elders) run('INSERT INTO elders VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', e.id, e.name, e.age, e.sex, e.area, e.address, e.contact, e.phone, e.history, '', e.consent ? 1 : 0, e.relation);
        for (const r of seed.readings) run('INSERT INTO readings VALUES(?,?,?,?,?,?,?,?,?)', r.id, r.elderId, r.time, r.heart, r.systolic, r.diastolic, r.oxygen, r.temp, 0);
      }
      run("INSERT INTO settings(key,value) VALUES('admin_initialized','true')");
    });
  }
  const send = (res, status, payload) => {
    res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(JSON.stringify(payload));
  };
  const audit = (actor, action, type, target) => run('INSERT INTO admin_audit VALUES(?,?,?,?,?,?)', randomUUID(), actor, action, type, target, now());
  const publicUser = user => ({ id: user.id, username: user.username, displayName: user.display_name, role: user.role, active: !!user.active, createdAt: user.created_at,
    elderIds: all('SELECT elder_id FROM account_elders WHERE account_id=? ORDER BY elder_id', user.id).map(x => x.elder_id) });
  const getUser = id => one('SELECT * FROM accounts WHERE id=?', id);
  const users = () => all('SELECT * FROM accounts ORDER BY created_at DESC, id').map(publicUser);
  const elders = () => all('SELECT id,name,age,sex,area,address,contact,phone,history,consent,relation FROM elders ORDER BY rowid').map(e => ({ ...e, consent: !!e.consent }));
  async function body(req) {
    if (!(req.headers['content-type'] || '').startsWith('application/json')) fail(415, '请使用 application/json');
    let raw = '';
    for await (const chunk of req) { raw += chunk; if (Buffer.byteLength(raw) > 32_000) fail(413, '请求内容过大'); }
    let input;
    try { input = JSON.parse(raw || '{}'); } catch { fail(400, '无效的 JSON'); }
    if (!input || typeof input !== 'object' || Array.isArray(input)) fail(400, '请求体须为对象');
    return input;
  }
  function bindings(accountId, role, values) {
    if (!Array.isArray(values) || values.some(x => typeof x !== 'string') || new Set(values).size !== values.length || values.length > 100) fail(400, '绑定老人格式不正确');
    if ((role === 'admin' && values.length) || (role === 'elder' && values.length !== 1)) fail(400, '老人账号须绑定一份本人档案，系统管理员不绑定老人');
    for (const elderId of values) {
      if (!one('SELECT id FROM elders WHERE id=?', elderId)) fail(400, '绑定的老人档案不存在');
      if (role === 'elder' && one("SELECT a.id FROM accounts a JOIN account_elders b ON a.id=b.account_id WHERE b.elder_id=? AND a.role='elder' AND a.id<>?", elderId, accountId)) fail(409, '该档案已有老人账号');
    }
    run('DELETE FROM account_elders WHERE account_id=?', accountId);
    for (const elderId of values) run('INSERT INTO account_elders VALUES(?,?)', accountId, elderId);
  }
  function createAccount(input, actor) {
    const username = text(input.username, '账号', 32);
    if (!/^[a-zA-Z0-9_][a-zA-Z0-9_.-]{2,31}$/.test(username)) fail(400, '账号为 3～32 位字母、数字、下划线、点或短横线');
    if (!roles.includes(input.role)) fail(400, '无效角色');
    const displayName = text(input.displayName, '显示名称', 40);
    if (one('SELECT id FROM accounts WHERE username=? COLLATE NOCASE', username)) fail(409, '账号已存在');
    const { salt, hash } = credentials(input.password);
    const id = randomUUID();
    run('INSERT INTO accounts VALUES(?,?,?,?,?,?,?,?,?)', id, username, displayName, input.role, 1, hash, salt, now(), now());
    bindings(id, input.role, input.elderIds || []);
    audit(actor || id, '创建账号', 'account', id);
    return publicUser(getUser(id));
  }
  const cookieName = 'care_admin_session';
  function tokenFrom(req) { return (req.headers.cookie || '').split(';').map(x => x.trim()).find(x => x.startsWith(`${cookieName}=`))?.slice(cookieName.length + 1) || ''; }
  function sessionUser(req) {
    return one('SELECT a.* FROM accounts a JOIN admin_sessions s ON a.id=s.account_id WHERE s.token_hash=? AND s.expires_at>? AND a.active=1', hashToken(tokenFrom(req)), now());
  }
  function openSession(res, user) {
    run('DELETE FROM admin_sessions WHERE expires_at<=?', now());
    const token = randomBytes(32).toString('hex');
    run('INSERT INTO admin_sessions VALUES(?,?,?)', hashToken(token), user.id, new Date(Date.now() + 8 * 3600_000).toISOString());
    res.setHeader('Set-Cookie', `${cookieName}=${token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=28800`);
  }
  const clearCookie = res => res.setHeader('Set-Cookie', `${cookieName}=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0`);
  const attempts = new Map();
  function rateLimit(req) {
    const key = req.socket.remoteAddress;
    const bucket = attempts.get(key);
    if (!bucket || bucket.until < Date.now()) { attempts.set(key, { count: 1, until: Date.now() + 60_000 }); return; }
    if (++bucket.count > 10) fail(429, '尝试次数过多，请一分钟后重试');
  }
  function elderInput(input) {
    const age = Number(input.age);
    if (!['string', 'number'].includes(typeof input.age) || input.age === '' || !Number.isInteger(age) || age < 1 || age > 120) fail(400, '年龄须为 1～120 的整数');
    if (!['男', '女', '其他'].includes(input.sex) || typeof input.consent !== 'boolean') fail(400, '性别或授权状态不正确');
    return [text(input.name, '姓名', 40), age, input.sex, text(input.area, '社区', 80, false), text(input.address, '住址', 200, false), text(input.contact, '紧急联系人', 40), text(input.phone, '联系电话', 30, false), text(input.history, '慢性病与健康史', 1000, false), input.consent ? 1 : 0, text(input.relation, '关系', 30, false)];
  }
  async function mobile(req,res,route) {
    if(req.method!=='POST') fail(405,'请使用 POST')
    const input=await body(req)
    const digest=hashToken(req.headers.authorization || '')
    if(route==='login'){
      rateLimit(req)
      const user=one('SELECT * FROM accounts WHERE username=?',text(input.username,'账号',32))
      if(!user || !user.active || !matches(input.password,user)) fail(401,'账号或密码错误，或账号已停用')
      if(user.role==='admin') fail(403,'系统管理员请登录 Web 后台')
      const token=randomBytes(32).toString('hex')
      run('DELETE FROM mobile_sessions WHERE expires<=?',now())
      run('INSERT INTO mobile_sessions VALUES(?,?,?)',hashToken('Bearer '+token),user.id,new Date(Date.now()+86400000).toISOString())
      return send(res,200,{token,role:user.role,name:user.display_name})
    }
    const actor=one('SELECT a.id,a.role FROM accounts a JOIN mobile_sessions s ON a.id=s.account_id WHERE s.digest=? AND s.expires>? AND a.active=1',digest,now())
    if(!actor || actor.role==='admin')fail(401,'请重新登录')
    if(route==='logout'){
      run('DELETE FROM mobile_sessions WHERE digest=?',digest)
      return send(res,200,{ok:true})
    }
    const elders=all('SELECT e.id,e.name,e.age,e.consent,e.history FROM elders e JOIN account_elders b ON b.elder_id=e.id WHERE b.account_id=? ORDER BY e.id',actor.id)
    const id=text(input.elderId??'','老人',80,false)
    const elder=id?elders.find(e=>e.id===id):elders[0]
    const day=new Date(Date.now()+8*3600000).toISOString().slice(0,10)
    const list=elders.map(e=>({id:e.id,name:e.name,age:e.age}))
    if(!elder){
      if(route!=='state')fail(403,'关联已解除，请刷新')
      return send(res,200,{list,id:'',day,history:'',consent:false,records:[],plans:[]})
    }
    if(route==='recipes'){
      if(!elder.consent)fail(403,'请先登记健康资料采集授权');
      const published=all('SELECT * FROM recipes WHERE published=1 ORDER BY updated_at DESC,id');
      const recipes=published.filter(r=>!r.tags.trim()||r.tags.split(/[,，]/).map(t=>t.trim()).filter(Boolean).some(t=>elder.history.includes(t))).map(({published,...r})=>r);
      return send(res,200,{recipes});
    }
    if(route==='state'){
      if(!elder.consent)return send(res,200,{list,id:elder.id,day,history:'',consent:false,records:[],plans:[]})
      const records=all(`SELECT id,time,heart,systolic,diastolic,oxygen,temp,glucose FROM all_readings WHERE elder_id=? ORDER BY julianday(time,case when length(time)=19 then '-8 hours' else '+0 hours' end) DESC,id DESC LIMIT 60`,elder.id)
      const plans=all('SELECT id,name,dose,times,active FROM med_plans WHERE elder_id=? ORDER BY rowid DESC',elder.id).map(p=>({...p,active:!!p.active,times:p.times.split(','),taken:all('SELECT slot FROM med_taken WHERE plan_id=? AND day=?',p.id,day).map(t=>t.slot)}))
      return send(res,200,{list,id:elder.id,day,history:elder.history,consent:!!elder.consent,records,plans})
    }
    if(!elder.consent)fail(403,'请先登记健康资料采集授权')
    if(route==='record'||route==='plan'){
      const key=text(input.key,'提交编号',80)
      const uid=hashToken(JSON.stringify([actor.id,id,key]))
      const fingerprint=hashToken(JSON.stringify(Object.keys(input).sort().map(k=>[k,input[k]])))
      const previous=one('SELECT route,fingerprint FROM mobile_requests WHERE account_id=? AND elder_id=? AND request_key=?',actor.id,id,key)
      if(previous){
        if(previous.route!==route||previous.fingerprint!==fingerprint)fail(409,'该提交编号已用于其他内容，请刷新后重新提交')
        return send(res,200,{ok:true})
      }
      transaction(()=>{
      if(route==='record'){
        const values=['heart','systolic','diastolic','oxygen','temp','glucose'].map((k,i)=>{
          const v=input[k]
          if(v==null)return null
          if(typeof v!=='number'||!Number.isFinite(v)||v<[30,50,30,60,34,1][i]||v>[220,250,150,100,43,40][i]||!Number.isInteger(i<4?v:v*10))fail(400,'请检查指标范围及小数位')
          return v
        })
        const [,hi,lo]=values
        if(values.every(v=>v===null))fail(400,'至少填写一项指标')
        if((hi!==null||lo!==null)&&(!hi||!lo||hi<=lo))fail(400,'血压需成对填写，收缩压须高于舒张压')
        run('INSERT INTO measurements VALUES(?,?,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO NOTHING',uid,id,actor.id,now(),...values)
      }else{
        const times=[...new Set(text(input.times,'提醒时间',60).split(/[,，]/).map(t=>t.trim()))].sort()
        if(times.length>6||times.some(t=>!/^([01]\d|2[0-3]):[0-5]\d$/.test(t)))fail(400,'请输入 1 到 6 个 HH:mm 时点，用逗号分隔')
        run('INSERT INTO med_plans(id,elder_id,actor,name,dose,times) VALUES(?,?,?,?,?,?) ON CONFLICT(id) DO NOTHING',uid,id,actor.id,text(input.name,'药品名称',40),text(input.dose,'用法说明',100),times.join(','))
      }
      run('INSERT INTO mobile_requests VALUES(?,?,?,?,?)',actor.id,id,key,route,fingerprint)
      })
    }else if(route==='toggle'||route==='take'){
      const plan=one('SELECT * FROM med_plans WHERE id=? AND elder_id=?',text(input.planId,'计划',80),id)
      if(!plan)fail(404,'计划不存在')
      if(route==='toggle'){
        if(typeof input.active!=='boolean')fail(400,'请指定启停状态')
        run('UPDATE med_plans SET active=? WHERE id=?',Number(input.active),plan.id)
      }else{
        if(actor.role!=='elder')fail(403,'仅老人本人可确认')
        if(!plan.active||input.day!==day||!plan.times.split(',').includes(input.slot))fail(409,'计划或日期已变更，请刷新')
        run('INSERT INTO med_taken VALUES(?,?,?,?) ON CONFLICT DO NOTHING',plan.id,day,input.slot,actor.id)
      }
    }else fail(404,'接口不存在')
    send(res,200,{ok:true})
  }
  async function api(req, res, url) {
    const method = req.method;
    if (!/^(127\.0\.0\.1|localhost)(:\d+)?$/.test(req.headers.host || '')) fail(403, '请使用本机后台地址');
    if (!['GET', 'HEAD'].includes(method) && req.headers.origin) {
      const allowed = [`http://${req.headers.host}`, 'http://127.0.0.1:5173', 'http://localhost:5173'];
      if (!allowed.includes(req.headers.origin) || req.headers['sec-fetch-site'] === 'cross-site') fail(403, '不允许跨站操作');
    }
    if(url.pathname.startsWith('/api/mobile/'))return mobile(req,res,url.pathname.slice(12))
    if (method === 'GET' && url.pathname === '/api/health') return send(res, 200, { ok: true, service: 'zhiyi', mobileApi: 1 });
    if (method === 'GET' && url.pathname === '/api/auth/status') return send(res, 200, { needsSetup: !one("SELECT id FROM accounts WHERE role='admin' LIMIT 1") });
    if (method === 'POST' && url.pathname === '/api/auth/setup') {
      rateLimit(req);
      const input = await body(req);
      const user = transaction(() => {
        if (one("SELECT id FROM accounts WHERE role='admin' LIMIT 1")) fail(409, '系统管理员已初始化，请登录');
        return createAccount({ ...input, role: 'admin', elderIds: [] });
      });
      openSession(res, user);
      return send(res, 201, { user });
    }
    if (method === 'POST' && url.pathname === '/api/auth/login') {
      rateLimit(req);
      const input = await body(req);
      const user = one('SELECT * FROM accounts WHERE username=? COLLATE NOCASE', text(input.username, '账号', 32));
      if (!user || !matches(input.password, user) || !user.active) fail(401, '账号或密码错误，或账号已停用');
      if (user.role !== 'admin') fail(403, '仅系统管理员可登录 Web 后台，请使用 App');
      openSession(res, user);
      audit(user.id, '登录后台', 'account', user.id);
      return send(res, 200, { user: publicUser(user) });
    }
    // 旧无鉴权 API 不再提供，设备、重置和模拟上报路由均已移除。
    if (!url.pathname.startsWith('/api/admin/') && !['/api/auth/me', '/api/auth/logout'].includes(url.pathname)) fail(404, '接口不存在');
    const actor = sessionUser(req);
    if (!actor) fail(401, '登录已失效，请重新登录');
    if (actor.role !== 'admin') fail(403, '需要系统管理员权限');
    if (method === 'GET' && url.pathname === '/api/auth/me') return send(res, 200, { user: publicUser(actor) });
    if (method === 'POST' && url.pathname === '/api/auth/logout') {
      await body(req);
      run('DELETE FROM admin_sessions WHERE token_hash=?', hashToken(tokenFrom(req)));
      clearCookie(res); return send(res, 200, { ok: true });
    }
    if (method === 'GET' && url.pathname === '/api/admin/accounts') return send(res, 200, { accounts: users() });
    if (method === 'POST' && url.pathname === '/api/admin/accounts') {
      const input = await body(req);
      return send(res, 201, { account: transaction(() => createAccount(input, actor.id)) });
    }
    const accountMatch = url.pathname.match(/^\/api\/admin\/accounts\/([^/]+)(\/password)?$/);
    if (accountMatch && method === 'PATCH') {
      const current = getUser(accountMatch[1]);
      if (!current) fail(404, '账号不存在');
      const input = await body(req);
      if (accountMatch[2]) {
        if (current.id === actor.id && !matches(input.currentPassword, actor)) fail(400, '当前密码不正确');
        const { salt, hash } = credentials(input.password);
        transaction(() => {
          run('UPDATE accounts SET password_hash=?,password_salt=?,updated_at=? WHERE id=?', hash, salt, now(), current.id);
          run('DELETE FROM admin_sessions WHERE account_id=?', current.id);
          audit(actor.id, '重置密码', 'account', current.id);
        });
        if (actor.id === current.id) clearCookie(res);
        return send(res, 200, { ok: true, requiresLogin: actor.id === current.id });
      }
      if (typeof input.active !== 'boolean') fail(400, '请明确账号启停状态');
      if (actor.id === current.id && !input.active) fail(400, '不能停用当前登录账号');
      const name = text(input.displayName, '显示名称', 40);
      transaction(() => {
        if (!input.active && current.role === 'admin' && one("SELECT COUNT(*) AS n FROM accounts WHERE role='admin' AND active=1").n <= 1) fail(409, '必须保留一个启用的系统管理员');
        bindings(current.id, current.role, input.elderIds);
        run('UPDATE accounts SET display_name=?,active=?,updated_at=? WHERE id=?', name, input.active ? 1 : 0, now(), current.id);
        if (actor.id !== current.id) run('DELETE FROM admin_sessions WHERE account_id=?', current.id);
        audit(actor.id, '更新账号与绑定', 'account', current.id);
      });
      return send(res, 200, { account: publicUser(getUser(current.id)) });
    }
    if(url.pathname==='/api/admin/recipes'&&method==='GET')return send(res,200,{recipes:all('SELECT * FROM recipes ORDER BY updated_at DESC,id').map(r=>({...r,published:!!r.published}))});
    const recipeMatch=url.pathname.match(/^\/api\/admin\/recipes\/([^/]+)$/);
    if((url.pathname==='/api/admin/recipes'&&method==='POST')||(recipeMatch&&method==='PATCH')){
      const input=await body(req);
      const values=[text(input.title,'食谱名称',80),text(input.tags,'适用标签',120,false),text(input.breakfast,'早餐',500),text(input.lunch,'午餐',500),text(input.dinner,'晚餐',500),text(input.note,'参考说明',500)];
      if(typeof input.published!=='boolean')fail(400,'请指定发布状态');
      const id=recipeMatch?recipeMatch[1]:randomUUID();
      transaction(()=>{
        if(recipeMatch){
          if(!one('SELECT id FROM recipes WHERE id=?',id))fail(404,'食谱不存在');
          run('UPDATE recipes SET title=?,tags=?,breakfast=?,lunch=?,dinner=?,note=?,published=?,updated_at=? WHERE id=?',...values,Number(input.published),now(),id);
        }else run('INSERT INTO recipes VALUES(?,?,?,?,?,?,?,?,?)',id,...values,Number(input.published),now());
        audit(actor.id,input.published?'发布食谱':'保存食谱草稿','recipe',id);
      });
      return send(res,recipeMatch?200:201,{ok:true});
    }
    if (method === 'GET' && url.pathname === '/api/admin/elders') return send(res, 200, { elders: elders() });
    const elderMatch = url.pathname.match(/^\/api\/admin\/elders\/([^/]+)$/);
    if ((method === 'POST' && url.pathname === '/api/admin/elders') || (method === 'PATCH' && elderMatch)) {
      const input = elderInput(await body(req));
      const elderId = elderMatch ? elderMatch[1] : `E${randomUUID()}`;
      transaction(() => {
        if (elderMatch) {
          if (!one('SELECT id FROM elders WHERE id=?', elderId)) fail(404, '档案不存在');
          run('UPDATE elders SET name=?,age=?,sex=?,area=?,address=?,contact=?,phone=?,history=?,consent=?,relation=? WHERE id=?', ...input, elderId);
        } else {
          const [name, age, sex, area, address, contact, phone, history, consent, relation] = input;
          run('INSERT INTO elders VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', elderId, name, age, sex, area, address, contact, phone, history, '', consent, relation);
        }
        audit(actor.id, elderMatch ? '编辑档案' : '创建档案', 'elder', elderId);
      });
      return send(res, elderMatch ? 200 : 201, { elders: elders() });
    }
    if (method === 'GET' && url.pathname === '/api/admin/readings') {
      const elderId = url.searchParams.get('elderId') || '';
      const from = url.searchParams.get('from') || '';
      const to = url.searchParams.get('to') || '';
      if ((from && !/^\d{4}-\d{2}-\d{2}$/.test(from)) || (to && !/^\d{4}-\d{2}-\d{2}$/.test(to)) || (from && to && from > to)) fail(400, '日期范围不正确');
      const day = "CASE WHEN length(r.time)=19 THEN substr(r.time,1,10) ELSE date(r.time,'+8 hours') END"
      const filter = "WHERE (?='' OR r.elder_id=?) AND (?='' OR "+day+">=?) AND (?='' OR "+day+"<=?)";
      const params = [elderId, elderId, from, from, to, to];
      const total = one(`SELECT COUNT(*) AS n FROM all_readings r ${filter}`, ...params).n;
      const readings = all(`SELECT r.id,r.elder_id AS elderId,e.name AS elderName,r.time,r.heart,r.systolic,r.diastolic,r.oxygen,r.temp,r.glucose FROM all_readings r JOIN elders e ON e.id=r.elder_id ${filter} ORDER BY julianday(r.time,case when length(r.time)=19 then '-8 hours' else '+0 hours' end) DESC,r.id DESC LIMIT 200`, ...params);
      return send(res, 200, { readings, total, limit: 200 });
    }
    if (method === 'GET' && url.pathname === '/api/admin/audit') {
      const logs = all('SELECT l.id,a.username AS operator,l.action,l.target_type AS targetType,l.target_id AS targetId,l.created_at AS createdAt FROM admin_audit l LEFT JOIN accounts a ON a.id=l.actor_id ORDER BY l.created_at DESC,l.rowid DESC LIMIT 100');
      return send(res, 200, { logs });
    }
    fail(404, '接口不存在');
  }
  api.error = (res, status, message) => send(res, status, { error: message });
  api.close = () => db.close();
  return api;
}
