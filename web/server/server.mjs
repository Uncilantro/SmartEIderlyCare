import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { DatabaseSync } from 'node:sqlite';
import { seed, assess } from '../src/data.js';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const dbPath=path.join(root,'database','zhiyi.sqlite');
const demoPath=path.join(root,'database','demo-seed.sqlite');
if(!fs.existsSync(dbPath)&&fs.existsSync(demoPath))fs.copyFileSync(demoPath,dbPath);
const db=new DatabaseSync(dbPath);
db.exec(fs.readFileSync(path.join(root,'database','schema.sql'),'utf8'));
const port=Number(process.env.PORT||3001);

function inTransaction(fn){db.exec('BEGIN IMMEDIATE');try{const value=fn();db.exec('COMMIT');return value}catch(error){db.exec('ROLLBACK');throw error}}
function id(prefix){return `${prefix}${Date.now()}${Math.floor(Math.random()*10000)}`}
function rows(sql,...params){return db.prepare(sql).all(...params)}
function row(sql,...params){return db.prepare(sql).get(...params)}
function value(key){return JSON.parse(row('SELECT value FROM settings WHERE key=?',key)?.value||'null')}
function store(key,data){db.prepare('INSERT INTO settings(key,value) VALUES(?,?) ON CONFLICT(key) DO UPDATE SET value=excluded.value').run(key,JSON.stringify(data))}
function insertSeed(){
  inTransaction(()=>{
    for(const e of seed.elders)db.prepare('INSERT INTO elders VALUES(?,?,?,?,?,?,?,?,?,?,?,?)').run(e.id,e.name,e.age,e.sex,e.area,e.address,e.contact,e.phone,e.history,e.deviceId,e.consent?1:0,e.relation);
    for(const d of seed.devices)db.prepare('INSERT INTO devices VALUES(?,?,?,?,?)').run(d.id,d.model,d.elderId,d.status,d.battery);
    for(const r of seed.readings)db.prepare('INSERT INTO readings VALUES(?,?,?,?,?,?,?,?,?)').run(r.id,r.elderId,r.time,r.heart,r.systolic,r.diastolic,r.oxygen,r.temp,r.fall?1:0);
    for(const a of seed.alerts)db.prepare('INSERT INTO alerts VALUES(?,?,?,?,?,?,?,?)').run(a.id,a.elderId,a.time,a.level,a.title,a.detail,a.status,a.note);
    for(const n of seed.notifications)db.prepare('INSERT INTO notifications VALUES(?,?,?,?,?,?,?)').run(n.id,n.alertId,n.elderId,n.time,n.channel,n.recipient,n.status);
    store('rules',seed.rules);store('channel',seed.channel);
  });
}
if(!row('SELECT id FROM elders LIMIT 1'))insertSeed();

function state(){return {
  elders:rows('SELECT * FROM elders ORDER BY rowid').map(e=>({id:e.id,name:e.name,age:e.age,sex:e.sex,area:e.area,address:e.address,contact:e.contact,phone:e.phone,history:e.history,deviceId:e.device_id,consent:!!e.consent,relation:e.relation})),
  devices:rows('SELECT * FROM devices ORDER BY rowid').map(d=>({id:d.id,model:d.model,elderId:d.elder_id,status:d.status,battery:d.battery})),
  readings:rows('SELECT * FROM readings ORDER BY time DESC').map(r=>({id:r.id,elderId:r.elder_id,time:r.time,heart:r.heart,systolic:r.systolic,diastolic:r.diastolic,oxygen:r.oxygen,temp:r.temp,fall:!!r.fall})),
  alerts:rows('SELECT * FROM alerts ORDER BY time DESC').map(a=>({id:a.id,elderId:a.elder_id,time:a.time,level:a.level,title:a.title,detail:a.detail,status:a.status,note:a.note})),
  notifications:rows('SELECT * FROM notifications ORDER BY time DESC').map(n=>({id:n.id,alertId:n.alert_id,elderId:n.elder_id,time:n.time,channel:n.channel,recipient:n.recipient,status:n.status})),
  rules:value('rules')||seed.rules,channel:value('channel')||'站内信',
}}
function send(res,status,payload){const body=JSON.stringify(payload);res.writeHead(status,{'Content-Type':'application/json; charset=utf-8','Content-Length':Buffer.byteLength(body),'Cache-Control':'no-store'});res.end(body)}
function fail(status,message){const e=new Error(message);e.status=status;throw e}
async function body(req){let raw='';for await(const chunk of req){raw+=chunk;if(raw.length>100_000)fail(413,'请求内容过大')}try{return JSON.parse(raw||'{}')}catch{fail(400,'无效的 JSON')}}
function validNumber(n,min,max,label){const v=Number(n);if(!Number.isFinite(v)||v<min||v>max)fail(400,`${label}超出允许范围`);return v}

async function api(req,res,url){const method=req.method;
  if(method==='GET'&&url.pathname==='/api/health')return send(res,200,{ok:true,database:path.basename(dbPath)});
  if(method==='GET'&&url.pathname==='/api/state')return send(res,200,state());
  if(method==='POST'&&url.pathname==='/api/readings'){
    const input=await body(req);const elder=row('SELECT * FROM elders WHERE id=?',String(input.elderId||''));
    if(!elder)fail(404,'老人档案不存在');if(!elder.consent)fail(400,'未取得数据采集授权');
    const device=row('SELECT * FROM devices WHERE id=? AND elder_id=?',elder.device_id,elder.id);
    if(!device||device.status!=='在线')fail(400,'绑定设备不在线');
    const reading={heart:validNumber(input.heart,30,220,'心率'),systolic:validNumber(input.systolic,50,250,'收缩压'),diastolic:validNumber(input.diastolic,30,160,'舒张压'),oxygen:validNumber(input.oxygen,60,100,'血氧'),temp:validNumber(input.temp,34,43,'体温'),fall:input.fall===true};
    const result=assess(reading,value('rules')||seed.rules);const time=new Date().toISOString();
    inTransaction(()=>{
      db.prepare('INSERT INTO readings VALUES(?,?,?,?,?,?,?,?,?)').run(id('R'),elder.id,time,reading.heart,reading.systolic,reading.diastolic,reading.oxygen,reading.temp,reading.fall?1:0);
      if(result){const alertId=id('A');db.prepare('INSERT INTO alerts VALUES(?,?,?,?,?,?,?,?)').run(alertId,elder.id,time,result.level,result.title,result.detail,'待处理','');
        db.prepare('INSERT INTO notifications VALUES(?,?,?,?,?,?,?)').run(id('N'),alertId,elder.id,time,value('channel')||'站内信',elder.contact||'紧急联系人','模拟成功');}
    });return send(res,201,{data:state(),alert:result});
  }
  const alertMatch=url.pathname.match(/^\/api\/alerts\/([^/]+)$/);
  if(method==='PATCH'&&alertMatch){const input=await body(req);if(!['跟进中','已处理'].includes(input.status))fail(400,'无效的处置状态');
    const current=row('SELECT * FROM alerts WHERE id=?',alertMatch[1]);if(!current)fail(404,'预警不存在');
    db.prepare('UPDATE alerts SET status=?, note=? WHERE id=?').run(input.status,String(input.note??current.note).slice(0,500),current.id);return send(res,200,state());}
  if(method==='POST'&&url.pathname==='/api/elders'){const input=await body(req);const name=String(input.name||'').trim(),contact=String(input.contact||'').trim();if(!name||!contact||input.consent!==true)fail(400,'请填写姓名和联系人，并确认采集授权');
    const age=validNumber(input.age,1,120,'年龄');db.prepare('INSERT INTO elders VALUES(?,?,?,?,?,?,?,?,?,?,?,?)').run(id('E'),name.slice(0,40),age,String(input.sex||'女'),String(input.area||''),String(input.address||''),contact.slice(0,40),String(input.phone||''),String(input.history||''),'',1,String(input.relation||'亲属'));return send(res,201,state());}
  const deviceMatch=url.pathname.match(/^\/api\/devices\/([^/]+)$/);
  if(method==='PATCH'&&deviceMatch){const current=row('SELECT * FROM devices WHERE id=?',deviceMatch[1]);if(!current)fail(404,'设备不存在');db.prepare('UPDATE devices SET status=? WHERE id=?').run(current.status==='在线'?'离线':'在线',current.id);return send(res,200,state());}
  if(method==='PUT'&&url.pathname==='/api/rules'){const input=await body(req);const rules={heartLow:validNumber(input.heartLow,30,220,'心率下限'),heartHigh:validNumber(input.heartHigh,30,220,'心率上限'),systolicHigh:validNumber(input.systolicHigh,50,250,'收缩压上限'),oxygenLow:validNumber(input.oxygenLow,60,100,'血氧下限'),tempHigh:validNumber(input.tempHigh,34,43,'体温上限'),interval:validNumber(input.interval,1,30,'采集周期')};
    if(rules.heartLow>=rules.heartHigh)fail(400,'心率下限必须小于上限');store('rules',rules);return send(res,200,state());}
  if(method==='POST'&&url.pathname==='/api/reset'){inTransaction(()=>{for(const name of ['notifications','alerts','readings','devices','elders','settings'])db.exec(`DELETE FROM ${name}`)});insertSeed();return send(res,200,state());}
  fail(404,'接口不存在');
}
const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.svg':'image/svg+xml','.png':'image/png','.ico':'image/x-icon'};
const server=http.createServer(async(req,res)=>{const url=new URL(req.url,'http://localhost');try{
  if(url.pathname.startsWith('/api/'))return await api(req,res,url);
  if(req.method!=='GET'&&req.method!=='HEAD')fail(405,'不支持该请求方法');
  const dist=path.join(root,'dist');const requested=path.resolve(dist,`.${decodeURIComponent(url.pathname)}`);
  if(!requested.startsWith(dist+path.sep)&&requested!==dist)fail(403,'无效路径');
  const file=fs.existsSync(requested)&&fs.statSync(requested).isFile()?requested:path.join(dist,'index.html');
  if(!fs.existsSync(file))fail(404,'请先执行 npm run build');
  res.writeHead(200,{'Content-Type':mime[path.extname(file)]||'application/octet-stream','Cache-Control':'no-store'});fs.createReadStream(file).pipe(res);
}catch(error){send(res,error.status||500,{error:error.status?error.message:'服务器内部错误'});if(!error.status)console.error(error)}});
server.listen(port,'127.0.0.1',()=>console.log(`知颐后端: http://127.0.0.1:${port}  数据库: ${dbPath}`));
