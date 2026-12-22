export const metrics=['heart','systolic','diastolic','oxygen','temp','glucose'];
function fail(status,message){throw Object.assign(new Error(message),{status})}
export function measurementValues(input){
 if(!input||typeof input!=='object'||Array.isArray(input))fail(400,'请提供有效指标');
 const values=metrics.map((k,i)=>{
  const v=input[k];if(v==null)return null;
  if(typeof v!=='number'||!Number.isFinite(v)||v<[30,50,30,60,34,1][i]||v>[220,250,150,100,43,40][i]||!Number.isInteger(i<4?v:v*10))fail(400,'请检查指标范围及小数位');
  return v;
 });
 const [,hi,lo]=values;
 if(values.every(v=>v===null))fail(400,'至少填写一项指标');
 if((hi!==null||lo!==null)&&(!hi||!lo||hi<=lo))fail(400,'血压需成对填写，收缩压须高于舒张压');
 return values;
}
export function describeMeasurement(input){
 const v=measurementValues(input),out=[];
 if(v[0]!=null)out.push('心率 '+v[0]+' 次/分');
 if(v[1]!=null)out.push('血压 '+v[1]+'/'+v[2]+' mmHg');
 if(v[3]!=null)out.push('血氧 '+v[3]+'%');
 if(v[4]!=null)out.push('体温 '+v[4]+' ℃');
 if(v[5]!=null)out.push('血糖 '+v[5]+' mmol/L');
 return out.join('，');
}
export function recordQuery(plan){
 const columns={all:'1=1',pressure:'systolic IS NOT NULL',heart:'heart IS NOT NULL',oxygen:'oxygen IS NOT NULL',temp:'temp IS NOT NULL',glucose:'glucose IS NOT NULL'};
 if(!Object.hasOwn(columns,plan.metric??'all'))fail(400,'不支持的指标类型');
 const dates=['from','to'].map(k=>{
  const v=plan[k]??'';if(typeof v!=='string'||v&&(!/^\d{4}-\d{2}-\d{2}$/.test(v)||Number.isNaN(Date.parse(v))||new Date(v).toISOString().slice(0,10)!==v))fail(400,'请使用有效查询日期');return v;
 });
 if(dates[0]&&dates[1]&&dates[0]>dates[1])fail(400,'开始日期不能晚于结束日期');
 const limit=plan.limit??10;if(!Number.isInteger(limit)||limit<1||limit>30)fail(400,'每次可查询1至30条');
 return {clause:columns[plan.metric??'all'],from:dates[0],to:dates[1],limit};
}
