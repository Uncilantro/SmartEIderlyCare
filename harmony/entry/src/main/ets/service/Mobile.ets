import { http } from '@kit.NetworkKit'
import { reminderAgentManager } from '@kit.BackgroundTasksKit'
import { notificationManager } from '@kit.NotificationKit'
import { common } from '@kit.AbilityKit'

export interface Person { id:string; name:string; age:number }
export interface Reading {
  id:string; time:string; heart:number|null; systolic:number|null; diastolic:number|null
  temp:number|null; oxygen:number|null; glucose:number|null
}
export interface Plan { id:string; name:string; dose:string; times:string[]; taken:string[]; active:boolean }
export class Snapshot {
  id:string=''
  day:string=''
  history:string=''
  consent:boolean=false
  list:Person[]=[]
  records:Reading[]=[]
  plans:Plan[]=[]
}
export interface Login { token:string; name:string; role:string }
export interface Invite { code:string; expiresAt:string }
export interface InviteStatus { active:boolean; expiresAt?:string }
export interface RevokeResult { revoked:boolean }
export interface Binding { ok:boolean; elderId:string }
export class RegistrationProfile {
  age:number=0
  sex:string='女'
  contact:string=''
  phone:string=''
  consent:boolean=false
}
interface Failure { error:string }
export class Payload {
  query?:string
  cursor?:string
  category?:string
  limit?:number
  role?:string
  displayName?:string
  profile?:RegistrationProfile
  code?:string
  draftId?:string
  message?:string
  elderId:string=''
  username?:string
  password?:string
  key?:string
  heart?:number
  systolic?:number
  diastolic?:number
  oxygen?:number
  temp?:number
  glucose?:number
  name?:string
  dose?:string
  times?:string
  planId?:string
  active?:boolean
  day?:string
  slot?:string
}
export const serviceOrigin:string='http://127.0.0.1:3001'
export async function post(route:string, data:Payload, token:string):Promise<string>{
  const client=http.createHttp()
  try {
    const response=await client.request(serviceOrigin+'/api/mobile/'+route,{
      method:http.RequestMethod.POST, header:{'Content-Type':'application/json','Authorization':'Bearer '+token},
      extraData:JSON.stringify(data),connectTimeout:4000,readTimeout:route==='assistant'?35000:7000
    })
    const raw=response.result as string
    if(response.responseCode===401 && route!=='login' && route!=='register') throw new Error('登录已失效，请重新登录')
    if(response.responseCode<200||response.responseCode>=300){
      let message='服务暂不可用，请稍后重试'
      try { message=(JSON.parse(raw) as Failure).error||message } catch (_) {}
      throw new Error(message)
    }
    return raw
  } finally { client.destroy() }
}
export async function reminders(context:common.UIAbilityContext,plans:Plan[],enable:boolean):Promise<void>{
  if(enable && !await notificationManager.isNotificationEnabled()){
    await notificationManager.requestEnableNotification(context)
  }
  await reminderAgentManager.cancelAllReminders()
  if(!enable)return
  let n=1
  const slots:string[]=[]
  for(const p of plans){
    if(p.active) for(const t of p.times) if(!slots.includes(t)) slots.push(t)
  }
  try{
    for(const t of slots){
      const alarm:reminderAgentManager.ReminderRequestAlarm={
        reminderType:reminderAgentManager.ReminderType.REMINDER_TYPE_ALARM,
        hour:Number(t.split(':')[0]),minute:Number(t.split(':')[1]),daysOfWeek:[1,2,3,4,5,6,7],
        title:'知颐 · 用药提醒',content:'请打开今日计划，核对本次用药记录。',notificationId:n++,
        wantAgent:{pkgName:'com.example.smartelderlycare',abilityName:'EntryAbility'}
      }
      await reminderAgentManager.publishReminder(alarm)
    }
  }catch(e){
    await reminderAgentManager.cancelAllReminders()
    throw new Error('未能开启系统提醒')
  }
}
export function measurement(r:Reading):string{
  const items:string[]=[]
  if(r.heart!=null)items.push('心率 '+r.heart+' 次/分')
  if(r.systolic!=null)items.push('血压 '+r.systolic+'/'+r.diastolic+' mmHg')
  if(r.oxygen!=null)items.push('血氧 '+r.oxygen+'%')
  if(r.temp!=null)items.push('体温 '+r.temp+' ℃')
  if(r.glucose!=null)items.push('血糖 '+r.glucose+' mmol/L')
  return items.join('   ')
}

export interface Recipe { cover?:string; category:string; article:string; source:string; updated_at:string; id:string; title:string; breakfast:string; lunch:string; dinner:string; note:string }
export interface RecipeResponse { recipes:Recipe[]; nextCursor:string }

export interface AssistantReply { answer:string; truncated:boolean; draftId?:string; draftSummary?:string }

export interface ChatMessage { id:string; role:string; content:string; created_at:string }
export interface ChatHistory { messages:ChatMessage[] }
