import {covers, coverFor} from '../shared/covers.mjs';
import {library} from './recipe-library.mjs';
const postSelect = `SELECT r.*, c.cover, COALESCE(a.category,'家常菜') category,
 COALESCE(a.article,'') article, COALESCE(a.source,'') source
 FROM recipes r LEFT JOIN recipe_articles a ON a.recipe_id=r.id LEFT JOIN recipe_covers c ON c.recipe_id=r.id`;
const applicable = (r,elder) => !r.tags.trim() || r.tags.split(/[,，]/).map(t=>t.trim()).filter(Boolean).some(t=>elder.history.includes(t));
import { measurementValues, describeMeasurement, recordQuery, metrics } from './assistant-data.mjs';
import { createStore } from './database.mjs';
import { randomBytes, randomUUID, scryptSync, timingSafeEqual, createHash } from 'node:crypto';
import { createAssistantPlanner, createVoiceCorrector } from './assistant.mjs';
const roles = ['admin', 'elder', 'family'];
const hashToken = token => createHash('sha256').update(token).digest('hex');
const now = () => new Date().toISOString();
// 业务时间统一为UTC ISO字符串；查询日期按北京时间计算。
const beijingDay = column => `DATE_FORMAT(DATE_ADD(STR_TO_DATE(LEFT(REPLACE(${column},'T',' '),19),'%Y-%m-%d %H:%i:%s'),INTERVAL 8 HOUR),'%Y-%m-%d')`;
function fail(status, message) {
  throw Object.assign(new Error(message), {
    status
  });
}
function text(value, label, max = 100, required = true) {
  if (typeof value !== 'string' || value.trim().length > max || required && !value.trim()) fail(400, `${label}格式不正确`);
  return value.trim();
}
function password(value) {
  if (typeof value !== 'string' || value.length < 10 || value.length > 128 || !value.trim()) fail(400, '密码须为 10～128 位，不能全为空格');
  return value;
}
function credentials(value) {
  const salt = randomBytes(16).toString('hex');
  return {
    salt,
    hash: scryptSync(password(value), salt, 64).toString('hex')
  };
}
function matches(value, user) {
  return typeof value === 'string' && value.length <= 128 && timingSafeEqual(scryptSync(value, user.password_salt, 64), Buffer.from(user.password_hash, 'hex'));
}
export async function createAdminApi(root, {
  adminPassword = process.env.CARE_ADMIN_PASSWORD,
  correctVoice = createVoiceCorrector(),
  planner = createAssistantPlanner()
} = {}) {
  const assistantCalls = new Map();
  const store = await createStore(root);
  const {
    all,
    one,
    run,
    transaction
  } = store;
  const send = (res, status, payload) => {
    res.writeHead(status, {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store'
    });
    res.end(JSON.stringify(payload));
  };
  const audit = async (actor, action, type, target) => await run('INSERT INTO admin_audit VALUES(?,?,?,?,?,?)', randomUUID(), actor, action, type, target, now());
  const boundIds = async accountId => (await all('SELECT elder_id FROM account_elders WHERE account_id=? ORDER BY elder_id', accountId)).map(x => x.elder_id);
  const publicUser = async user => ({
    id: user.id,
    username: user.username,
    displayName: user.display_name,
    role: user.role,
    active: !!user.active,
    createdAt: user.created_at,
    elderIds: await boundIds(user.id)
  });
  const getUser = async id => await one('SELECT * FROM accounts WHERE id=?', id);
  const users = async () => await Promise.all((await all('SELECT * FROM accounts ORDER BY created_at DESC, id')).map(publicUser));
  const elders = async () => (await all('SELECT id,name,age,sex,area,address,contact,phone,history,consent,relation FROM elders ORDER BY id')).map(e => ({
    ...e,
    consent: !!e.consent
  }));
  async function body(req) {
    if (!(req.headers['content-type'] || '').startsWith('application/json')) fail(415, '请使用 application/json');
    let raw = '';
    req.setEncoding('utf8');
    for await (const chunk of req) {
      raw += chunk;
      if (Buffer.byteLength(raw) > 32_000) fail(413, '请求内容过大');
    }
    let input;
    try {
      input = JSON.parse(raw || '{}');
    } catch {
      fail(400, '无效的 JSON');
    }
    if (!input || typeof input !== 'object' || Array.isArray(input)) fail(400, '请求体须为对象');
    return input;
  }
  function validateBindingList(values) {
    if (!Array.isArray(values) || values.some(x => typeof x !== 'string') || new Set(values).size !== values.length || values.length > 100) fail(400, '绑定老人格式不正确');
  }
  async function bindings(accountId, role, values) {
    validateBindingList(values);
    if (role === 'admin' && values.length || role === 'elder' && values.length !== 1) fail(400, '老人账号须绑定一份本人档案，系统管理员不绑定老人');
    for (const elderId of values) {
      if (!(await one('SELECT id FROM elders WHERE id=?', elderId))) fail(400, '绑定的老人档案不存在');
      if (role === 'elder' && (await one("SELECT a.id FROM accounts a JOIN account_elders b ON a.id=b.account_id WHERE b.elder_id=? AND a.role='elder' AND a.id<>?", elderId, accountId))) fail(409, '该档案已有老人账号');
    }
    await run('DELETE FROM account_elders WHERE account_id=?', accountId);
    for (const elderId of values) await run('INSERT INTO account_elders VALUES(?,?)', accountId, elderId);
  }
  async function createAccount(input, actor) {
    const username = text(input.username, '账号', 32);
    if (!/^[a-zA-Z0-9_][a-zA-Z0-9_.-]{2,31}$/.test(username)) fail(400, '账号为 3～32 位字母、数字、下划线、点或短横线');
    if (!roles.includes(input.role)) fail(400, '无效角色');
    const displayName = text(input.displayName, '显示名称', 40);
    if (await one('SELECT id FROM accounts WHERE username=?', username)) fail(409, '账号已存在');
    const {
      salt,
      hash
    } = credentials(input.password);
    const id = randomUUID();
    await run('INSERT INTO accounts VALUES(?,?,?,?,?,?,?,?,?)', id, username, displayName, input.role, 1, hash, salt, now(), now());
    await bindings(id, input.role, input.elderIds || []);
    await audit(actor || id, '创建账号', 'account', id);
    return await publicUser(await getUser(id));
  }
  // Only the local operator can provision the fixed CMS identity.
  try {
    await store.request(() => transaction(async () => {
      const current = await one("SELECT * FROM accounts WHERE username='admin'");
      if (current && current.role !== 'admin') throw Error('admin 已被移动账号占用，请先处理账号冲突');
      if (!adminPassword) throw Error('请在 web/.env 中设置 CARE_ADMIN_PASSWORD');
      if (!current) {
        await createAccount({username:'admin', displayName:'系统管理员', role:'admin', password:adminPassword});
      } else if (!current.active || !matches(adminPassword, current) || current.username !== 'admin') {
        const {hash, salt} = credentials(adminPassword);
        await run("UPDATE accounts SET username='admin', active=1, password_hash=?,password_salt=?,updated_at=? WHERE id=?",hash,salt,now(),current.id);
        await run('DELETE FROM admin_sessions WHERE account_id=?',current.id);
        await audit(current.id,'更新本机管理员配置','account',current.id);
      }
    }));
  } catch (err) { await store.close(); throw err; }
  const cookieName = 'care_admin_session';
  function tokenFrom(req) {
    return (req.headers.cookie || '').split(';').map(x => x.trim()).find(x => x.startsWith(`${cookieName}=`))?.slice(cookieName.length + 1) || '';
  }
  async function sessionUser(req) {
    return await one('SELECT a.* FROM accounts a JOIN admin_sessions s ON a.id=s.account_id WHERE s.token_hash=? AND s.expires_at>? AND a.active=1', hashToken(tokenFrom(req)), now());
  }
  async function openSession(res, user) {
    await run('DELETE FROM admin_sessions WHERE expires_at<=?', now());
    const token = randomBytes(32).toString('hex');
    await run('INSERT INTO admin_sessions VALUES(?,?,?)', hashToken(token), user.id, new Date(Date.now() + 8 * 3600_000).toISOString());
    res.setHeader('Set-Cookie', `${cookieName}=${token}; HttpOnly; SameSite=Strict; Path=/; Max-Age=28800`);
  }
  const clearCookie = res => res.setHeader('Set-Cookie', `${cookieName}=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0`);
  const attempts = new Map();
  function rateLimit(req, scope = 'auth') {
    const key = scope + ':' + req.socket.remoteAddress;
    const bucket = attempts.get(key);
    if (!bucket || bucket.until < Date.now()) {
      attempts.set(key, {
        count: 1,
        until: Date.now() + 60_000
      });
      return;
    }
    if (++bucket.count > 10) fail(429, '尝试次数过多，请一分钟后重试');
  }
  function elderInput(input) {
    const age = Number(input.age);
    if (!['string', 'number'].includes(typeof input.age) || input.age === '' || !Number.isInteger(age) || age < 1 || age > 120) fail(400, '年龄须为 1～120 的整数');
    if (!['男', '女', '其他'].includes(input.sex) || typeof input.consent !== 'boolean') fail(400, '性别或授权状态不正确');
    return [text(input.name, '姓名', 40), age, input.sex, text(input.area, '社区', 80, false), text(input.address, '住址', 200, false), text(input.contact, '紧急联系人', 40), text(input.phone, '联系电话', 30, false), text(input.history, '慢性病与健康史', 1000, false), input.consent ? 1 : 0, text(input.relation, '关系', 30, false)];
  }
  function inviteHash(value) {
    const code = text(value, '绑定码', 32).replace(/[\s-]/g, '').toUpperCase();
    if (!/^[A-F0-9]{12}$/.test(code)) fail(400, '绑定码为12位字母和数字，请核对后重试');
    return hashToken(code);
  }
  async function mobileUser(digest) {
    const actor = await one('SELECT a.id,a.role FROM accounts a JOIN mobile_sessions s ON a.id=s.account_id WHERE s.digest=? AND s.expires>? AND a.active=1', digest, now());
    if (!actor || actor.role === 'admin') fail(401, '请重新登录');
    return actor;
  }
  async function manageInvite(route, input, digest) {
    // 签发及撤销在取得写锁后复核会话与授权，避免等待期间管理员已变更权限。
    const actor = await mobileUser(digest);
    if (actor.role !== 'elder') fail(403, '请由老人本人管理绑定码');
    const target = text(input.elderId ?? '', '老人', 80, route !== 'invite');
    const elder = await one(`SELECT e.id,e.consent FROM elders e
      JOIN account_elders b ON b.elder_id=e.id
      WHERE b.account_id=? AND (?='' OR e.id=?)`, actor.id, target, target);
    if (!elder || !elder.consent) fail(403, '关联或授权已变更，请刷新');
    if (route === 'invite') {
      const code = randomBytes(6).toString('hex').toUpperCase();
      const expiresAt = new Date(Date.now() + 15 * 60000).toISOString();
      await run('DELETE FROM family_invites WHERE expires_at<=? OR (elder_id=? AND used_by IS NULL)', now(), elder.id);
      await run('INSERT INTO family_invites(code_hash,elder_id,issuer_id,created_at,expires_at) VALUES(?,?,?,?,?)', hashToken(code), elder.id, actor.id, now(), expiresAt);
      await audit(actor.id, '生成子女绑定码', 'elder', elder.id);
      return {code: code.slice(0, 6) + '-' + code.slice(6), expiresAt};
    }
    const match = 'WHERE code_hash=? AND issuer_id=? AND elder_id=? AND used_by IS NULL AND expires_at>?';
    const params = [inviteHash(input.code), actor.id, elder.id, now()];
    if (route === 'invite-status') {
      const invite = await one('SELECT expires_at FROM family_invites ' + match, ...params);
      return invite ? {active: true, expiresAt: invite.expires_at} : {active: false};
    }
    const result = await run('DELETE FROM family_invites ' + match, ...params);
    const revoked = result.affectedRows === 1;
    if (revoked) await audit(actor.id, '撤销子女绑定码', 'elder', elder.id);
    return {ok: true, revoked};
  }
  // 只在写事务中消费绑定码，不接受客户端指定目标老人。
  async function consumeInvite(accountId, value) {
    if (!await one("SELECT id FROM accounts WHERE id=? AND role='family' AND active=1 FOR UPDATE", accountId)) fail(403, '子女账号不可用，请重新登录');
    const invite = await one(`SELECT i.* FROM family_invites i
      JOIN accounts a ON a.id=i.issuer_id AND a.role='elder' AND a.active=1
      JOIN account_elders b ON b.account_id=a.id AND b.elder_id=i.elder_id
      JOIN elders e ON e.id=i.elder_id AND e.consent=1
      WHERE i.code_hash=? FOR UPDATE`, inviteHash(value));
    if (!invite || invite.expires_at <= now() || invite.used_by && invite.used_by !== accountId) fail(400, '绑定码无效或已过期，请向老人获取新码');
    const linked = await one('SELECT account_id FROM account_elders WHERE account_id=? AND elder_id=?', accountId, invite.elder_id);
    if (invite.used_by && !linked) fail(400, '绑定码已使用，请向老人获取新码');
    if (!linked) {
      if ((await one('SELECT COUNT(*) n FROM account_elders WHERE account_id=?', accountId)).n >= 100) fail(400, '绑定老人数量已达上限');
      await run('INSERT INTO account_elders VALUES(?,?)', accountId, invite.elder_id);
    }
    if (!invite.used_by) {
      await run('UPDATE family_invites SET used_by=?,used_at=? WHERE code_hash=?', accountId, now(), invite.code_hash);
      await audit(accountId, '使用绑定码绑定老人', 'elder', invite.elder_id);
    }
    return invite.elder_id;
  }
  async function register(req, res, input) {
    rateLimit(req, 'register');
    if (!['elder', 'family'].includes(input.role)) fail(403, '自助注册仅限老人或子女');
    const allowed = ['username', 'password', 'displayName', 'role', 'profile', 'code', 'elderId'];
    if (Object.keys(input).some(k => !allowed.includes(k)) || input.elderId) fail(400, '注册不能指定已有档案、账号权限或绑定关系');
    const username = text(input.username, '账号', 32);
    await transaction(async () => {
      let elderIds = [];
      if (input.role === 'elder') {
        const profile = input.profile;
        if (!profile || typeof profile !== 'object' || Array.isArray(profile) || profile.consent !== true) fail(400, '请填写本人资料并同意健康资料采集授权');
        const values = elderInput({name: input.displayName, age: profile.age, sex: profile.sex, contact: profile.contact, phone: profile.phone ?? '', consent: true, area: '', address: '', history: '', relation: ''});
        const elderId = 'E' + randomUUID();
        const [name, age, sex, area, address, contact, phone, history, consent, relation] = values;
        await run('INSERT INTO elders VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', elderId, name, age, sex, area, address, contact, phone, history, '', consent, relation);
        elderIds = [elderId];
      } else if (input.profile != null) fail(400, '子女账号不建立本人健康档案');
      const account = await createAccount({username, password: input.password, displayName: input.displayName, role: input.role, elderIds});
      if (input.role === 'elder') await audit(account.id, '注册建立本人档案', 'elder', elderIds[0]);
      if (input.role === 'family' && input.code != null && input.code !== '') await consumeInvite(account.id, input.code);
    });
    return send(res, 201, {ok: true, username, role: input.role});
  }
  async function mobile(req, res, route) {
    if (req.method !== 'POST') fail(405, '请使用 POST');
    const input = await body(req);
    if (route === 'register') return await register(req, res, input);
    const digest = hashToken(req.headers.authorization || '');
    if (route === 'login') {
      rateLimit(req);
      const user = await one('SELECT * FROM accounts WHERE username=?', text(input.username, '账号', 32));
      if (!user || !user.active || !matches(input.password, user)) fail(401, '账号或密码错误，或账号已停用');
      if (user.role === 'admin') fail(403, '系统管理员请登录 Web 后台');
      const token = randomBytes(32).toString('hex');
      await run('DELETE FROM mobile_sessions WHERE expires<=?', now());
      await run('INSERT INTO mobile_sessions VALUES(?,?,?)', hashToken('Bearer ' + token), user.id, new Date(Date.now() + 86400000).toISOString());
      return send(res, 200, {
        token,
        role: user.role,
        name: user.display_name
      });
    }
    const actor = await mobileUser(digest);
    if (route === 'logout') {
      await run('DELETE FROM mobile_sessions WHERE digest=?', digest);
      return send(res, 200, {
        ok: true
      });
    }
    if (route === 'bind') {
      if (actor.role !== 'family') fail(403, '只有子女账号可以使用绑定码');
      rateLimit(req, 'bind:' + actor.id);
      const elderId = await transaction(async () => consumeInvite((await mobileUser(digest)).id, input.code));
      return send(res, 200, {ok: true, elderId});
    }
    if (['invite', 'invite-status', 'invite-revoke'].includes(route)) {
      if (route === 'invite') rateLimit(req, 'invite:' + actor.id);
      const operation = () => manageInvite(route, input, digest);
      return send(res, 200, route === 'invite-status' ? await operation() : await transaction(operation));
    }
    const elders = await all('SELECT e.id,e.name,e.age,e.consent,e.history FROM elders e JOIN account_elders b ON b.elder_id=e.id WHERE b.account_id=? ORDER BY e.id', actor.id);
    const id = text(input.elderId ?? '', '老人', 80, false);
    const elder = id ? elders.find(e => e.id === id) : elders[0];
    const day = new Date(Date.now() + 8 * 3600000).toISOString().slice(0, 10);
    const list = elders.map(e => ({
      id: e.id,
      name: e.name,
      age: e.age
    }));
    if (!elder) {
      if (route !== 'state') fail(403, '关联已解除，请刷新');
      return send(res, 200, {
        list,
        id: '',
        day,
        history: '',
        consent: false,
        records: [],
        plans: []
      });
    }
    const history = async () => (await all('SELECT id,role,content,created_at FROM assistant_messages WHERE account_id=? AND elder_id=? ORDER BY seq DESC LIMIT 40', actor.id, elder.id)).reverse();
    const appendMessage = async (role, content) => await run('INSERT INTO assistant_messages(id,account_id,elder_id,role,content,created_at) VALUES(?,?,?,?,?,?)', randomUUID(), actor.id, elder.id, role, content, now());
    if (route === 'assistant-history') {
      if (!elder.consent) fail(403, '请先登记健康资料采集授权');
      return send(res, 200, {
        messages: await history()
      });
    }
    if (route === 'assistant-clear') {
      if (!elder.consent) fail(403, '请先登记健康资料采集授权');
      if (assistantCalls.get(actor.id)?.busy) fail(409, '请等待当前回答完成后清空');
      await transaction(async () => {
        await run('DELETE FROM assistant_messages WHERE account_id=? AND elder_id=?', actor.id, elder.id);
        await run('DELETE FROM assistant_drafts WHERE account_id=? AND elder_id=? AND confirmed_at IS NULL', actor.id, elder.id);
      });
      return send(res, 200, {
        ok: true
      });
    }
    if (route === 'assistant-confirm') {
      if (!elder.consent) fail(403, '请先登记健康资料采集授权');
      const draft = await one('SELECT * FROM assistant_drafts WHERE id=? AND account_id=? AND elder_id=?', text(input.draftId, '草稿', 80), actor.id, elder.id);
      if (!draft) fail(404, '待确认记录不存在，请重新提问');
      if (draft.confirmed_at) return send(res, 200, {
        ok: true
      });
      if (draft.expires_at < now()) fail(409, '待确认记录已过期，请重新提问');
      await transaction(async () => {
        const latest=await one('SELECT confirmed_at,expires_at FROM assistant_drafts WHERE id=? FOR UPDATE',draft.id);
        if(latest.confirmed_at)return;
        if(latest.expires_at<now())fail(409,'待确认记录已过期，请重新提问');
        const values = measurementValues(JSON.parse(draft.payload));
        await run('INSERT INTO measurements VALUES(?,?,?,?,?,?,?,?,?,?)', draft.id, elder.id, actor.id, now(), ...values);
        await run('UPDATE assistant_drafts SET confirmed_at=? WHERE id=?', now(), draft.id);
        await audit(actor.id, '确认助手指标录入', 'elder', elder.id);
        await appendMessage('assistant', '指标已保存：' + describeMeasurement(JSON.parse(draft.payload)) + '。可在身体指标和历史记录中查看。');
      });
      return send(res, 200, {
        ok: true
      });
    }
    if (route === 'assistant' || route === 'voice-correct') {
      if (!elder.consent) fail(403, '请先登记健康资料采集授权');
      const message = text(input.message, '问题', 800);
      const respond = async payload => {
        await transaction(async () => {
          await appendMessage('user', message);
          await appendMessage('assistant', payload.answer);
        });
        return send(res, 200, payload);
      };
      const started = Date.now();
      for (const [id, call] of assistantCalls) if (!call.busy && started - call.since > 60000) assistantCalls.delete(id);
      const correcting=route==='voice-correct';
      const quotaKey=correcting?'voice:'+actor.id:actor.id;
      const previous = assistantCalls.get(quotaKey);
      if (previous?.busy) fail(409, '小康正在回答，请稍候');
      const call = previous && started - previous.since < 60000 ? previous : {
        since: started,
        count: 0,
        busy: false
      };
      if (call.count >= 6) fail(429, '提问较频繁，请稍后再试');
      call.count++;
      call.busy = true;
      assistantCalls.set(quotaKey, call);
      try {
        const plan = correcting ? await correctVoice(message) : await planner(message);
        // Recheck revocation while waiting on the model.
        if (!(await one('SELECT a.id FROM accounts a JOIN mobile_sessions s ON a.id=s.account_id WHERE a.id=? AND a.active=1 AND s.digest=? AND s.expires>?', actor.id, digest, now()))) fail(401, '请重新登录');
        if (!(await one('SELECT e.id FROM elders e JOIN account_elders b ON b.elder_id=e.id WHERE b.account_id=? AND e.id=? AND e.consent=1', actor.id, elder.id))) fail(403, '关联或授权已变更，请刷新');
        if (correcting) return send(res,200,plan);
        if (plan.action === 'chat') return await respond({
          answer: text(plan.reply, '回答', 4000),
          truncated: false
        });
        if (plan.action === 'read_recipes') {
          const recipes = (await all('SELECT title,tags,breakfast,lunch,dinner,note FROM recipes WHERE published=1 AND LENGTH(breakfast)>0 ORDER BY updated_at DESC,id')).filter(r => !r.tags.trim() || r.tags.split(/[,，]/).map(t => t.trim()).filter(Boolean).some(t => elder.history.includes(t))).slice(0, 10);
          const answer = recipes.length ? recipes.map(r => r.title + '\n早餐：' + r.breakfast + '\n午餐：' + r.lunch + '\n晚餐：' + r.dinner + '\n' + r.note).join('\n\n') : '当前没有适用的已发布食谱。';
          return await respond({
            answer,
            truncated: false
          });
        }
        if (plan.action === 'read_records') {
          const q = recordQuery(plan);
          const records = await all(`SELECT * FROM all_readings WHERE elder_id=? AND ${q.clause} AND (?='' OR ${beijingDay("time")}>=?) AND (?='' OR ${beijingDay("time")}<=?) ORDER BY time DESC,id DESC LIMIT ?`, elder.id, q.from, q.from, q.to, q.to, q.limit);
          const answer = records.length ? '查询到 ' + records.length + ' 条记录（最多 ' + q.limit + ' 条，时间为北京时间）：\n' + records.map(r => {
            const time = r.time.length === 19 ? r.time : new Date(Date.parse(r.time) + 8 * 3600000).toISOString().slice(0, 19).replace('T', ' ');
            return time + '：' + describeMeasurement(r);
          }).join('\n') : '所选范围内暂无已上传的对应指标记录。';
          return await respond({
            answer,
            truncated: false
          });
        }
        if (plan.action !== 'prepare_record') fail(400, '不支持的助手操作');
        if (!/记录|录入|上传|保存|记下|记一下|记个|记住|帮我记|录一下/.test(message)) fail(400, '如需保存，请明确说帮我记录，并提供测量数字');
        if (!plan.values || Object.keys(plan.values).some(k => !metrics.includes(k))) fail(400, '识别的指标字段无效');
        const values = measurementValues(plan.values);
        const spoken = new Set((message.match(/-?\d+(?:\.\d+)?/g) || []).map(Number));
        if (values.some(v => v !== null && !spoken.has(v))) fail(400, '请使用清楚的数字重新说明测量值，不能补填未提供的数据');
        const draftId = randomUUID(),
          created = now(),
          expires = new Date(Date.now() + 600000).toISOString();
        const payload = Object.fromEntries(metrics.flatMap((k, i) => values[i] === null ? [] : [[k, values[i]]]));
        await transaction(async () => {
          await run('DELETE FROM assistant_drafts WHERE expires_at<? AND confirmed_at IS NULL', created);
          await run('INSERT INTO assistant_drafts VALUES(?,?,?,?,?,?,NULL)', draftId, actor.id, elder.id, JSON.stringify(payload), created, expires);
        });
        return await respond({
          answer: '请核对 ' + elder.name + ' 的待录入指标：' + describeMeasurement(payload) + '。确认后才会保存，记录时间取确认时间。',
          truncated: false,
          draftId,
          draftSummary: describeMeasurement(payload)
        });
      } finally {
        call.busy = false;
      }
    }
    if (route === 'recipes') {
      if (!elder.consent) fail(403, '请先登记健康资料采集授权');
      const limit=input.limit===undefined ? 5 : input.limit;
      if (!Number.isInteger(limit)||limit<0||limit>30) fail(400,'分页数量无效');
      const category=text(input.category??'','栏目',20,false);
      const q=text(input.query??'','关键词',60,false).toLowerCase();
      const cursor=text(input.cursor??'','分页标记',140,false);
      // Filter by consent and audience before slicing so pages never leak hidden titles.
      const available=(await all(postSelect+' WHERE r.published=1 ORDER BY r.updated_at DESC,r.id DESC'))
        .filter(r=>applicable(r,elder) && (!category || r.category===category)
          && (!q || [r.title,r.article,r.category,r.breakfast,r.lunch,r.dinner].join(' ').toLowerCase().includes(q)));
      const key=r=>r.updated_at+'|'+r.id;
      const start=cursor?available.findIndex(r=>key(r)===cursor)+1:0;
      if(cursor&&!start)fail(409,'内容已更新，请下拉刷新');
      const recipes=available.slice(start,start+Math.min(limit||5,5)).map(({published,...r})=>({...r,cover:coverFor(r)}));
      return send(res,200,{recipes,nextCursor:start+recipes.length<available.length?key(recipes.at(-1)):''});
    }
    if (route === 'state') {
      if (!elder.consent) return send(res, 200, {
        list,
        id: elder.id,
        day,
        history: '',
        consent: false,
        records: [],
        plans: []
      });
      const records = await all(`SELECT id,time,heart,systolic,diastolic,oxygen,temp,glucose FROM all_readings WHERE elder_id=? ORDER BY time DESC,id DESC LIMIT 60`, elder.id);
      const plans = await Promise.all((await all('SELECT id,name,dose,times,active FROM med_plans WHERE elder_id=? ORDER BY id DESC', elder.id)).map(async p => ({
        ...p,
        active: !!p.active,
        times: p.times.split(','),
        taken: (await all('SELECT slot FROM med_taken WHERE plan_id=? AND day=?', p.id, day)).map(t => t.slot)
      })));
      return send(res, 200, {
        list,
        id: elder.id,
        day,
        history: elder.history,
        consent: !!elder.consent,
        records,
        plans
      });
    }
    if (!elder.consent) fail(403, '请先登记健康资料采集授权');
    if (route === 'record' || route === 'plan') {
      const key = text(input.key, '提交编号', 80);
      const uid = hashToken(JSON.stringify([actor.id, id, key]));
      const fingerprint = hashToken(JSON.stringify(Object.keys(input).sort().map(k => [k, input[k]])));
      const previous = await one('SELECT route,fingerprint FROM mobile_requests WHERE account_id=? AND elder_id=? AND request_key=?', actor.id, id, key);
      if (previous) {
        if (previous.route !== route || previous.fingerprint !== fingerprint) fail(409, '该提交编号已用于其他内容，请刷新后重新提交');
        return send(res, 200, {
          ok: true
        });
      }
      await transaction(async () => {
        const concurrent=await one('SELECT route,fingerprint FROM mobile_requests WHERE account_id=? AND elder_id=? AND request_key=?',actor.id,id,key);
        if(concurrent){
          if(concurrent.route!==route||concurrent.fingerprint!==fingerprint)fail(409,'该提交编号已用于其他内容');
          return;
        }
        if (route === 'record') {
          const values = measurementValues(input);
          await run('INSERT INTO measurements VALUES(?,?,?,?,?,?,?,?,?,?)', uid, id, actor.id, now(), ...values);
        } else {
          const times = [...new Set(text(input.times, '提醒时间', 60).split(/[,，]/).map(t => t.trim()))].sort();
          if (times.length > 6 || times.some(t => !/^([01]\d|2[0-3]):[0-5]\d$/.test(t))) fail(400, '请输入 1 到 6 个 HH:mm 时点，用逗号分隔');
          await run('INSERT INTO med_plans(id,elder_id,actor,name,dose,times) VALUES(?,?,?,?,?,?)', uid, id, actor.id, text(input.name, '药品名称', 40), text(input.dose, '用法说明', 100), times.join(','));
        }
        await run('INSERT INTO mobile_requests VALUES(?,?,?,?,?)', actor.id, id, key, route, fingerprint);
      });
    } else if (route === 'toggle' || route === 'take') {
      const plan = await one('SELECT * FROM med_plans WHERE id=? AND elder_id=?', text(input.planId, '计划', 80), id);
      if (!plan) fail(404, '计划不存在');
      if (route === 'toggle') {
        if (typeof input.active !== 'boolean') fail(400, '请指定启停状态');
        await run('UPDATE med_plans SET active=? WHERE id=?', Number(input.active), plan.id);
      } else {
        if (actor.role !== 'elder') fail(403, '仅老人本人可确认');
        if (!plan.active || input.day !== day || !plan.times.split(',').includes(input.slot)) fail(409, '计划或日期已变更，请刷新');
        await run('INSERT INTO med_taken VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE plan_id=med_taken.plan_id', plan.id, day, input.slot, actor.id);
      }
    } else fail(404, '接口不存在');
    send(res, 200, {
      ok: true
    });
  }
  async function api(req, res, url) {
    const method = req.method;
    if (!/^(127\.0\.0\.1|localhost)(:\d+)?$/.test(req.headers.host || '')) fail(403, '请使用本机后台地址');
    if (!['GET', 'HEAD'].includes(method) && req.headers.origin) {
      const allowed = [`http://${req.headers.host}`, 'http://127.0.0.1:5173', 'http://localhost:5173'];
      if (!allowed.includes(req.headers.origin) || req.headers['sec-fetch-site'] === 'cross-site') fail(403, '不允许跨站操作');
    }
    if (url.pathname.startsWith('/api/mobile/')) return await mobile(req, res, url.pathname.slice(12));
    if (method === 'GET' && url.pathname === '/api/health') return send(res, 200, {
      ok: true,
      service: 'zhiyi',
      mobileApi: 1
    });
    if (method === 'GET' && url.pathname === '/api/auth/status') return send(res, 200, {
      needsSetup: false
    });
    if (url.pathname === '/api/auth/setup') fail(404, '接口不存在');
    if (method === 'POST' && url.pathname === '/api/auth/login') {
      rateLimit(req);
      const input = await body(req);
      const user = await one('SELECT * FROM accounts WHERE username=?', text(input.username, '账号', 32));
      if (!user || !matches(input.password, user) || !user.active) fail(401, '账号或密码错误，或账号已停用');
      if (user.role !== 'admin' || user.username !== 'admin' || input.username !== 'admin') fail(403, '仅系统管理员可登录 Web 后台，请使用 App');
      await openSession(res, user);
      await audit(user.id, '登录后台', 'account', user.id);
      return send(res, 200, {
        user: await publicUser(user)
      });
    }
    // 旧无鉴权 API 不再提供，设备、重置和模拟上报路由均已移除。
    if (!url.pathname.startsWith('/api/admin/') && !['/api/auth/me', '/api/auth/logout'].includes(url.pathname)) fail(404, '接口不存在');
    const actor = await sessionUser(req);
    if (!actor) fail(401, '登录已失效，请重新登录');
    if (actor.role !== 'admin' || actor.username !== 'admin') fail(403, '需要系统管理员权限');
    if (method === 'GET' && url.pathname === '/api/auth/me') return send(res, 200, {
      user: await publicUser(actor)
    });
    if (method === 'POST' && url.pathname === '/api/auth/logout') {
      await body(req);
      await run('DELETE FROM admin_sessions WHERE token_hash=?', hashToken(tokenFrom(req)));
      clearCookie(res);
      return send(res, 200, {
        ok: true
      });
    }
    if(method==='POST' && url.pathname==='/api/admin/recipes/import') {
      await body(req);
      const count=await transaction(async()=>{
        let added=0;
        const base=Date.now();
        for(const [i,r] of library.entries()){
          if(await one('SELECT id FROM recipes WHERE id=?',r.id))continue;
          await run('INSERT INTO recipes VALUES(?,?,?,?,?,?,?,?,?)',r.id,r.title,'',r.breakfast,r.lunch,r.dinner,r.note,1,new Date(base-i).toISOString());
          await run('INSERT INTO recipe_articles VALUES(?,?,?,?)',r.id,r.category,r.article,r.source);
          await audit(actor.id,'发布科普文章','recipe',r.id);
          added++;
        }
        return added;
      });
      return send(res,200,{count});
    }
    if (method === 'GET' && url.pathname === '/api/admin/accounts') return send(res, 200, {
      accounts: await users(),
      usage: await one(`SELECT
        (SELECT COUNT(DISTINCT actor) FROM measurements) AS recorded,
        (SELECT COUNT(DISTINCT actor) FROM med_plans) AS planned,
        (SELECT COUNT(DISTINCT actor) FROM med_taken) AS taken,
        (SELECT COUNT(DISTINCT account_id) FROM assistant_messages WHERE role='user') AS chatted,
        (SELECT COUNT(DISTINCT ae.account_id) FROM account_elders ae JOIN accounts a ON a.id=ae.account_id WHERE a.role='family') AS linked`)
    });
    if (method === 'POST' && url.pathname === '/api/admin/accounts') {
      const input = await body(req);
      if (input.role === 'admin') fail(403, '管理员为固定账号');
      return send(res, 201, {
        account: await transaction(async () => await createAccount(input, actor.id))
      });
    }
    const accountMatch = url.pathname.match(/^\/api\/admin\/accounts\/([^/]+)(\/password)?$/);
    if (accountMatch && method === 'PATCH') {
      const current = await getUser(accountMatch[1]);
      if (!current) fail(404, '账号不存在');
      if (current.role === 'admin') fail(403, '管理员为固定账号');
      const input = await body(req);
      if (accountMatch[2]) {
        if (current.id === actor.id && !matches(input.currentPassword, actor)) fail(400, '当前密码不正确');
        const {
          salt,
          hash
        } = credentials(input.password);
        await transaction(async () => {
          await run('UPDATE accounts SET password_hash=?,password_salt=?,updated_at=? WHERE id=?', hash, salt, now(), current.id);
          await run('DELETE FROM family_invites WHERE issuer_id=? AND used_by IS NULL', current.id);
          await run('DELETE FROM mobile_sessions WHERE account_id=?', current.id);
          await run('DELETE FROM admin_sessions WHERE account_id=?', current.id);
          await audit(actor.id, '重置密码', 'account', current.id);
        });
        if (actor.id === current.id) clearCookie(res);
        return send(res, 200, {
          ok: true,
          requiresLogin: actor.id === current.id
        });
      }
      if (typeof input.active !== 'boolean') fail(400, '请明确账号启停状态');
      if (actor.id === current.id && !input.active) fail(400, '不能停用当前登录账号');
      const name = text(input.displayName, '显示名称', 40);
      await transaction(async () => {
        const existingIds = await boundIds(current.id);
        if (input.expectedElderIds !== undefined) {
          validateBindingList(input.expectedElderIds);
          if (existingIds.length !== input.expectedElderIds.length || existingIds.some(id => !input.expectedElderIds.includes(id))) {
            fail(409, '绑定关系已变更，本次修改未保存。请关闭对话框，刷新数据后重新编辑。');
          }
        }
        if (!input.active && current.role === 'admin' && (await one("SELECT COUNT(*) AS n FROM accounts WHERE role='admin' AND active=1")).n <= 1) fail(409, '必须保留一个启用的系统管理员');
        await bindings(current.id, current.role, input.elderIds);
        if (current.role === 'elder' && (!input.active || input.elderIds[0] !== existingIds[0])) {
          await run('DELETE FROM family_invites WHERE issuer_id=? AND used_by IS NULL', current.id);
        }
        await run('UPDATE accounts SET display_name=?,active=?,updated_at=? WHERE id=?', name, input.active ? 1 : 0, now(), current.id);
        await run('DELETE FROM mobile_sessions WHERE account_id=?', current.id);
        if (actor.id !== current.id) await run('DELETE FROM admin_sessions WHERE account_id=?', current.id);
        await audit(actor.id, '更新账号与绑定', 'account', current.id);
      });
      return send(res, 200, {
        account: await publicUser(await getUser(current.id))
      });
    }
    if (url.pathname === '/api/admin/recipes' && method === 'GET') return send(res, 200, {
      recipes: (await all(postSelect+' ORDER BY r.updated_at DESC,r.id DESC')).map(r => ({
        ...r,
        cover: coverFor(r),
        published: !!r.published
      }))
    });
    const recipeMatch = url.pathname.match(/^\/api\/admin\/recipes\/([^/]+)$/);
    if (url.pathname === '/api/admin/recipes' && method === 'POST' || recipeMatch && method === 'PATCH') {
      const input = await body(req);
      const meals=['breakfast','lunch','dinner'].map(k=>text(input[k]??'','餐次',500,false));
      const article=text(input.article??'','科普正文',4000,false);
      if(input.cover!==undefined && (typeof input.cover!=='string'||(input.cover&&!Object.hasOwn(covers,input.cover))))fail(400,'请从图库选择封面');
      const category=text(input.category??'家常菜','栏目',20);
      const source=text(input.source??'','资料来源',500,false);
      if(!['血糖','血压','家常菜','健康知识'].includes(category))fail(400,'请选择有效栏目');
      if(!article&&!meals.every(Boolean))fail(400,'请填写科普正文或完整三餐');
      if(meals.some(Boolean)&&!meals.every(Boolean))fail(400,'请补全三餐或全部留空');
      const values=[text(input.title,'标题',80),text(input.tags,'适用标签',120,false),...meals,text(input.note,'参考说明',500)];
      if (typeof input.published !== 'boolean') fail(400, '请指定发布状态');
      const id = recipeMatch ? recipeMatch[1] : randomUUID();
      await transaction(async () => {
        if (recipeMatch) {
          if (!(await one('SELECT id FROM recipes WHERE id=?', id))) fail(404, '食谱不存在');
          await run('UPDATE recipes SET title=?,tags=?,breakfast=?,lunch=?,dinner=?,note=?,published=?,updated_at=? WHERE id=?', ...values, Number(input.published), now(), id);
        } else await run('INSERT INTO recipes VALUES(?,?,?,?,?,?,?,?,?)', id, ...values, Number(input.published), now());
        await run('INSERT INTO recipe_articles VALUES(?,?,?,?) ON DUPLICATE KEY UPDATE category=?,article=?,source=?',id,category,article,source,category,article,source);
        if(input.cover!==undefined)await run('INSERT INTO recipe_covers VALUES(?,?) ON DUPLICATE KEY UPDATE cover=?',id,input.cover,input.cover);
        await audit(actor.id, input.published ? '发布食谱' : '保存食谱草稿', 'recipe', id);
      });
      return send(res, recipeMatch ? 200 : 201, {
        ok: true
      });
    }
    if (method === 'GET' && url.pathname === '/api/admin/elders') return send(res, 200, {
      elders: await elders()
    });
    const elderMatch = url.pathname.match(/^\/api\/admin\/elders\/([^/]+)$/);
    if (method === 'POST' && url.pathname === '/api/admin/elders' || method === 'PATCH' && elderMatch) {
      const input = elderInput(await body(req));
      const [name, age, sex, area, address, contact, phone, history, consent, relation] = input;
      const elderId = elderMatch ? elderMatch[1] : `E${randomUUID()}`;
      await transaction(async () => {
        if (elderMatch) {
          if (!(await one('SELECT id FROM elders WHERE id=?', elderId))) fail(404, '档案不存在');
          await run('UPDATE elders SET name=?,age=?,sex=?,area=?,address=?,contact=?,phone=?,history=?,consent=?,relation=? WHERE id=?', ...input, elderId);
          if (!consent) await run('DELETE FROM family_invites WHERE elder_id=? AND used_by IS NULL', elderId);
        } else {
          await run('INSERT INTO elders VALUES(?,?,?,?,?,?,?,?,?,?,?,?)', elderId, name, age, sex, area, address, contact, phone, history, '', consent, relation);
        }
        await audit(actor.id, elderMatch ? '编辑档案' : '创建档案', 'elder', elderId);
      });
      return send(res, elderMatch ? 200 : 201, {
        elders: await elders()
      });
    }
    if (method === 'GET' && url.pathname === '/api/admin/readings') {
      const elderId = url.searchParams.get('elderId') || '';
      const from = url.searchParams.get('from') || '';
      const to = url.searchParams.get('to') || '';
      if (from && !/^\d{4}-\d{2}-\d{2}$/.test(from) || to && !/^\d{4}-\d{2}-\d{2}$/.test(to) || from && to && from > to) fail(400, '日期范围不正确');
      const day = beijingDay("r.time");
      const filter = "WHERE (?='' OR r.elder_id=?) AND (?='' OR " + day + ">=?) AND (?='' OR " + day + "<=?)";
      const params = [elderId, elderId, from, from, to, to];
      const total = (await one(`SELECT COUNT(*) AS n FROM all_readings r ${filter}`, ...params)).n;
      const readings = await all(`SELECT r.id,r.elder_id AS elderId,e.name AS elderName,r.actor AS actorId,r.time,r.heart,r.systolic,r.diastolic,r.oxygen,r.temp,r.glucose FROM measurements r JOIN elders e ON e.id=r.elder_id ${filter} ORDER BY r.time DESC,r.id DESC LIMIT 200`, ...params);
      return send(res, 200, {
        readings,
        total,
        limit: 200
      });
    }
    if (method === 'GET' && url.pathname === '/api/admin/audit') {
      const logs = await all('SELECT l.id,a.username AS operator,l.action,l.target_type AS targetType,l.target_id AS targetId,l.created_at AS createdAt FROM admin_audit l LEFT JOIN accounts a ON a.id=l.actor_id ORDER BY l.created_at DESC,l.id DESC LIMIT 100');
      return send(res, 200, {
        logs
      });
    }
    fail(404, '接口不存在');
  }
  api.error = (res, status, message) => send(res, status, {
    error: message
  });
  api.close = () => store.close();
  const handler = (req, res, url) => store.request(async () => await api(req, res, url));
  handler.error = api.error;
  handler.close = api.close;
  return handler;
}
