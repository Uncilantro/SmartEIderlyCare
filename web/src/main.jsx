import {covers} from '../shared/covers.mjs';
import Dashboard from "./Dashboard";
import React, { useEffect, useRef, useState } from 'react';
import { createRoot } from 'react-dom/client';
import { BowlFood, Heartbeat, SquaresFour, UsersThree, IdentificationCard, ChartLineUp, ClipboardText, SignOut, ArrowClockwise, Plus, MagnifyingGlass, Key, PencilSimple, X, ShieldCheck, UserCircle, CaretRight, WarningCircle } from '@phosphor-icons/react';
import './style.css';
import './admin.css';
import './glass.css';

const roleNames = { admin: '系统管理员', elder: '老人', family: '子女' };
const navigation = [['overview', '后台概览', SquaresFour], ['accounts', '账号与绑定', UsersThree], ['elders', '老人档案', IdentificationCard], ['readings', '身体指标记录', ChartLineUp], ['recipes','食谱与科普',BowlFood], ['audit', '操作日志', ClipboardText]];
const newElder = { name: '', age: '', sex: '女', area: '', address: '', contact: '', phone: '', history: '', consent: false, relation: '' };
const formatTime = value => value ? new Date(value).toLocaleString('zh-CN', { hour12: false }) : '—';
async function request(url, options = {}) {
  const response = await fetch(url, { credentials: 'same-origin', signal: AbortSignal.timeout(10000), ...options, headers: { 'Content-Type': 'application/json', ...options.headers } });
  const result = await response.json();
  if (!response.ok) throw Object.assign(new Error(result.error || '请求失败'), { status: response.status });
  return result;
}
const json = (method, value) => ({ method, body: JSON.stringify(value) });
function Panel({ children, className = '' }) { return <section className={`panel ${className}`}>{children}</section>; }
function Pill({ children, good = true }) { return <span className={`pill ${good ? 'good' : 'neutral'}`}>{children}</span>; }
function Empty({ text = '暂无记录' }) { return <div className="empty"><ClipboardText size={28}/><strong>{text}</strong></div>; }
function Field({ label, children, full }) { return <label className={full ? 'full' : ''}><span>{label}</span>{children}</label>; }

function App() {
  const [phase, setPhase] = useState('loading'), [user, setUser] = useState(null), [page, setPage] = useState('overview');
  const [accounts, setAccounts] = useState([]), [elders, setElders] = useState([]), [readings, setReadings] = useState([]), [logs, setLogs] = useState([]);
  const [usage,setUsage]=useState({});
  const [recipes,setRecipes]=useState([]);
  const [total, setTotal] = useState(0), [loading, setLoading] = useState(false), [busy, setBusy] = useState(false);
  const [error, setError] = useState(''), [message, setMessage] = useState(''), [query, setQuery] = useState('');
  const [scope, setScope] = useState("all"), [modal, setModal] = useState(null), [form, setForm] = useState({});
  const [login, setLogin] = useState({ username: '', password: '', displayName: '' });
  const [filter, setFilter] = useState({ elderId: '', from: '', to: '' }), [appliedFilter, setAppliedFilter] = useState({ elderId: '', from: '', to: '' });
  const [updatedAt, setUpdatedAt] = useState('');
  const refreshId = useRef(0);
  const dialogRef = useRef(null);

  async function initialize() {
    setError(''); setPhase('loading');
    try {
      try { const me = await request('/api/auth/me'); setUser(me.user); setPhase('ready'); }
      catch (e) { if (e.status === 401) setPhase('login'); else throw e; }
    } catch (e) { setError(e.message); setPhase('failed'); }
  }
  useEffect(() => { initialize(); }, []);
  function clearData() { refreshId.current += 1; setLoading(false); setRecipes([]); setAccounts([]); setUsage({}); setElders([]); setReadings([]); setLogs([]); setTotal(0); setUpdatedAt(''); }
  function handleError(e) {
    setError(e.message);
    if (e.status === 401) { setUser(null); setPhase('login'); setModal(null); clearData(); }
  }
  async function refresh(selectedFilter = appliedFilter) {
    const requestId = ++refreshId.current;
    setLoading(true); setError('');
    try {
      const results = await Promise.allSettled([request('/api/admin/accounts'), request('/api/admin/elders'), request(`/api/admin/readings?${new URLSearchParams(selectedFilter)}`), request('/api/admin/audit'), request('/api/admin/recipes')]);
      if (requestId !== refreshId.current) return;
      const failure = results.find(r => r.status === 'rejected');
      if (failure) throw failure.reason;
      const [a, e, r, l, recipeResult] = results.map(r => r.value);
      setRecipes(recipeResult.recipes); setAccounts(a.accounts); setUsage(a.usage || {}); setElders(e.elders); setReadings(r.readings); setTotal(r.total); setLogs(l.logs); setAppliedFilter({ ...selectedFilter }); setUpdatedAt(new Date().toISOString());
    } catch (e) { if (requestId === refreshId.current) handleError(e); } finally { if (requestId === refreshId.current) setLoading(false); }
  }
  useEffect(() => { if (phase === 'ready') refresh(); }, [phase]);
  useEffect(() => {
    if (phase !== 'ready' || modal || loading || busy) return;
    let timer;
    function onReturn() {
      clearTimeout(timer);
      if (!document.hidden) timer = setTimeout(() => refresh(appliedFilter), 120);
    }
    window.addEventListener('focus', onReturn);
    document.addEventListener('visibilitychange', onReturn);
    return () => {
      clearTimeout(timer);
      window.removeEventListener('focus', onReturn);
      document.removeEventListener('visibilitychange', onReturn);
    };
  }, [phase, modal, loading, busy, appliedFilter]);
  useEffect(() => { if (!message) return; const timer = setTimeout(() => setMessage(''), 4500); return () => clearTimeout(timer); }, [message]);
  useEffect(() => {
    if (!modal) return;
    const previous = document.activeElement;
    dialogRef.current?.querySelector('input:not(:disabled),select:not(:disabled),button')?.focus();
    return () => previous?.focus();
  }, [modal]);
  function dialogKeys(event) {
    if (event.key === 'Escape' && !busy) { setModal(null); setError(''); setForm({}); }
    if (event.key !== 'Tab') return;
    const controls = [...dialogRef.current.querySelectorAll('button:not(:disabled),input:not(:disabled),select:not(:disabled),textarea:not(:disabled)')];
    const first = controls[0], last = controls.at(-1);
    if (event.shiftKey && document.activeElement === first) { event.preventDefault(); last?.focus(); }
    else if (!event.shiftKey && document.activeElement === last) { event.preventDefault(); first?.focus(); }
  }
  async function importGuides(){
    if(!window.confirm('确认发布内置的 12 篇饮食科普？已导入的文章会保留原有修改和发布状态。'))return;
    setBusy(true);setError('');
    try{
      const result=await request('/api/admin/recipes/import',json('POST',{}));
      setMessage('已新增 '+result.count+' 篇，原有内容保持不变');
      await refresh();
    }catch(e){handleError(e)}finally{setBusy(false)}
  }
  function navigate(next) { setPage(next); setScope('all'); setQuery(''); window.scrollTo(0,0); setError(''); }
  function open(kind, value = {}) {
    setError(''); setModal({ kind, id: value.id });
    if (kind === 'account') setForm(value.id
      ? { ...value, elderIds: [...value.elderIds], expectedElderIds: [...value.elderIds] }
      : { username: '', displayName: '', role: 'family', password: '', active: true, elderIds: [] });
    if(kind==='recipe')setForm({title:'',cover:'',category:'健康知识',article:'',source:'',tags:'',breakfast:'',lunch:'',dinner:'',note:'仅供科普参考，请结合个人情况并遵医嘱。',published:false,...value});
    if (kind === 'elder') setForm({ ...newElder, ...value });
    if (kind === 'password') setForm({ password: '', currentPassword: '', label: value.username });
  }
  async function authenticate(e) {
    e.preventDefault(); setBusy(true); setError('');
    try {
      const result = await request('/api/auth/login', json('POST', login));
      setUser(result.user); setLogin({ username: '', password: '', displayName: '' }); setPhase('ready'); setPage("overview"); setScope("all"); setQuery("");
    } catch (e) { setError(e.message); } finally { setBusy(false); }
  }
  async function logout() {
    setBusy(true); setError('');
    try { await request('/api/auth/logout', json('POST', {})); setUser(null); clearData(); setPhase('login'); }
    catch (e) { handleError(e); } finally { setBusy(false); }
  }
  async function save(e) {
    e.preventDefault(); setBusy(true); setError('');
    try {
      let result;
      if (modal.kind === 'account') result = await request(`/api/admin/accounts${modal.id ? `/${modal.id}` : ''}`, json(modal.id ? 'PATCH' : 'POST', form));
      if(modal.kind==='recipe')result=await request('/api/admin/recipes'+(modal.id?'/'+modal.id:''),json(modal.id?'PATCH':'POST',form));
      if (modal.kind === 'elder') result = await request(`/api/admin/elders${modal.id ? `/${modal.id}` : ''}`, json(modal.id ? 'PATCH' : 'POST', form));
      if (modal.kind === 'password') result = await request(`/api/admin/accounts/${modal.id}/password`, json('PATCH', form));
      if (modal.kind === 'account' && modal.id === user.id) setUser(result.account);
      setModal(null); setForm({});
      if (result.requiresLogin) { setUser(null); clearData(); setPhase('login'); setMessage('密码已修改，请重新登录'); }
      else { setMessage('修改已保存'); await refresh(); }
    } catch (e) { handleError(e); } finally { setBusy(false); }
  }
  const elderName = id => elders.find(e => e.id === id)?.name || id;
  const field = (key, value) => setForm(prev => ({ ...prev, [key]: value }));
  const scoped = accounts.filter(a=>scope==='all'||a.role===scope);
  const filteredAccounts = scoped.filter(a => `${a.username} ${a.displayName} ${roleNames[a.role]}`.includes(query));
  const related = id => accounts.filter(a=>a.elderIds.includes(id));
  const owners = id => related(id).filter(a=>a.role==='elder').map(a=>a.username).join('、') || '未绑定本人账号';
  const identities = id => <div className="identities"><span>本人 · {owners(id)}</span>{related(id).filter(a=>a.role==='family').map(a=><span key={a.id}>子女 · {a.username}</span>)}</div>;
  const audience = recipe => {
    const tags=recipe.tags.split(/[,，]/).map(t=>t.trim()).filter(Boolean);
    const eligible=elders.filter(e=>e.consent && (!recipe.tags.trim() || tags.some(t=>e.history.includes(t))));
    const ids=new Set(eligible.map(e=>e.id));
    const matches=accounts.filter(a=>a.active && a.elderIds.some(id=>ids.has(id)));
    return <div className="audience"><strong>{recipe.published?'适用账号':'发布后适用账号'} · {matches.length}</strong>
      <div className="identities">{matches.map(a=><span key={a.id}>{roleNames[a.role]} · {a.displayName}（{a.username}）</span>)}
      {!matches.length && '暂无匹配的已启用账号'}</div></div>;
  };
  const filteredElders = elders.filter(e => `${e.name} ${e.area} ${related(e.id).map(a=>a.username).join(" ")}`.includes(query));

  if (['loading', 'failed'].includes(phase)) return <div className="connection-screen"><ShieldCheck size={42}/><h1>{phase === 'loading' ? '正在连接管理后台' : '无法连接后台'}</h1>{error && <p role="alert">{error}</p>}{phase === 'failed' && <button className="primary-btn" onClick={initialize}>重新连接</button>}</div>;
  if (phase !== 'ready') return <main className="admin-login"><div className="login-story"><div className="brand-mark"><Heartbeat size={30}/></div><span className="eyebrow">ZHIYI ADMIN</span><h1>知颐<br/>智慧养老管理后台</h1><p>集中管理全部账号、老人档案和已发布食谱。</p><div className="login-scope"><ShieldCheck size={24}/><span>老年端与子女端使用 App<br/>此处仅供系统管理员登录</span></div></div><form className="login-card" onSubmit={authenticate}><span className="eyebrow">ZHIYI CMS</span><h2>系统管理员登录</h2><p>使用系统管理员账号进入知颐后台。</p><div className="form-grid"><Field label="系统管理员账号" full><input autoComplete="username" required minLength={3} maxLength={32} value={login.username} onChange={e => setLogin({ ...login, username: e.target.value })}/></Field><Field label="密码" full><input type="password" required minLength={10} maxLength={128} autoComplete="current-password" value={login.password} onChange={e => setLogin({ ...login, password: e.target.value })}/></Field></div>{error && <div className="error-banner" role="alert">{error}</div>}<button className="primary-btn login-submit" disabled={busy}>{busy ? '正在处理…' : '登录后台'}</button><small>仅限固定管理员账号登录。</small></form></main>;

  return <div className="app admin-app"><aside className="sidebar"><div className="brand"><img className="brand-mark" src="/ui/avatars/admin.svg" alt="系统管理员"/><div><strong>知颐</strong><small>智慧养老 · 内容管理</small></div></div><div className="sidebar-caption">管理工作台</div><nav aria-label="后台导航">{navigation.map(([key, label, Icon]) => <button key={key} className={`nav-item ${page === key ? 'active' : ''}`} onClick={() => navigate(key)}><Icon size={20}/>{label}</button>)}</nav><div className="sidebar-bottom"><div className="status-line"><ShieldCheck size={18}/>系统管理员工作空间</div><p className="sidebar-help">面向账号和资料维护<br/>数据由 MySQL 统一管理</p></div></aside>
    <main className="main"><header className="topbar"><div className="top-left"><button className="icon-button mobile-only" aria-label="操作日志" onClick={()=>navigate("audit")}><ClipboardText size={23}/></button><span className="breadcrumb">管理后台<CaretRight size={14}/>{navigation.find(n => n[0] === page)?.[1]}</span></div><div className="top-actions"><span className="admin-user"><UserCircle size={32}/>{user.displayName}</span><button className="secondary-btn" disabled={busy} onClick={logout}><SignOut size={17}/>退出</button></div></header>
    <div className="content"><div className="view" key={page}><div className="section-title"><div><span className="eyebrow">ZHIYI / ADMIN</span><h2>{navigation.find(n => n[0] === page)?.[1]}</h2><p>{({ overview: '查看新增用户、功能使用和近期注册情况。', accounts: '老人账号对应本人档案，子女端账号管理获授权绑定的老人。', elders: '维护基本资料、慢性病与健康史，以及资料采集授权。', readings: '按老人和记录日期查询身体指标。', recipes:'管理员发布饮食科普和三餐建议，老人和子女在 App 阅读。', audit: '查看最近 100 条后台账号与档案操作记录。' })[page]}</p></div><button className="secondary-btn" disabled={loading || busy} onClick={() => refresh()}><ArrowClockwise size={17}/>{loading ? '刷新中…' : '刷新数据'}</button></div>
    {error && !modal && <div className="error-banner" role="alert"><WarningCircle size={18}/>{error}；可尝试刷新。</div>}<div className="sync-note" role="status">{loading ? '正在加载后台数据…' : `最近刷新：${updatedAt ? formatTime(updatedAt) : '尚未加载'}`}</div>
    {page === 'overview' && <Dashboard accounts={accounts} usage={usage} elders={elders} recipes={recipes} navigate={navigate}/>}
    {page === 'accounts' && <div className="selector" aria-label="按角色筛选">{Object.entries({all:'全部',...roleNames}).map(([key,label])=>
      <button key={key} aria-pressed={scope===key} onClick={()=>setScope(key)}><b>{key==='all'?accounts.length:accounts.filter(a=>a.role===key).length}</b>{label}</button>)}</div>}
    {page === 'accounts' && <><div className="toolbar"><div className="searchbox"><MagnifyingGlass size={19}/><input aria-label="搜索账号" placeholder="搜索账号、名称或角色" value={query} onChange={e => setQuery(e.target.value)}/></div><button className="primary-btn" disabled={loading} onClick={() => open('account')}><Plus size={18}/>新建账号</button></div><Panel><div className="table-scroll"><table><thead><tr><th>账号 / 名称</th><th>角色</th><th>关联老人</th><th>状态</th><th>管理</th></tr></thead><tbody>{filteredAccounts.map(a => <tr key={a.id}><td><strong>{a.displayName}</strong><small className="cell-sub">{a.username}{a.id === user.id ? ' · 当前账号' : ''}</small></td><td>{roleNames[a.role]}</td><td>{a.elderIds.map(elderName).join('、') || '—'}</td><td><Pill good={a.active}>{a.active ? '已启用' : '已停用'}</Pill></td><td>{a.role==="admin"?<span className="muted">固定账号</span>:<div className="row-actions"><button className="secondary-btn" onClick={() => open('account', a)}><PencilSimple size={15}/>编辑与绑定</button><button className="secondary-btn" onClick={() => open('password', a)}><Key size={15}/>重置密码</button></div>}</td></tr>)}</tbody></table></div>{!filteredAccounts.length && <Empty text="没有匹配的账号"/>}</Panel></>}
    {page === 'elders' && <><div className="toolbar"><div className="searchbox"><MagnifyingGlass size={19}/><input aria-label="搜索老人档案" placeholder="搜索姓名、账号或社区" value={query} onChange={e => setQuery(e.target.value)}/></div><button className="primary-btn" disabled={loading} onClick={() => open('elder')}><Plus size={18}/>新建档案</button></div><Panel><div className="table-scroll"><table><thead><tr><th>老人</th><th>社区</th><th>慢性病与健康史</th><th>紧急联系人</th><th>采集授权</th><th>管理</th></tr></thead><tbody>{filteredElders.map(e => <tr key={e.id}><td><strong>{e.name}</strong><small className="cell-sub">{e.age} 岁 · {e.sex}</small>{identities(e.id)}</td><td>{e.area || '未填写'}</td><td>{e.history || '未填写'}</td><td>{e.contact}<small className="cell-sub">{e.phone || '无电话'}</small></td><td><Pill good={e.consent}>{e.consent ? '已授权' : '未授权'}</Pill></td><td><button className="secondary-btn" onClick={() => open('elder', e)}><PencilSimple size={15}/>编辑档案</button></td></tr>)}</tbody></table></div>{!filteredElders.length && <Empty text="没有匹配的档案"/>}</Panel></>}
    {page === 'readings' && <><form className="admin-filter" onSubmit={e => { e.preventDefault(); refresh(filter); }}><label>老人<select value={filter.elderId} onChange={e => setFilter({ ...filter, elderId: e.target.value })}><option value="">全部老人</option>{elders.map(e => <option key={e.id} value={e.id}>{e.name} · {owners(e.id)}</option>)}</select></label><label>开始日期<input type="date" value={filter.from} max={filter.to || undefined} onChange={e => setFilter({ ...filter, from: e.target.value })}/></label><label>结束日期<input type="date" value={filter.to} min={filter.from || undefined} onChange={e => setFilter({ ...filter, to: e.target.value })}/></label><button className="primary-btn" disabled={loading}>查询记录</button></form><Panel><div className="panel-head"><h3>身体指标记录</h3><span className="muted">符合条件 {total} 条，最多显示最近 200 条</span></div><div className="table-scroll"><table><thead><tr><th>老人</th><th>记录时间</th><th>心率（次/分）</th><th>血压（mmHg）</th><th>血氧（%）</th><th>体温（℃）</th><th>血糖（mmol/L）</th></tr></thead><tbody>{readings.map(r => <tr key={r.id}><td><strong>{r.elderName}</strong>{identities(r.elderId)}<small className="cell-sub">录入账号 · {accounts.find(a=>a.id===r.actorId)?.username || "未知"}</small></td><td>{formatTime(r.time)}</td><td>{r.heart ?? '未测'}</td><td>{r.systolic != null ? `${r.systolic}/${r.diastolic}` : '未测'}</td><td>{r.oxygen ?? '未测'}</td><td>{r.temp ?? '未测'}</td><td>{r.glucose ?? '未测'}</td></tr>)}</tbody></table></div>{!readings.length && <Empty text="当前范围没有身体指标记录"/>}</Panel></>}
    {page==='recipes'&&<>
      <div className="toolbar posts-tools">
        <div className="searchbox"><MagnifyingGlass size={18}/><input aria-label="搜索文章" placeholder="搜索标题、栏目或正文" value={query} onChange={e=>setQuery(e.target.value)}/></div>
        <button className="secondary-btn" disabled={busy||loading} onClick={importGuides}>导入默认科普</button>
        <button className="primary-btn" onClick={()=>open('recipe')}><Plus size={18}/>新建文章</button>
      </div>
      <div className="posts">
        {recipes.filter(r=>[r.title,r.article,r.category,r.tags].join(' ').includes(query.trim())).map(r=>
          <Panel key={r.id} className="post">
            <header><span><BowlFood size={21}/> {r.category}</span><Pill good={r.published}>{r.published?'已发布':'未发布'}</Pill><small>{formatTime(r.updated_at)}</small></header>
            <h3>{r.title}</h3>
            {r.cover&&<img className="guide-cover" src={`/ui/guides/${r.cover}.jpg`} loading="lazy" alt={covers[r.cover]}/>}
            <p className="summary">{r.article||r.breakfast}</p>
            <details><summary>查看完整内容</summary>
              <p>{r.article}</p>
              {r.breakfast&&<dl>{[['早餐',r.breakfast],['午餐',r.lunch],['晚餐',r.dinner]].map(([k,v])=><React.Fragment key={k}><dt>{k}</dt><dd>{v}</dd></React.Fragment>)}</dl>}
              <p>{r.note}</p>{r.source&&<p>来源 · {r.source}</p>}
            </details>
            <p className="muted">{r.tags?'适用标签 · '+r.tags:'全部已授权老人'}</p>
            {audience(r)}
            <button className="secondary-btn" onClick={()=>open('recipe',r)}><PencilSimple size={16}/>编辑与发布</button>
          </Panel>)}
      </div>
      {!recipes.some(r=>[r.title,r.article,r.category,r.tags].join(' ').includes(query.trim()))&&<Panel><Empty text={query?'没有匹配的文章':'暂无文章，可导入科普或新建文章'}/></Panel>}
    </>}
    {page === 'audit' && <Panel><div className="table-scroll"><table><thead><tr><th>时间</th><th>操作账号</th><th>操作内容</th><th>对象类型</th><th>对象编号</th></tr></thead><tbody>{logs.map(l => <tr key={l.id}><td>{formatTime(l.createdAt)}</td><td>{l.operator}</td><td>{l.action}</td><td>{l.targetType === 'elder' ? '老人档案' : l.targetType==='recipe'?'食谱':'账号'}</td><td className="audit-id">{l.targetId}</td></tr>)}</tbody></table></div>{!logs.length && <Empty/>}</Panel>}
    </div></div></main>

    {message && <div className="toast" role="status"><ShieldCheck size={18}/>{message}</div>}
    {modal && <div className="modal-backdrop"><section ref={dialogRef} onKeyDown={dialogKeys} className="modal" role="dialog" aria-modal="true" aria-labelledby="modal-title"><div className="modal-head"><h2 id="modal-title">{modal.kind === 'account' ? modal.id ? '编辑账号与绑定' : '新建账号' : modal.kind === 'elder' ? modal.id ? '编辑老人档案' : '新建老人档案' : modal.kind==='recipe'?'编辑食谱与科普':'重置账号密码'}</h2><button className="icon-button" aria-label="关闭对话框" disabled={busy} onClick={() => { setModal(null); setError(''); setForm({}); }}><X size={22}/></button></div><form onSubmit={save}><p className="form-note">{modal.kind === 'password' ? `为 ${form.label} 设置新密码，保存后该账号已有登录会话失效。` : '修改将保存到后台数据库。请核对资料及授权后保存。'}</p><div className="form-grid">
    {modal.kind === 'account' && <><Field label="账号"><input required minLength={3} maxLength={32} disabled={!!modal.id} autoComplete="off" value={form.username} onChange={e => field('username', e.target.value)}/></Field><Field label="显示名称"><input required maxLength={40} value={form.displayName} onChange={e => field('displayName', e.target.value)}/></Field><Field label="角色"><select disabled={!!modal.id} value={form.role} onChange={e => setForm({ ...form, role: e.target.value, elderIds: [] })}>{Object.entries(roleNames).filter(([k])=>k!=="admin").map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></Field>{!modal.id && <Field label="初始密码（至少 10 位）"><input type="password" required minLength={10} maxLength={128} autoComplete="new-password" value={form.password} onChange={e => field('password', e.target.value)}/></Field>}{modal.id && <Field label="账号状态"><select disabled={modal.id === user.id} value={String(form.active)} onChange={e => field('active', e.target.value === 'true')}><option value="true">启用</option><option value="false">停用</option></select></Field>}{form.role === 'elder' && <Field label="本人老人档案（唯一）" full><select required value={form.elderIds[0] || ''} onChange={e => field('elderIds', e.target.value ? [e.target.value] : [])}><option value="">请选择档案</option>{elders.map(e => <option key={e.id} value={e.id}>{e.name} · {owners(e.id)} · {e.age} 岁</option>)}</select></Field>}{form.role === 'family' && <div className="full binding-box"><strong>绑定老人（可多选）</strong><p>请在核验授权后绑定。子女端只管理这些老人，不建立自己的健康档案。</p>{elders.map(e => <label className="checkbox" key={e.id}><input type="checkbox" checked={form.elderIds.includes(e.id)} onChange={event => field('elderIds', event.target.checked ? [...form.elderIds, e.id] : form.elderIds.filter(id => id !== e.id))}/>{e.name} · {owners(e.id)} · {e.age} 岁</label>)}{!elders.length && <p>请先新建老人档案。</p>}</div>}</>}
    {modal.kind==='recipe'&&<><Field label="文章标题" full><input required maxLength={80} value={form.title} onChange={e=>field('title',e.target.value)}/></Field><Field label="栏目" full><select value={form.category} onChange={e=>field('category',e.target.value)}>{['健康知识','血糖','血压','家常菜'].map(t=><option key={t}>{t}</option>)}</select></Field>
    <div className="full"><fieldset className="cover-select"><legend>文章封面</legend>
        <div>{Object.entries({'':'不配图',...covers}).map(([key,label])=>
          <button type="button" key={key} aria-pressed={form.cover===key} onClick={()=>field('cover',key)}>
          {key?<img src={`/ui/guides/${key}.jpg`} alt=""/>:<span className="plain-cover">Aa</span>}{label}</button>)}</div>
        </fieldset></div>
    <Field label="科普正文（可分段，最多 4000 字）" full><textarea rows={7} maxLength={4000} required={!form.breakfast} value={form.article} onChange={e=>field('article',e.target.value)}/></Field>
    <Field label="资料来源（机构、文章名或链接）" full><input maxLength={500} value={form.source} onChange={e=>field('source',e.target.value)}/></Field>
    <Field label="慢性病标签（留空时全部已授权老人可见）"  full><input maxLength={120} value={form.tags} onChange={e=>field('tags',e.target.value)} placeholder="例如 高血压,糖尿病"/></Field><p className="full muted">可只发科普文章。如附一日食谱，请填全三餐。</p>{[['breakfast','早餐'],['lunch','午餐'],['dinner','晚餐'],['note','参考说明']].map(([k,label])=><Field key={k} label={label} full><textarea required={k==="note"||!!(form.breakfast||form.lunch||form.dinner)} maxLength={500} value={form[k]} onChange={e=>field(k,e.target.value)}/></Field>)}<label className="checkbox full"><input type="checkbox" checked={form.published} onChange={e=>field('published',e.target.checked)}/>发布到老人和子女 App（取消勾选即停用）</label></>}
    {modal.kind === 'elder' && <>{[['name', '姓名'], ['age', '年龄'], ['area', '所属社区'], ['address', '住址'], ['contact', '紧急联系人'], ['phone', '联系电话'], ['relation', '联系人关系']].map(([key, label]) => <Field key={key} label={label}><input required={['name', 'age', 'contact'].includes(key)} type={key === 'age' ? 'number' : 'text'} min={key === 'age' ? 1 : undefined} max={key === 'age' ? 120 : undefined} step={key === 'age' ? 1 : undefined} maxLength={key === 'address' ? 200 : key === 'phone' || key === 'relation' ? 30 : key === 'area' ? 80 : 40} value={form[key]} onChange={e => field(key, e.target.value)}/></Field>)}<Field label="性别"><select value={form.sex} onChange={e => field('sex', e.target.value)}>{['女', '男', '其他'].map(v => <option key={v}>{v}</option>)}</select></Field><Field label="慢性病与健康史" full><textarea rows={3} maxLength={1000} value={form.history} onChange={e => field('history', e.target.value)}/></Field><label className="checkbox full"><input type="checkbox" checked={form.consent} onChange={e => field('consent', e.target.checked)}/>已取得健康资料采集授权</label></>}
    {modal.kind === 'password' && <>{modal.id === user.id && <Field label="当前密码" full><input type="password" required autoComplete="current-password" value={form.currentPassword} onChange={e => field('currentPassword', e.target.value)}/></Field>}<Field label="新密码（10～128 位）" full><input type="password" required minLength={10} maxLength={128} autoComplete="new-password" value={form.password} onChange={e => field('password', e.target.value)}/></Field></>}
    </div>{error && <div className="error-banner" role="alert">{error}</div>}<div className="modal-actions"><button type="button" className="secondary-btn" disabled={busy} onClick={() => { setModal(null); setError(''); setForm({}); }}>取消</button><button type="submit" className="primary-btn" disabled={busy}>{busy ? '正在保存…' : modal.kind==='recipe' ? form.published?'保存并发布':'保存为未发布' : '保存'}</button></div></form></section></div>}
  </div>;
}
createRoot(document.getElementById('root')).render(<App/>);
