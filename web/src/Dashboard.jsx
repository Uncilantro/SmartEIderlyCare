import React,{useState} from 'react';
import {UsersThree,UserPlus,Heartbeat,Pill,CheckCircle,ChatCircleDots,Link,IdentificationCard,BowlFood,ArrowUpRight,ChartBar} from '@phosphor-icons/react';

const day = stamp => new Date(new Date(stamp).getTime()+28800000).toISOString().slice(0,10);
const actions = [
  ['recorded','指标录入',Heartbeat],['planned','创建用药计划',Pill],
  ['taken','服药确认',CheckCircle],['chatted','小康提问',ChatCircleDots],['linked','已绑定子女',Link]
];

export default function Dashboard({accounts,usage,elders,recipes,navigate}){
  const [range,setRange]=useState(7);
  const users=accounts.filter(a=>a.role!=='admin');
  const dates=Array.from({length:range},(_,j)=>day(Date.now()-(range-1-j)*86400000));
  const trend=dates.map(d=>users.filter(a=>day(a.createdAt)===d).length);
  const peak=Math.max(...trend,1);
  const list=[
    ['移动端用户',users.length,UsersThree,'accounts'],
    ['今日新增',trend.at(-1),UserPlus,'accounts'],
    ['已授权档案',elders.filter(e=>e.consent).length,IdentificationCard,'elders'],
    ['已发布文章',recipes.filter(r=>r.published).length,BowlFood,'recipes']
  ];
  return <div className="pulse">
    <div className="tiles">{list.map(([name,value,Icon,page])=><button key={name} onClick={()=>navigate(page)}>
      <Icon size={30} weight="duotone"/><span>{name}<b>{value}</b></span><ArrowUpRight size={18}/></button>)}</div>
    <div className="insights">
      <section className="panel growth">
        <header><h3><ChartBar weight="duotone"/>新增用户</h3><div className="period">{[7,14,30].map(n=><button key={n} aria-pressed={range===n} onClick={()=>setRange(n)}>近 {n} 天</button>)}</div></header>
        <p className="muted">北京时间 · 老人与子女共新增 {trend.reduce((a,b)=>a+b,0)} 人</p>
        <div className="bars" style={{'--days':range}}>{dates.map((d,j)=><div key={d} title={d+' 新增 '+trend[j]+' 人'}>
          <div style={{height:trend[j]/peak*80+'%'}}><b>{trend[j]|| (range===7?'0':'')}</b></div>
          <small>{j%Math.ceil(range/7)===0?d.slice(5).replace('-','/'):''}</small>
        </div>)}</div>
      </section>
      <section className="panel usage">
        <header><h3><UsersThree weight="duotone"/>功能使用人数</h3></header>
        <p className="muted">按现存记录去重 · 占全部移动账号比例</p>
        {actions.map(([id,label,Icon])=><div className="feature" key={id}>
          <Icon size={21}/><span>{label}</span><strong>{usage[id]??0} 人</strong>
          <progress max={users.length||1} value={usage[id]??0}/></div>)}
      </section>
    </div>
    <section className="panel latest"><header><h3><UserPlus weight="duotone"/>近期新增用户</h3><button onClick={()=>navigate('accounts')}>全部账号 <ArrowUpRight/></button></header>
      {users.slice(0,5).map(a=><div key={a.id}><b>{a.displayName}</b><span>@{a.username}</span><span>{a.role==='elder'?'老人':'子女'}</span><time>{day(a.createdAt)}</time></div>)}
      {!users.length&&<p className="muted">暂无移动端用户</p>}
    </section>
  </div>
}
