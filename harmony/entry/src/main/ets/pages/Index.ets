import { pasteboard } from '@kit.BasicServicesKit'
import { common } from '@kit.AbilityKit'
import { spokenMetrics } from '../service/SpokenMetrics'
import { SpeechOutput } from '../service/SpeechOutput'
import { VoiceInput, VoiceEvents } from '../service/Voice'
import { serviceOrigin, Snapshot, Plan, Person, Reading, Login, Payload, post, reminders, measurement, Recipe, RecipeResponse, AssistantReply, ChatMessage, ChatHistory, RegistrationProfile, Invite, Binding, InviteStatus, RevokeResult } from '../service/Mobile'

const ink='#243b35'
const warm='#376d64'
const muted='#526d65'
const sand='#dfede5'
const paper='#eff5f2'
const red='#376d64'
const sage='#b7c6c2'
const white='#ffffff'
const fields=['心率','收缩压','舒张压','血氧','体温','血糖']
const units=['次/分','mmHg','mmHg','%','℃','mmol/L']
const ranges=['30–220','50–250','30–150','60–100','34–43','1–40']
function localTime(raw:string):string {
  const d=new Date(raw)
  return (d.getMonth()+1)+'月'+d.getDate()+'日 '+d.toTimeString().slice(0,5)
}
interface CorrectedSpeech { text:string; changed:boolean; unavailable?:boolean }
const titles=['今天','用药提醒','身体指标','食谱与科普','我的']
const mealsName=['早餐','午餐','晚餐']

@Entry
@Component
struct Index {
  @State authStep:number=0
  @State registerRole:string='elder'
  @State registerName:string=''
  @State registerAge:string=''
  @State registerSex:string='女'
  @State registerContact:string=''
  @State registerPhone:string=''
  @State registerConsent:boolean=false
  @State confirmPassword:string=''
  @State bindingCode:string=''
  @State inviteCode:string=''
  @State inviteExpiry:string=''
  @State copyStatus:string=''
  @State checkingCode:boolean=false
  private inviteCheck:number=0
  private inviteTimer:number=-1
  @State messages:ChatMessage[]=[]
  @State speechActive:boolean=false
  @State reading:boolean=false
  @State autoRead:boolean=true
  @State waveTick:number=0
  private waveTimer:number=-1
  private correctionSeq:number=0
  @State liveText:string=''
  @State recognizedText:string=''
  private chatTop:number=0
  private historySerial:number=0
  private output:SpeechOutput=new SpeechOutput()
  private chatScroll:Scroller=new Scroller()
  @State draftId:string=''
  @State draftSummary:string=''
  @State editingQuestion:boolean=false
  @State question:string=''
  @State reply:string=''
  @State assistantNote:string=''
  @State asking:boolean=false
  @State voiceStatus:string='idle'
  private voice:VoiceInput=new VoiceInput()
  private assistantEpoch:number=0
  private backgroundHandler:()=>void=()=>{this.stopVoice()}
  @State token:string=''
  @State name:string=''
  @State elder:boolean=false
  @State user:string=''
  @State pass:string=''
  @State data:Snapshot=new Snapshot()
  @State page:number=0
  @State note:string=''
  @State busy:boolean=false
  @State values:string[]=['','','','','','']
  @State med:string=''
  @State dose:string=''
  @State times:string=''
  @State adding:boolean=false
  @State historyView:boolean=false
  @State recipeList:Recipe[]=[]
  private postSeq:number=0
  @State morePosts:string=''
  @State topic:string=''
  @State postInput:string=''
  @State searchFor:string=''
  @State loadingPosts:boolean=false
  @State refreshPosts:boolean=false
  @State postError:string=''
  @State openPost:Recipe | undefined=undefined
  @State alarm:boolean=false
  @State alpha:number=1
  @State pending:string=''
  @State seen:string=''
  private submitKey:string=''
  private lastBody:string=''
  private alarmKey:string=''
  private timer:number=-1
  private scroll:Scroller=new Scroller()
  private context():common.UIAbilityContext{return this.getUIContext().getHostContext() as common.UIAbilityContext}
  private textSize():number{return this.elder||(!this.token&&this.authStep===2&&this.registerRole==='elder')?20:16}
  private person():string{
    const p=this.data.list.find((x:Person)=>x.id===this.data.id)
    return p?p.name:'未关联老人'
  }
  aboutToAppear():void{
    this.getUIContext().getFont().registerFont({familyName:'Nunito',familySrc:$rawfile('nunito.ttf')})
    this.context().eventHub.on('appBackground',this.backgroundHandler)
    this.timer=setInterval(()=>{if(this.token&&!this.busy&&this.voiceStatus==='idle'&&!this.asking)this.run('state')},60000)
  }
  aboutToDisappear():void{clearInterval(this.timer);clearTimeout(this.inviteTimer);this.stopVoice();this.context().eventHub.off('appBackground',this.backgroundHandler);this.assistantEpoch++}
  onPageHide():void{this.stopVoice()}
  onBackPress():boolean{
    if(this.openPost){this.openPost=undefined;return true}
    if(this.token||this.authStep===0)return false
    if(!this.busy){
      this.clearRegistration()
      this.authStep--
      this.note=''
      this.scroll.scrollTo({xOffset:0,yOffset:0})
    }
    return true
  }
  onPageShow():void{if(this.token&&this.voiceStatus==='idle'&&!this.asking)this.run('state')}
  private reset():void{
    this.clearAssistant()
    this.values=['','','','','','']
    this.med=''
    this.times=''
    this.dose=''
    this.recipeList=[]
    this.postSeq++
    this.morePosts=''
    this.topic=''
    this.postInput=''
    this.searchFor=''
    this.openPost=undefined
    this.postError=''
    this.refreshPosts=false
    this.loadingPosts=false
    this.adding=false
    this.historyView=false
    this.pending=''
    this.lastBody=''
    this.clearInvite()
    this.bindingCode=''
  }
  private go(n:number):void{
    if(this.busy)return
    this.stopVoice()
    this.openPost=undefined
    this.page=n
    if(n===3){this.filterPosts(this.topic)}
    if(n===4&&this.inviteCode)this.checkInvite()
    this.note=''
    this.pending=''
    this.scroll.scrollTo({xOffset:0,yOffset:0})
    this.alpha=0.6
    this.getUIContext().animateTo({duration:250,curve:Curve.EaseInOut},()=>{this.alpha=1})
  }
  private async syncAlarm(enable:boolean):Promise<void>{
    this.alarm=false
    this.alarmKey=''
    try{
      await reminders(this.context(),this.data.plans,enable)
      this.alarm=enable
      if(enable)this.alarmKey=this.schedule()
    }catch(e){this.note='系统提醒未同步，请检查通知权限并重试。'}
  }
  private schedule():string{
    return this.data.plans.filter((p:Plan)=>p.active).map((p:Plan)=>p.times.join(',')).join('|')
  }
  private async leave():Promise<void>{
    if(this.elder)await this.syncAlarm(false)
    this.token=''
    this.pass=''
    this.data=new Snapshot()
    this.elder=false
    this.authStep=0
    this.seen=''
    this.reset()
    this.page=0
    this.scroll.scrollTo({xOffset:0,yOffset:0})
  }
  private clearRegistration():void{
    this.registerName=''
    this.registerAge=''
    this.registerSex='女'
    this.registerContact=''
    this.registerPhone=''
    this.registerConsent=false
    this.confirmPassword=''
    this.bindingCode=''
    this.pass=''
  }
  private selectRole(role:string):void{
    this.clearRegistration()
    this.registerRole=role
    this.authStep=2
    this.note=''
    this.scroll.scrollTo({xOffset:0,yOffset:0})
  }
  private async register():Promise<void>{
    if(this.busy)return
    this.note=''
    if(!/^[a-zA-Z0-9_][a-zA-Z0-9_.-]{2,31}$/.test(this.user.trim())){this.note='账号须为3至32位字母、数字、下划线、点或短横线';return}
    if(!this.registerName.trim()){this.note='请填写姓名';return}
    if(this.pass.length<10||this.pass.length>128||!this.pass.trim()){this.note='密码须为10至128位';return}
    if(this.pass!==this.confirmPassword){this.note='两次输入的密码不一致';return}
    if(this.registerRole==='elder'){
      if(!/^\d{1,3}$/.test(this.registerAge)||Number(this.registerAge)<1||Number(this.registerAge)>120){this.note='请填写1至120岁的整数年龄';return}
      if(!this.registerContact.trim()){this.note='请填写紧急联系人';return}
      if(!this.registerConsent){this.note='请阅读并同意健康资料采集授权';return}
    }
    const p=new Payload()
    p.username=this.user.trim()
    p.password=this.pass
    p.displayName=this.registerName.trim()
    p.role=this.registerRole
    if(this.registerRole==='elder'){
      const profile=new RegistrationProfile()
      profile.age=Number(this.registerAge)
      profile.sex=this.registerSex
      profile.contact=this.registerContact.trim()
      profile.phone=this.registerPhone.trim()
      profile.consent=this.registerConsent
      p.profile=profile
    }else if(this.bindingCode.trim()){p.code=this.bindingCode.trim()}
    this.busy=true
    try{
      await post('register',p,'')
      this.clearRegistration()
      this.authStep=0
      this.note='注册成功，请使用刚设置的账号和密码登录。'
      this.scroll.scrollTo({xOffset:0,yOffset:0})
    }catch(e){this.note=(e as Error).message||'注册失败，请检查网络后重试'}
    finally{this.busy=false}
  }
  private clearInvite():void{
    this.inviteCheck++
    this.checkingCode=false
    clearTimeout(this.inviteTimer)
    this.inviteCode=''
    this.inviteExpiry=''
    this.copyStatus=''
  }
  private async checkInvite(action:string='check'):Promise<void>{
    const code=this.inviteCode, token=this.token, elderId=this.data.id
    if(!code||this.checkingCode||!this.elder||!this.data.consent)return
    if(Date.parse(this.inviteExpiry)<=Date.now()){
      this.clearInvite()
      this.copyStatus='绑定码已过期，请重新生成。'
      return
    }
    const serial=++this.inviteCheck
    this.checkingCode=true
    const payload=new Payload()
    payload.elderId=elderId
    payload.code=code
    try{
      if(action==='revoke'){
        const result=JSON.parse(await post('invite-revoke',payload,token)) as RevokeResult
        if(serial!==this.inviteCheck)return
        this.clearInvite()
        this.copyStatus=result.revoked?'已撤销绑定码。已绑定的子女不受影响。':'绑定码已使用或失效。'
        return
      }
      const result=JSON.parse(await post('invite-status',payload,token)) as InviteStatus
      if(serial!==this.inviteCheck)return
      if(!result.active){
        this.clearInvite()
        this.copyStatus='绑定码已使用或失效。如需邀请其他子女，请重新生成。'
        return
      }
      if(action!=='copy'||this.page!==4)return
      try{
        const data=pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,code)
        const property=data.getProperty()
        property.shareOption=pasteboard.ShareOption.LOCALDEVICE
        data.setProperty(property)
        await pasteboard.getSystemPasteboard().setData(data)
        if(serial===this.inviteCheck)this.copyStatus='已复制，可以粘贴给子女。'
      }catch(_){
        if(serial===this.inviteCheck)this.copyStatus='复制失败，请让子女手动输入上方绑定码。'
      }
    }catch(e){
      if(serial!==this.inviteCheck)return
      if((e as Error).message==='登录已失效，请重新登录'){
        await this.leave()
        this.note='登录已失效，请重新登录'
      }else{
        this.copyStatus=action==='revoke'?'未能确认是否撤销，请联网后重试。':'暂时无法核实绑定码，请联网后重试。'
      }
    }finally{if(serial===this.inviteCheck)this.checkingCode=false}
  }
  private async createInvite():Promise<void>{
    if(this.busy||this.checkingCode)return
    this.busy=true
    this.note=''
    const token=this.token,elderId=this.data.id
    try{
      const p=new Payload();p.elderId=elderId
      const result=JSON.parse(await post('invite',p,token)) as Invite
      if(token!==this.token||elderId!==this.data.id)return
      this.clearInvite()
      this.inviteCode=result.code
      this.inviteExpiry=result.expiresAt
      this.scroll.scrollTo({xOffset:0,yOffset:0,animation:{duration:210,curve:Curve.EaseOut}})
      this.inviteTimer=setTimeout(()=>{
        if(this.inviteCode===result.code){
          this.clearInvite()
          this.copyStatus='绑定码已过期，请重新生成。'
        }
      },Math.max(0,Date.parse(result.expiresAt)-Date.now()))
    }catch(e){
      const message=(e as Error).message
      if(message==='登录已失效，请重新登录')await this.leave()
      this.note=message||'未能生成绑定码，请重试'
    }finally{this.busy=false}
  }
  private async bindFamily():Promise<void>{
    if(this.busy)return
    if(!this.bindingCode.trim()){this.note='请输入老人提供的绑定码';return}
    this.busy=true
    this.note=''
    let target=''
    try{
      const p=new Payload();p.code=this.bindingCode.trim()
      const result=JSON.parse(await post('bind',p,this.token)) as Binding
      target=result.elderId
      this.bindingCode=''
    }catch(e){
      const message=(e as Error).message
      if(message==='登录已失效，请重新登录')await this.leave()
      this.note=message||'绑定失败，请检查网络后重试'
    }finally{this.busy=false}
    if(target&&this.token){
      if(target!==this.data.id&&this.data.id&&this.hasUnsavedInput()){
        await this.run('state')
        if(this.token&&this.data.list.some((p:Person)=>p.id===target)){
          this.pending=target
          this.note='绑定成功。您可以先保存当前内容，再切换老人。'
          this.scroll.scrollTo({xOffset:0,yOffset:0})
        }
        return
      }
      const query=new Payload();query.elderId=target
      await this.run('state',query)
      if(!this.token)return
      if(this.data.id===target){this.go(0);this.note='绑定成功，已同步老人资料'}
      else{this.note='绑定已保存，请刷新资料后查看'}
    }
  }
  private async run(action:string,p:Payload=new Payload()):Promise<void>{
    if(this.busy)return
    this.busy=true
    this.note=''
    let saved=false
    try{
      if(action==='alarm'){
        await this.syncAlarm(!this.alarm)
        return
      }
      if(action==='logout'){
        try{await post('logout',p,this.token)}finally{await this.leave()}
        return
      }
      if(action==='login'){
        p.username=this.user.trim()
        p.password=this.pass
        const login=JSON.parse(await post('login',p,'')) as Login
        this.elder=login.role==='elder'
        this.name=login.name
        this.token=login.token
        this.pass=''
      }else if(action!=='state'){
        p.elderId=this.data.id
        const body=JSON.stringify(p)
        if(this.lastBody!==body){
          this.lastBody=body
          this.submitKey=Date.now().toString()+'-'+Math.random().toString()
        }
        p.key=this.submitKey
        await post(action,p,this.token)
        saved=true
        if(action==='record')this.values=['','','','','','']
        if(action==='plan'){
          this.med=''
          this.dose=''
          this.times=''
          this.adding=false
        }
        this.lastBody=''
      }
      const query=new Payload()
      query.elderId=action==='state'&&p.elderId?p.elderId:this.data.id
      const next=JSON.parse(await post('state',query,this.token)) as Snapshot
      if(next.id!==this.data.id){
        this.reset()
        this.page=0
        this.scroll.scrollTo({xOffset:0,yOffset:0})
      }else if(this.data.consent&&!next.consent){
        this.reset()
      }
      this.data=next
      if(this.page===4&&this.inviteCode)this.checkInvite()
      if(!this.asking)await this.loadConversation()
      this.seen=new Date().toTimeString().slice(0,5)
      if(saved)this.note=action==='record'?'身体指标已保存':'用药记录已更新'
      if(this.elder && (action==='login'||action==='plan'||action==='toggle'||this.alarm&&this.schedule()!==this.alarmKey)){
        await this.syncAlarm(next.id.length>0&&next.consent&&this.schedule().length>0)
      }
      if(this.alarm&&!this.data.consent)await this.syncAlarm(false)
      if(saved)this.scroll.scrollTo({xOffset:0,yOffset:0})
    }catch(e){
      const message=(e as Error).message
      if(message==='登录已失效，请重新登录')await this.leave()
      if(action==='state'&&p.elderId)this.pending=''
      this.note=saved?'已保存，请刷新查看。':(message&&/[\u4e00-\u9fff]/.test(message)?message:'连接失败，请检查网络后重试。')
      this.scroll.scrollTo({xOffset:0,yOffset:0})
    }finally{this.busy=false}
  }
  private hasUnsavedInput():boolean{
    return !!(this.med||this.dose||this.times||this.values.join('')||this.question.trim()||this.draftId||this.voiceStatus!=='idle')
  }
  private choose(id:string):void{
    if(id===this.data.id||this.busy)return
    if(this.hasUnsavedInput()){
      this.pending=id
      return
    }
    this.switchTo(id)
  }
  private switchTo(id:string):void{
    this.stopVoice()
    const p=new Payload()
    p.elderId=id
    this.run('state',p)
  }
  private record():void{
    const p=new Payload()
    for(let i=0;i<6;i++){
      const v=this.values[i].trim()
      if(v&&!(i<4?/^\d+$/:/^\d+(\.\d)?$/).test(v)){
        this.note='请检查'+fields[i]+'的数值格式'
        this.scroll.scrollTo({xOffset:0,yOffset:0})
        return
      }
      if(!v)continue
      if(i===0)p.heart=Number(v)
      if(i===1)p.systolic=Number(v)
      if(i===2)p.diastolic=Number(v)
      if(i===3)p.oxygen=Number(v)
      if(i===4)p.temp=Number(v)
      if(i===5)p.glucose=Number(v)
    }
    if(!this.values.some((v:string)=>v.trim().length>0)){
      this.note='请先填写一项测量值'
      return
    }
    this.run('record',p)
  }
  private plan():void{
    if(!this.med.trim()||!this.dose.trim()||!this.times.trim()){
      this.note='请填写药品、用法和提醒时间'
      this.scroll.scrollTo({xOffset:0,yOffset:0})
      return
    }
    const p=new Payload()
    p.name=this.med
    p.dose=this.dose
    p.times=this.times
    this.run('plan',p)
  }
  private act(plan:Plan,slot:string):void{
    const p=new Payload()
    p.planId=plan.id
    p.slot=slot
    p.active=!plan.active
    p.day=this.data.day
    this.run(slot?'take':'toggle',p)
  }
  private counts(done:boolean):number{
    let n=0
    for(const p of this.data.plans)if(p.active)n+=done?p.taken.length:p.times.length
    return n
  }
  private latest(i:number):string{
    for(const r of this.data.records){
      if(i===0&&r.heart!=null)return r.heart+' 次/分'
      if(i===1&&r.systolic!=null)return r.systolic+'/'+r.diastolic
      if(i===2&&r.oxygen!=null)return r.oxygen+'%'
      if(i===3&&r.temp!=null)return r.temp+' ℃'
      if(i===4&&r.glucose!=null)return r.glucose+' mmol/L'
    }
    return '未测'
  }
  @Styles card(){
    .width('100%').padding(22).backgroundBlurStyle(BlurStyle.Thin).linearGradient({angle:145,colors:[['#faffffff',0],['#afffffff',0.42],['#c5e8f6f1',0.83],['#f4ffffff',1]]}).borderRadius(40)
    .border({width:1.4,color:'#f5ffffff'}).shadow({radius:26,color:'#192e5148',offsetY:10})
  }
  @Builder
  label(s:string){
    Text(s).fontSize(this.textSize()).fontColor(muted).width('100%').lineHeight(this.textSize()+10)
  }
  @Builder
  heading(s:string){
    Text(s).fontSize(this.textSize()+5).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
  }
  @Builder
  action(s:string,primary:boolean,fn:()=>void){
    Button(s).width('100%').constraintSize({minHeight:52}).fontSize(this.textSize()).fontWeight(FontWeight.Bold)
      .backgroundColor(primary?red:white).fontColor(primary?white:ink).border({width:1,color:'#4db7c6c2'})
      .enabled(!this.busy).onClick(fn)
  }
  @Builder
  icon(src:Resource){
    Image(src).width(56).height(56).padding(14).backgroundColor(sand).borderRadius(18)
  }
  @Builder
  login(){
    Column({space:18}){
      Image($r('app.media.ic_heartbeat_light')).width(72).height(72).padding(16).backgroundColor(warm).borderRadius(24)
      Text('知颐').fontSize(36).fontWeight(FontWeight.Bold).fontColor(ink)
      Text('陪你照顾好每一天').fontSize(20).fontColor(warm)
      Column({space:16}){
        this.heading('登录账号')
        TextInput({text:this.user,placeholder:'老人或子女账号'}).fontSize(19).height(56).backgroundColor(paper).onChange((v:string)=>this.user=v)
        TextInput({text:this.pass,placeholder:'密码'}).fontSize(19).height(56).type(InputType.Password).backgroundColor(paper).onChange((v:string)=>this.pass=v)
        if(this.note){Text(this.note).fontColor(muted).fontSize(this.textSize()).width('100%')}
        this.action('登录',true,()=>{this.run('login')})
        this.action('注册账号',false,()=>{this.clearRegistration();this.authStep=1;this.note='';this.scroll.scrollTo({xOffset:0,yOffset:0})})
        this.label('老人登录后自动使用大字模式。新用户可以注册账号。')
      }.card()
    }.width('100%').padding({top:40})
  }
  @Builder
  roleChoice(role:string,title:string,detail:string,icon:Resource){
    Row({space:18}){
        Image(icon).width(88).height(88)
        Column({space:8}){
          Text(title).fontSize(27).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
          Text(detail).fontSize(18).lineHeight(27).fontColor(muted).width('100%')
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
    }.padding(22).width('100%').backgroundBlurStyle(BlurStyle.Thin).backgroundColor('#ccffffff').border({width:1,color:white}).borderRadius(32).accessibilityGroup(true)
      .border({width:1,color:'#4db7c6c2'}).accessibilityText(title+'，'+detail).onClick(()=>this.selectRole(role))
  }
  @Builder
  roleGuide(){
    Column({space:22}){
      Text('欢迎来到知颐').fontSize(32).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
      this.label('请选择您的身份，让照护从这里开始。')
      this.roleChoice('elder','我是老人','记录身体指标，安心照顾自己。',$r('app.media.role_elder'))
      this.roleChoice('family','我是子女','通过老人提供的绑定码，一起照顾家人。',$r('app.media.role_family'))
      this.label('老人注册后自动使用大字模式；子女可以照护多位已授权的老人。')
      this.action('返回登录',false,()=>{this.authStep=0;this.note=''})
    }.width('100%').padding({top:36,bottom:16})
  }
  @Builder
  registration(){
    Column({space:18}){
      Image(this.registerRole==='elder'?$r('app.media.role_elder'):$r('app.media.role_family')).width(88).height(88)
      Text(this.registerRole==='elder'?'建立我的健康档案':'开启家人照护').fontSize(30).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
      this.label(this.registerRole==='elder'?'填写本人资料，注册后即可记录健康。':'填写您的资料，使用老人分享的绑定码建立联系。')
      Column({space:14}){
        this.label('登录账号')
        TextInput({text:this.user,placeholder:'3至32位字母、数字等'}).maxLength(32).height(56).fontSize(this.textSize()).backgroundColor(paper).onChange((v:string)=>this.user=v)
        this.label('姓名')
        TextInput({text:this.registerName,placeholder:'请填写您的姓名'}).maxLength(40).height(56).fontSize(this.textSize()).backgroundColor(paper).onChange((v:string)=>this.registerName=v)
        if(this.registerRole==='elder'){
          this.label('年龄')
          TextInput({text:this.registerAge,placeholder:'请填写实际年龄'}).type(InputType.Number).maxLength(3).height(56).fontSize(20).backgroundColor(paper).onChange((v:string)=>this.registerAge=v)
          this.label('性别')
          Row({space:10}){
            ForEach(['女','男','其他'],(sex:string)=>{
              Button(sex).layoutWeight(1).height(52).fontSize(20).fontColor(this.registerSex===sex?white:ink)
                .backgroundColor(this.registerSex===sex?warm:paper).onClick(()=>{this.registerSex=sex})
            })
          }.width('100%')
          this.label('紧急联系人')
          TextInput({text:this.registerContact,placeholder:'联系人姓名'}).maxLength(40).height(56).fontSize(20).backgroundColor(paper).onChange((v:string)=>this.registerContact=v)
          this.label('联系人电话（选填）')
          TextInput({text:this.registerPhone,placeholder:'用于档案中的紧急联系'}).maxLength(30).type(InputType.PhoneNumber).height(56).fontSize(20).backgroundColor(paper).onChange((v:string)=>this.registerPhone=v)
        }else{
          this.label('老人绑定码（选填）')
          TextInput({text:this.bindingCode,placeholder:'请输入老人提供的12位绑定码'}).maxLength(32).height(56).fontSize(18).backgroundColor(paper).onChange((v:string)=>this.bindingCode=v)
          this.label('暂时没有绑定码也可注册，登录后再绑定。')
        }
        this.label('设置密码')
        TextInput({text:this.pass,placeholder:'至少10位，最多128位'}).maxLength(128).type(InputType.Password).height(56).fontSize(this.textSize()).backgroundColor(paper).onChange((v:string)=>this.pass=v)
        this.label('再次输入密码')
        TextInput({text:this.confirmPassword,placeholder:'请再次输入相同密码'}).maxLength(128).type(InputType.Password).height(56).fontSize(this.textSize()).backgroundColor(paper).onChange((v:string)=>this.confirmPassword=v)
        if(this.registerRole==='elder'){
          this.label('本人资料和健康记录将保存到系统数据库。分享绑定码表示授权该子女查看资料、代录指标及维护用药计划。')
          Row({space:10}){
            Checkbox({name:'healthConsent'}).select(this.registerConsent).selectedColor(warm).width(28).height(28).onChange((checked:boolean)=>{this.registerConsent=checked})
            Text('我已阅读并同意上述健康资料采集与授权说明').fontSize(20).fontColor(ink).layoutWeight(1)
          }.width('100%').padding({top:8,bottom:8})
        }
        if(this.note){Text(this.note).fontSize(this.textSize()).fontColor(ink).width('100%')}
        this.action('完成注册',true,()=>{this.register()})
        this.action('重新选择身份',false,()=>{this.clearRegistration();this.authStep=1;this.note='';this.scroll.scrollTo({xOffset:0,yOffset:0})})
        this.action('已有账号，返回登录',false,()=>{this.clearRegistration();this.authStep=0;this.note='';this.scroll.scrollTo({xOffset:0,yOffset:0})})
      }.card()
    }.width('100%').padding({top:12})
  }
  @Builder
  familyBinding(){
    Column({space:14}){
      this.heading('绑定老人')
      this.label('请向老人获取绑定码。老人可在“我的”中生成，绑定后即可查看和照护。')
      TextInput({text:this.bindingCode,placeholder:'12位绑定码，可包含分隔短横线'}).maxLength(32).height(56).fontSize(18).backgroundColor(paper).onChange((v:string)=>this.bindingCode=v)
      this.action('确认绑定',true,()=>{this.bindFamily()})
    }.card()
  }
  @Builder
  elderInvite(){
    Column({space:14}){
      this.heading('邀请子女照护')
      this.label('把绑定码交给您信任的子女，对方输入后即可查看资料、代录指标并维护用药计划。')
      if(this.inviteCode){
        Column({space:12}){
          Text(this.inviteCode).fontFamily('Nunito').fontSize(30).minFontSize(19).maxFontSize(30).maxLines(1)
            .fontWeight(FontWeight.Bold).fontColor(ink).width('100%').textAlign(TextAlign.Center)
          Button(this.checkingCode?'正在核对…':'复制绑定码').height(54).width('100%').fontSize(this.textSize()).fontWeight(FontWeight.Bold)
            .backgroundColor(warm).fontColor(white).enabled(!this.checkingCode).onClick(()=>{this.checkInvite('copy')})
          Text('有效至 '+localTime(this.inviteExpiry)+' · 仅可使用一次').fontSize(this.textSize()-2).fontColor(muted)
        }.padding(16).width('100%').backgroundColor(paper).borderRadius(24)
      }
      if(this.copyStatus){Text(this.copyStatus).fontSize(this.textSize()).fontColor(warm).width('100%')}
      if(this.inviteCode){
        Column({space:8}){
          this.action('重新生成',false,()=>{this.createInvite()})
          Button('撤销绑定码').width('100%').height(48).fontSize(this.textSize()).backgroundColor(white)
            .fontColor(warm).onClick(()=>{this.checkInvite('revoke')})
        }.enabled(!this.checkingCode).width('100%')
      }else{
        this.action('生成绑定码',true,()=>{this.createInvite()})
      }
      this.label('绑定码15分钟有效。生成新码后，之前未使用的码立即失效。')
    }.card()
  }
  private nextDose():string{
    const list:string[]=[]
    for(const p of this.data.plans)if(p.active)for(const t of p.times)if(!p.taken.includes(t))list.push(t+'  '+p.name)
    list.sort()
    const current=new Date().toTimeString().slice(0,5)
    return list.find((x:string)=>x.slice(0,5)>=current)||list[0]||'今日暂无待确认用药'
  }
  private stamp(i:number):string{
    for(const r of this.data.records){
      if(i===0&&r.heart!=null||i===1&&r.systolic!=null||i===2&&r.oxygen!=null||i===3&&r.temp!=null||i===4&&r.glucose!=null)return localTime(r.time)
    }
    return '等待记录'
  }
  @Builder
  metric(title:string,i:number){
    Column({space:8}){
      Row(){
        Text(title).fontSize(this.textSize()-1).fontColor(muted)
        Blank()
        Image(i===0?$r('app.media.kit_heart'):i===1?$r('app.media.kit_pressure'):i===2?$r('app.media.kit_oxygen'):$r('app.media.kit_temp')).width(18).height(18).opacity(0.6)
      }.width('100%')
      Text(this.latest(i)).fontFamily('Nunito').fontSize(this.elder?25:23).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
      Text(this.stamp(i)).fontSize(this.elder?14:12).fontColor(muted).width('100%')
    }.layoutWeight(1).padding(16).backgroundColor('#d9ffffff').backgroundBlurStyle(BlurStyle.Thin).borderRadius(24).border({width:1,color:'#deffffff'})
  }
  private stopVoice():void{
    this.correctionSeq++
    this.output.stop()
    this.reading=false
    clearInterval(this.waveTimer)
    this.liveText=''
    this.speechActive=false
    this.voice.cancel()
    this.voiceStatus='idle'
  }
  private clearDraft():void{this.draftId='';this.draftSummary=''}
  private clearAssistant():void{
    this.messages=[]
    this.historySerial++
    this.clearDraft()
    this.assistantEpoch++
    this.stopVoice()
    this.editingQuestion=false
    this.question=''
    this.recognizedText=''
    this.reply=''
    this.assistantNote=''
    this.asking=false
  }
  private async speak():Promise<void>{
    if(this.voiceStatus==='listening'){this.voice.finish();return}
    if(this.voiceStatus==='starting'){this.voice.cancel();return}
    if(this.asking||this.busy)return
    if(this.voiceStatus!=='idle')return
    this.output.stop();this.reading=false
    // Keep the editor and any unconfirmed draft intact until recognition succeeds.
    this.liveText=''
    this.assistantNote=''
    const events:VoiceEvents={
      onStatus:(status:string)=>{
        this.voiceStatus=status
        clearInterval(this.waveTimer)
        if(status==='listening')this.waveTimer=setInterval(()=>{this.waveTick=(this.waveTick+1)%8},180)
        if(status==='idle'){this.speechActive=false}
      },
      onActivity:(active:boolean)=>{this.speechActive=active},
      onText:(value:string)=>{this.liveText=value},
      onError:(message:string)=>{this.liveText='';this.assistantNote=message},
      onDone:()=>{this.acceptTranscript()}
    }
    await this.voice.start(this.context(),events)
  }
  private async acceptTranscript():Promise<void>{
    const raw=this.liveText.trim()
    this.liveText=''
    if(!raw){
      this.assistantNote='没有听清，请重试或打字输入。'
      return
    }
    const seq=++this.correctionSeq
    const token=this.token
    const p=new Payload()
    p.elderId=this.data.id
    p.message=raw
    this.voiceStatus='correcting'
    this.liveText=raw
    let result:CorrectedSpeech={text:raw,changed:false,unavailable:true}
    try{
      result=JSON.parse(await post('voice-correct',p,token)) as CorrectedSpeech
    }catch(_){}
    if(seq!==this.correctionSeq||token!==this.token||p.elderId!==this.data.id||this.page!==0)return
    this.finishCorrection(raw,result)
  }
  private finishCorrection(raw:string,result:CorrectedSpeech):void{
    this.correctionSeq++
    this.voiceStatus='idle'
    this.liveText=''
    this.clearDraft()
    this.reply=''
    const preview=spokenMetrics(result.text||raw)
    this.recognizedText=preview===raw?'':raw
    this.question=preview
    this.editingQuestion=true
    this.assistantNote=raw.length>=800?'已达到 800 字上限，请核对后分段发送。':result.unavailable?'自动纠错暂不可用，已保留听写结果。':result.changed?'已自动纠正听写用词，可还原原文。':this.recognizedText?'已整理口述数字。':'听写完成。'
  }
  private async askAssistant():Promise<void>{
    if(this.asking||this.voiceStatus!=='idle'||this.busy)return
    const question=this.question.trim()
    if(!question){this.assistantNote='请先说话或输入一个问题。';return}
    this.clearDraft()
    this.reply=''
    this.assistantNote=''
    this.output.stop();this.reading=false
    this.asking=true
    const ticket=++this.assistantEpoch
    const token=this.token
    const elderId=this.data.id
    const p=new Payload()
    p.elderId=elderId
    p.message=question
    try{
      const answer=JSON.parse(await post('assistant',p,token)) as AssistantReply
      if(ticket!==this.assistantEpoch||token!==this.token||elderId!==this.data.id)return
      this.draftId=answer.draftId||''
      this.draftSummary=answer.draftSummary||''
      this.reply=answer.answer
      const synced=await this.loadConversation()
      if(ticket!==this.assistantEpoch||token!==this.token||elderId!==this.data.id)return
      if(!synced){
        const stamp=new Date().toISOString()
        const userMessage:ChatMessage={id:'local_user_'+ticket,role:'user',content:question,created_at:stamp}
        const botMessage:ChatMessage={id:'local_bot_'+ticket,role:'assistant',content:answer.answer,created_at:stamp}
        this.messages=this.messages.concat([userMessage,botMessage])
      }
      this.editingQuestion=false
      this.question=''
      this.recognizedText=''
      if(!this.draftId){
        setTimeout(()=>{
          if(ticket!==this.assistantEpoch||this.page!==0||this.voiceStatus!=='idle')return
          this.scroll.scrollTo({xOffset:0,yOffset:Math.max(0,this.chatTop-16),animation:{duration:240,curve:Curve.EaseOut}})
        },100)
        if(this.autoRead&&this.page===0)this.readAnswer(answer.answer)
      }
      this.assistantNote=answer.truncated?'回答较长，未完整显示，可缩小问题范围后再次提问。':''
    }catch(e){
      if(ticket!==this.assistantEpoch)return
      const message=(e as Error).message
      if(message==='登录已失效，请重新登录'){await this.leave();return}
      this.assistantNote=message&&/[\u4e00-\u9fff]/.test(message)?message:'小康暂时无法回答，请检查网络后重试。'
    }finally{if(ticket===this.assistantEpoch)this.asking=false}
  }
  private async confirmDraft():Promise<void>{
    if(!this.draftId||this.asking||this.busy)return
    this.output.stop();this.reading=false
    this.asking=true
    this.assistantNote=''
    const ticket=++this.assistantEpoch
    const token=this.token
    const id=this.data.id
    const p=new Payload()
    p.elderId=id
    p.draftId=this.draftId
    try{
      await post('assistant-confirm',p,token)
      if(ticket!==this.assistantEpoch||token!==this.token||id!==this.data.id)return
      this.clearDraft()
      this.reply='指标已保存，可在身体指标和历史记录中查看。'
      await this.run('state')
      await this.loadConversation()
    }catch(e){
      if(ticket!==this.assistantEpoch)return
      const message=(e as Error).message
      if(message==='登录已失效，请重新登录'){await this.leave();return}
      this.assistantNote=message&&/[\u4e00-\u9fff]/.test(message)?message:'保存结果暂未确认，可重试确认，不会重复保存。'
    }finally{if(ticket===this.assistantEpoch)this.asking=false}
  }

  private async loadConversation():Promise<boolean>{
    if(!this.token||!this.data.id||!this.data.consent){this.messages=[];return false}
    const ticket=++this.historySerial,epoch=this.assistantEpoch,token=this.token,id=this.data.id
    const p=new Payload();p.elderId=id
    try{
      const history=JSON.parse(await post('assistant-history',p,token)) as ChatHistory
      if(ticket!==this.historySerial||epoch!==this.assistantEpoch||token!==this.token||id!==this.data.id)return false
      this.messages=history.messages
      setTimeout(()=>{if(ticket===this.historySerial)this.chatScroll.scrollEdge(Edge.Bottom)},80)
      return true
    }catch(_){
      if(ticket===this.historySerial&&epoch===this.assistantEpoch)this.assistantNote='聊天记录同步失败，请刷新重试。'
      return false
    }
  }
  private async clearConversation():Promise<void>{
    if(this.asking||this.busy)return
    this.stopVoice()
    this.asking=true
    const ticket=++this.assistantEpoch
    const p=new Payload();p.elderId=this.data.id
    try{
      await post('assistant-clear',p,this.token)
      if(ticket!==this.assistantEpoch)return
      this.messages=[];this.clearDraft();this.reply='';this.question='';this.recognizedText='';this.editingQuestion=false;this.assistantNote='已清空当前照护对象的对话。'
    }catch(_){if(ticket===this.assistantEpoch)this.assistantNote='清空失败，请重试。'}
    finally{if(ticket===this.assistantEpoch)this.asking=false}
  }
  private readAnswer(text:string):void{
    this.stopVoice()
    this.output.speak(text,(active:boolean)=>{this.reading=active},()=>{this.assistantNote='当前设备暂时无法朗读，请查看文字。'})
  }
  @Builder
  conversation(){
    Column({space:10}){
      Row(){
        Text('和小康聊聊').fontSize(this.textSize()+2).fontWeight(FontWeight.Bold).fontColor(ink)
        Blank()
        Button('清空').height(44).fontSize(this.textSize()-2).backgroundColor(white).fontColor(warm).enabled(!this.asking&&this.voiceStatus==='idle').onClick(()=>{this.clearConversation()})
      }.width('100%')
      if(this.messages.length||this.asking){
      Scroll(this.chatScroll){
        Column({space:12}){
          ForEach(this.messages,(item:ChatMessage)=>{
            Column({space:6}){
              Text(item.role==='user'?'我':'小康').fontSize(this.textSize()-2).fontWeight(FontWeight.Bold).fontColor(warm).width('100%')
              Text(item.content).fontSize(this.textSize()).lineHeight(this.textSize()+9).fontColor(ink).width('100%')
              if(item.role==='assistant'){
                Button('朗读这条').height(44).fontSize(this.textSize()-2).backgroundColor(white).fontColor(warm).enabled(this.voiceStatus==='idle'&&!this.asking).onClick(()=>this.readAnswer(item.content))
              }
            }.width('94%').padding(14).backgroundColor(item.role==='user'?sand:white).borderRadius(20).alignSelf(item.role==='user'?ItemAlign.End:ItemAlign.Start)
          },(item:ChatMessage)=>item.id)
          if(this.asking){Text('小康正在处理，请稍等…').fontSize(this.textSize()).fontColor(warm).width('100%')}
        }.width('100%').padding(6)
      }.height(this.messages.length?290:60).width('100%').scrollBar(BarState.Auto)
      }else{this.label('发送问题后，可以在这里查看对话。')}
      if(this.reading){this.action('停止朗读',true,()=>{this.output.stop();this.reading=false})}
      Row(){
        Text('回答自动朗读').fontSize(this.textSize()-2).fontColor(muted)
        Blank()
        Toggle({type:ToggleType.Switch,isOn:this.autoRead}).selectedColor(warm).onChange((value:boolean)=>{this.autoRead=value;if(!value){this.output.stop();this.reading=false}}).accessibilityText('回答自动朗读')
      }.width('100%')

    }.card().onAreaChange((_old:Area,current:Area)=>{this.chatTop=Number(current.position.y)||0})
  }

  @Builder
  assistant(){
    Column({space:18}){
      Row({space:12}){
        Image($r('app.media.kit_mic')).width(52).height(52).padding(13).backgroundColor(sand).borderRadius(20)
        Column({space:4}){
          Text('小康').fontSize(this.textSize()+8).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
          Text('智能健康小助手').fontSize(this.textSize()).fontColor(warm).width('100%')
        }.layoutWeight(1)
      }.width('100%')
      Column({space:10}){
        Stack(){
          Circle().width(this.elder?178:162).height(this.elder?178:162).fill('#48376d64')
            .scale({x:this.speechActive?1.04:0.94,y:this.speechActive?1.04:0.94})
            .opacity(this.speechActive?0.82:0.35).animation({duration:220,curve:Curve.EaseInOut})
          Button({type:ButtonType.Circle}){
          Column({space:10}){
            Image($r('app.media.ic_mic_light')).width(this.elder?48:42).height(this.elder?48:42)
            Text(this.voiceStatus==='correcting'?'正在纠错':this.voiceStatus==='starting'?'正在准备':this.voiceStatus==='listening'?'点击结束':this.voiceStatus==='finishing'?'正在识别':'点击说话')
              .fontSize(this.textSize()+2).fontWeight(FontWeight.Bold).fontColor(white).textAlign(TextAlign.Center)
          }.width('100%').justifyContent(FlexAlign.Center)
        }.width(this.elder?160:144).height(this.elder?160:144).backgroundColor(warm)
          .scale({x:this.voiceStatus==='listening'?1.04:1,y:this.voiceStatus==='listening'?1.04:1}).animation({duration:140,curve:Curve.EaseOut})
          .border({width:5,color:'#dcece2'}).shadow({radius:18,color:'#24376d64',offsetY:6})
          .accessibilityText(this.voiceStatus==='starting'?'取消准备':this.voiceStatus==='listening'?'结束录音并识别语音':'开始语音输入')
          .enabled(!this.asking&&this.voiceStatus!=='finishing'&&this.voiceStatus!=='correcting')
          .onClick(()=>{this.speak()})
        }.width('100%').height(this.elder?188:172)
        Text(this.voiceStatus==='correcting'?'小康正在自动纠正听写用词…':this.voiceStatus==='listening'?'正在听，说完再点一下':this.voiceStatus==='starting'?'请等到显示“正在听”再说话':this.voiceStatus==='finishing'?'正在整理最后一句…':'点一下说话，再点一下结束')
          .fontSize(this.textSize()).lineHeight(this.textSize()+8).fontColor(warm).textAlign(TextAlign.Center).width('100%')
        if(this.voiceStatus==='listening'){
          Row({space:6}){
            ForEach([0,1,2,3,4,5,6],(i:number)=>{
              Rect().width(7).height(this.speechActive?12+((i+this.waveTick)%4)*7:10+(i%2)*5).fill(warm).radius(4).animation({duration:160,curve:Curve.EaseInOut})
            })
          }.height(44).width('100%').justifyContent(FlexAlign.Center).accessibilityText(this.speechActive?'检测到人声':'等待您说话')
        }
      }.width('100%').padding({top:6,bottom:6})
      if(this.voiceStatus!=='idle'){
        if(this.liveText){
          Text(this.liveText).fontSize(this.textSize()+1).lineHeight(this.textSize()+10)
            .fontColor(ink).width('100%').padding(16).backgroundColor(paper).borderRadius(20)
        }
        if(this.voiceStatus==='correcting'){
          Button('直接使用原文').width('100%').height(48).fontSize(this.textSize()).fontColor(ink).backgroundColor(sand)
            .onClick(()=>{this.finishCorrection(this.liveText,{text:this.liveText,changed:false})})
        }else{
        Button('取消录音').width('100%').height(48).fontSize(this.textSize()).fontColor(ink).backgroundColor(sand).onClick(()=>{this.stopVoice();this.assistantNote='已取消本次录音。'})
        }
      }
      if(this.assistantNote){Text(this.assistantNote).fontSize(this.textSize()).fontColor(warm).width('100%')}
      if(this.voiceStatus==='idle'&&this.editingQuestion){
      TextArea({text:this.question,placeholder:'也可以打字，例如：如何养成按时服药的习惯？'}).height(this.elder?112:96).maxLength(800).fontSize(this.textSize()).backgroundColor('#99eff5f2')
        .enabled(!this.asking&&this.voiceStatus==='idle').onChange((value:string)=>{this.clearDraft();this.question=value;this.recognizedText='';this.reply='';this.assistantNote=''})
        if(this.recognizedText){
          Button('还原语音原文').width('100%').height(48).backgroundColor(paper).fontSize(this.textSize()).fontColor(warm)
            .onClick(()=>{this.question=this.recognizedText;this.recognizedText='';this.assistantNote='已还原原文，请核对后再发送。'})
        }
      }else if(this.voiceStatus==='idle'){
        Button(this.question?'继续编辑文字':'也可以打字提问').height(48).width('100%').fontSize(this.textSize()).fontColor(warm).backgroundColor(sand).onClick(()=>{this.editingQuestion=true})
      }
      if(!this.asking&&this.voiceStatus==='idle'&&!this.editingQuestion&&!this.question&&!this.draftId){
        Row({space:8}){
          ForEach(['查血压','查食谱','记血压'],(label:string,i:number)=>{
            Button(label).layoutWeight(1).height(48).fontSize(this.textSize()-2).padding({left:6,right:6}).backgroundColor(sand).fontColor(ink).onClick(()=>{
              this.clearDraft()
              this.editingQuestion=true
              this.question=i===0?'查询最近10次血压':i===1?'查询我的食谱':'请帮我记录血压，高压、低压分别是：'
              this.reply='';this.assistantNote=''
            })
          })
        }.width('100%')
      }
      if(this.editingQuestion&&this.voiceStatus==='idle'){
      Button(this.asking?'小康正在思考…':'发送给小康').width('100%').height(52).fontSize(this.textSize()).fontColor(white).backgroundColor(ink)
        .enabled(!this.asking&&this.voiceStatus==='idle'&&this.question.trim().length>0).onClick(()=>{this.askAssistant()})
      }
      if(this.editingQuestion&&this.voiceStatus==='idle'&&!this.asking){
        Button('收起输入框').backgroundColor(white).fontColor(warm).fontSize(this.textSize()-1).width('100%').height(48)
          .onClick(()=>{this.editingQuestion=false;this.assistantNote=''})
      }
      if(this.draftId&&this.voiceStatus==='idle'){
        Column({space:12}){
          Text('待保存 · '+this.person()).fontSize(this.textSize()+2).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
          Text(this.draftSummary).fontSize(this.textSize()+2).fontColor(ink).width('100%')
          Text('确认前请核对数字。保存时间为当前时间，10分钟内有效。').fontSize(this.textSize()).fontColor(muted).width('100%')
          Button(this.asking?'正在保存…':'确认保存指标').height(56).width('100%').fontSize(this.textSize()+1).backgroundColor(warm).fontColor(white).enabled(!this.asking&&this.voiceStatus==='idle').onClick(()=>{this.confirmDraft()})
          Button('取消，不保存').height(48).width('100%').fontSize(this.textSize()).backgroundColor(sand).fontColor(ink).enabled(!this.asking).onClick(()=>{this.clearDraft();this.reply='';this.assistantNote='已取消，没有保存数据。'})
        }.width('100%').padding(16).backgroundColor(sand).borderRadius(24)
      }
      Text('AI 回答仅供参考，保存指标前请核对数值。').fontSize(this.textSize()-2).fontColor(muted).lineHeight(this.textSize()+7).width('100%')
    }.card().alignItems(HorizontalAlign.Start)
  }

  @Builder
  home(){
    this.assistant()
    this.conversation()
    Row({space:14}){
      Image($r('app.media.kit_family')).width(76).height(76).objectFit(ImageFit.Contain).blendMode(BlendMode.MULTIPLY)
      Column({space:6}){
        Text('今日用药').fontSize(this.textSize()+2).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
        Text(this.counts(true)+' / '+this.counts(false)+' 已确认').fontSize(this.textSize()-1).fontColor(warm).width('100%')
        Text(this.nextDose()).fontSize(this.textSize()-1).fontColor(muted).width('100%')
      }.layoutWeight(1)
    }.card().onClick(()=>this.go(1)).accessibilityText('查看今日用药计划')
    this.action(this.counts(false)?'查看今日用药':'添加用药计划',false,()=>this.go(1))
    Row(){
      Text('最近身体指标').fontSize(this.textSize()+3).fontWeight(FontWeight.Bold).fontColor(ink)
      Blank()
      Button('查看记录').fontSize(this.textSize()-2).fontColor(warm).backgroundColor(white).height(44).padding({left:14,right:14}).onClick(()=>{this.historyView=true;this.go(2)})
    }.width('100%').margin({top:8})
    Row({space:12}){this.metric('心率',0);this.metric('血压 mmHg',1)}.width('100%')
    Row({space:12}){this.metric('血氧',2);this.metric('体温',3)}.width('100%')
    Row({space:12}){
      Column({space:6}){
        Text('血糖').fontSize(this.textSize()-1).fontColor(muted).width('100%')
        Text(this.stamp(4)).fontSize(this.elder?15:13).fontColor(muted).width('100%')
      }.layoutWeight(1)
      Text(this.latest(4)).fontFamily('Nunito').fontWeight(FontWeight.Bold).fontSize(this.elder?24:22).fontColor(ink)
    }.width('100%').padding(18).backgroundBlurStyle(BlurStyle.Thin).linearGradient({angle:130,colors:[['#efffffff',0],['#bfffffff',1]]}).borderRadius(24).border({width:1,color:'#deffffff'})
    Row({space:14}){
      this.icon($r('app.media.ic_bowlfood_dark'))
      Column({space:5}){
        Text('食谱与健康科普').fontSize(this.textSize()+2).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
        Text('看看三餐搭配和慢病饮食知识').fontSize(this.textSize()-2).fontColor(muted).width('100%')
      }.layoutWeight(1)
      Text('›').fontSize(30).fontColor(warm)
    }.width('100%').padding(20).backgroundColor(white).borderRadius(24).onClick(()=>this.go(3))
  }
  @Builder
  metricInput(i:number){
    Column({space:9}){
      Row({space:6}){
        Text(fields[i]).fontSize(this.textSize()).fontWeight(FontWeight.Medium).fontColor(ink)
        Text(units[i]).fontSize(this.textSize()-3).fontColor(muted)
      }.width('100%')
      TextInput({text:this.values[i],placeholder:ranges[i]}).width('100%').height(58).fontSize(this.textSize()+2)
        .type(i<4?InputType.Number:InputType.NUMBER_DECIMAL).backgroundColor(paper).borderRadius(18)
        .accessibilityText(fields[i]+'，单位'+units[i]).onChange((v:string)=>{this.values[i]=v})
    }.width('100%')
  }
  @Builder
  readings(){
    Row({space:6}){
      ForEach(['记指标','历史记录'],(label:string,i:number)=>{
        Button(label).layoutWeight(1).height(50).fontSize(this.textSize()).fontWeight(FontWeight.Bold)
          .backgroundColor(this.historyView===(i===1)?warm:'#00ffffff')
          .fontColor(this.historyView===(i===1)?white:muted).animation({duration:190,curve:Curve.EaseInOut})
          .onClick(()=>{this.historyView=i===1})
      })
    }.width('100%').padding(5).backgroundColor(white).borderRadius(30)
    if(!this.historyView){
      Column({space:18}){
        Row({space:12}){
          this.icon($r('app.media.ic_heartbeat_dark'))
          Column({space:5}){
            this.heading('血压')
            this.label('高压和低压请一起填')
          }.layoutWeight(1)
        }.width('100%')
        this.metricInput(1)
        this.metricInput(2)
      }.card()
      Column({space:20}){
        this.heading('其他指标')
        this.label('测了哪项就填哪项，未测可留空。')
        ForEach([0,3,4,5],(i:number)=>{this.metricInput(i)})
      }.card()
      Column({space:14}){
        this.label('记录到 '+this.person()+' 的档案，时间以保存时为准。')
        if(!this.values.some((v:string)=>v.trim().length>0)){this.label('请先填写一项测量值。')}
        if(this.values.some((v:string)=>v.length>0)){
          Button('清空本次输入').fontSize(this.textSize()-1).fontColor(warm).backgroundColor(paper).width('100%').height(50).onClick(()=>{
            this.getUIContext().showAlertDialog({title:'清空输入？',message:'已保存的记录会继续保留。',
              primaryButton:{value:'保留',action:()=>{}},
              secondaryButton:{value:'清空',action:()=>{this.values=['','','','','','']}}})
          })
        }
      }.card()
    }else{
      Text('最近 '+this.data.records.length+' 条记录').fontSize(this.textSize()+3).fontColor(ink).fontWeight(FontWeight.Bold).width('100%')
      if(!this.data.records.length){this.label('暂无记录')}
      ForEach(this.data.records,(r:Reading)=>{
        Column({space:8}){
          this.label(localTime(r.time))
          Text(measurement(r)).fontSize(this.textSize()).fontColor(ink).width('100%')
        }.width('100%').padding(18).backgroundColor(white).borderRadius(24)
      })
    }
  }
  @Builder
  planRow(p:Plan,manage:boolean){
    Column({space:12}){
      Row({space:12}){
        this.icon($r('app.media.ic_pill_dark'))
        Column(){
          this.heading(p.name)
          this.label(p.dose)
        }.layoutWeight(1)
      }.width('100%')
      ForEach(p.times,(t:string)=>{
        Row(){
          Text(t).fontFamily('Nunito').fontSize(this.textSize()+3).fontWeight(FontWeight.Bold).fontColor(ink)
          Blank()
          if(!p.active||p.taken.includes(t)||!this.elder){
            Text(!p.active?'已暂停':p.taken.includes(t)?'已服用':'待本人确认').fontSize(this.textSize()).fontColor(warm)
          }else{
            Button('确认已服').height(48).fontSize(this.textSize()).backgroundColor(red).onClick(()=>{
              this.getUIContext().showAlertDialog({title:'确认已经服用？',message:p.name+' · '+t,
                primaryButton:{value:'取消',action:()=>{}},secondaryButton:{value:'已经服用',action:()=>{this.act(p,t)}}})
            })
          }
        }.width('100%')
      })
      if(manage){this.action(p.active?'暂停计划':'恢复计划',false,()=>{this.act(p,'')})}
    }.width('100%').padding(18).backgroundColor(white).borderRadius(24)
  }
  @Builder
  medicine(){
    Image($r('app.media.kit_medicine')).width('100%').height(140).objectFit(ImageFit.Contain).blendMode(BlendMode.MULTIPLY)
    if(this.elder){
      if(this.alarm){
        this.label('本机系统提醒已开启')
        this.action('关闭本机提醒',false,()=>{this.run('alarm')})
      }else{
        this.label('本机系统提醒未开启')
        if(this.counts(false)){this.action('开启本机提醒',false,()=>{this.run('alarm')})}
      }
    }else{this.label('可为老人维护每日计划，服药由老人本人确认。')}
    if(this.adding){this.action('收起表单',false,()=>{this.adding=false})}
    else{this.action('新增每日计划',true,()=>{this.adding=true})}
    if(this.adding){
      Column({space:14}){
        TextInput({text:this.med,placeholder:'药品名称'}).fontSize(this.textSize()).height(56).onChange((s:string)=>this.med=s)
        TextInput({text:this.dose,placeholder:'已有的用法说明'}).fontSize(this.textSize()).height(56).onChange((s:string)=>this.dose=s)
        this.label('每日提醒时间，最多 6 个')
        Row({space:8}){
          ForEach(['08:00','12:00','20:00'],(slot:string)=>{
            Button(slot).fontSize(this.textSize()).backgroundColor(sand).fontColor(warm).onClick(()=>{
              const existing=this.times.split(',').filter((v:string)=>v.length>0)
              this.times=existing.includes(slot)?existing.filter((v:string)=>v!==slot).join(','):existing.concat([slot]).sort().join(',')
            })
          })
        }.width('100%')

        TextInput({text:this.times,placeholder:'例如 08:00,20:00'}).height(56).fontSize(this.textSize()).onChange((s:string)=>this.times=s)
        this.action('保存计划',true,()=>{this.plan()})
      }.card()
    }
    if(!this.data.plans.length){this.label('暂无计划')}
    ForEach(this.data.plans,(p:Plan)=>{this.planRow(p,true)})
  }
  @Builder
  tab(n:number,title:string,active:Resource,normal:Resource){
    Column({space:4}){
      Image(this.page===n?active:normal).width(24).height(24)
        .translate({y:this.page===n?-2:0}).animation({duration:180,curve:Curve.EaseOut})
      Text(title).fontSize(this.elder?16:14).fontColor(this.page===n?white:sage)
    }.height(60).layoutWeight(1).justifyContent(FlexAlign.Center).borderRadius(24)
      .backgroundColor(this.page===n?'#20ffffff':'#00ffffff')
      .onClick(()=>this.go(n))
  }
  @Builder
  dock(){
    Stack({alignContent:Alignment.Bottom}){
      Row(){
        this.tab(0,'首页',$r('app.media.ic_house_light'),$r('app.media.ic_house_soft'))
        this.tab(1,'用药',$r('app.media.ic_pill_light'),$r('app.media.ic_pill_soft'))
        Blank().width(76)
        this.tab(3,'食谱',$r('app.media.ic_bowlfood_light'),$r('app.media.ic_bowlfood_soft'))
        this.tab(4,'我的',$r('app.media.ic_usercircle_light'),$r('app.media.ic_usercircle_soft'))
      }.padding({left:8,right:8}).height(72).width('100%').backgroundBlurStyle(BlurStyle.Thin)
        .linearGradient({angle:155,colors:[['#ef416e62',0],['#ed274940',0.6],['#f0376559',1]]})
        .borderRadius(36).border({width:1.3,color:'#aaffffff'}).shadow({radius:17,color:'#302e5148',offsetY:6})
      Column({space:5}){
        Image($r('app.media.ic_plus_light')).width(64).height(64).padding(14)
          .backgroundColor(this.page===2?'#235950':warm).borderRadius(32).border({width:4,color:paper})
          .shadow({radius:9,color:'#29376d64',offsetY:3})
        Text('记指标').fontSize(this.elder?17:15).fontWeight(FontWeight.Bold).fontColor(white)
      }.width(76).height(100).zIndex(2).accessibilityGroup(true).accessibilityText('记录身体指标')
        .onClick(()=>{if(!this.busy){this.historyView=false;this.go(2)}})
    }.width('100%').height(104)
  }
  private async loadPosts(more:boolean=false):Promise<void>{
    if(!this.token||!this.data.id||!this.data.consent||this.page!==3||(more&&(!this.morePosts||this.loadingPosts))){
      this.refreshPosts=false
      return
    }
    const seq=++this.postSeq
    this.loadingPosts=true
    if(!more)this.openPost=undefined
    this.postError=''
    const request=new Payload()
    request.elderId=this.data.id
    request.limit=5
    request.cursor=more?this.morePosts:''
    request.category=this.topic
    request.query=this.searchFor
    try{
      const page=JSON.parse(await post('recipes',request,this.token)) as RecipeResponse
      if(seq!==this.postSeq||this.data.id!==request.elderId||!this.data.consent)return
      const incoming=page.recipes.filter((entry:Recipe)=>!more||!this.recipeList.some((old:Recipe)=>old.id===entry.id))
      this.recipeList=more?this.recipeList.concat(incoming):incoming
      this.morePosts=page.nextCursor||''

    }catch(e){
      if(seq!==this.postSeq)return
      const message=(e as Error).message
      this.postError=message||'加载失败，请下拉刷新'
      if(!more||message.includes('授权')||message.includes('登录')||message.includes('关联')){
        this.openPost=undefined
        this.recipeList=[]
        this.morePosts=''
      }
    }finally{
      if(seq===this.postSeq){this.loadingPosts=false;this.refreshPosts=false}
    }
  }
  private filterPosts(category:string):void{
    this.topic=category
    this.searchFor=this.postInput.trim()
    this.recipeList=[]
    this.morePosts=''
    this.loadPosts()
  }
  @Builder
  articleCard(item:Recipe,detail:boolean){
    Column({space:14}){
      Text(item.title).width('100%').fontSize(this.textSize()+5).fontWeight(FontWeight.Bold).lineHeight(this.textSize()+17).fontColor(ink)
      Row({space:8}){
        Image($r('app.media.ic_bowlfood_soft')).width(32).height(32).padding(4).backgroundColor(warm).borderRadius(16)
        Text('知颐 · '+item.category).fontSize(this.textSize()-1).fontColor(warm).fontWeight(FontWeight.Bold)
        Blank()
        Text(item.updated_at.slice(0,10)).fontSize(this.textSize()-3).fontColor(muted)
      }.width('100%')
      if(item.cover){
        Image(serviceOrigin+'/ui/guides/'+item.cover+'.jpg')
          .width('100%').aspectRatio(16/9).objectFit(ImageFit.Cover).borderRadius(20)
          .backgroundColor(paper).accessibilityText(item.title+'配图')
      }
      if(detail){
        if(item.article){Text(item.article).fontSize(this.textSize()+1).lineHeight(this.textSize()+15).fontColor(ink).width('100%')}
        if(item.breakfast){
          ForEach(['早餐','午餐','晚餐'],(title:string,i:number)=>{
            Text(title+'  '+(i===0?item.breakfast:i===1?item.lunch:item.dinner)).width('100%').fontSize(this.textSize()).lineHeight(this.textSize()+12).fontColor(ink).padding(14).backgroundColor(paper).borderRadius(18)
          })
        }
        Text(item.note).fontSize(this.textSize()).fontColor(warm).lineHeight(this.textSize()+10).width('100%')
        if(item.source){Text('资料来源  '+item.source).fontSize(this.textSize()-2).fontColor(muted).lineHeight(this.textSize()+8).width('100%').copyOption(CopyOptions.LocalDevice)}
      }else{
        Text(item.article||('早餐  '+item.breakfast+'。午餐  '+item.lunch+'。晚餐  '+item.dinner)).width('100%').fontSize(this.textSize()).lineHeight(this.textSize()+12).fontColor(ink).maxLines(3).textOverflow({overflow:TextOverflow.Ellipsis})
      }
      if(!detail){
        Text('阅读全文  ›').width('100%').height(50).textAlign(TextAlign.Center).fontSize(this.textSize()).fontColor(warm).fontWeight(FontWeight.Bold).backgroundColor('#bce1f1e8').borderRadius(25)
      }else{
        Text('饮食科普仅供参考，请遵医嘱。').fontSize(this.textSize()).fontColor(warm).width('100%')
      }
    }.card().onClick(()=>{if(!detail&&!this.refreshPosts)this.openPost=item})
  }
  @Builder
  articleDetail(item:Recipe){
    Column({space:10}){
      Row({space:12}){
        Button('返回列表').height(54).padding({left:18,right:18}).fontSize(this.textSize()).fontColor(white).backgroundColor(warm)
          .onClick(()=>{this.openPost=undefined})
        Text('食谱与科普').fontSize(this.textSize()+2).fontColor(ink).fontWeight(FontWeight.Bold)
      }.width('100%').padding(10).backgroundBlurStyle(BlurStyle.Thin).backgroundColor('#caffffff').borderRadius(34)
      Scroll(){
        Column({space:18}){
          this.articleCard(item,true)
          this.action('返回食谱列表',false,()=>{this.openPost=undefined})
        }.width('100%').constraintSize({maxWidth:660}).padding({left:12,right:12,bottom:30})
      }.width('100%').layoutWeight(1).align(Alignment.Top)
    }.height('100%').width('100%').padding({top:14,bottom:8})
  }
  @Builder
  food(){
    Column({space:14}){
      Row({space:8}){
        TextInput({text:this.postInput,placeholder:'搜糖尿病、少盐等'}).layoutWeight(1).height(56).fontSize(this.textSize()).maxLength(60).backgroundColor(white)
          .onChange((v:string)=>{this.postInput=v}).onSubmit(()=>this.filterPosts(this.topic))
        Button('搜索').height(56).fontSize(this.textSize()).backgroundColor(warm).onClick(()=>this.filterPosts(this.topic))
      }.width('100%')
      List({space:10}){
        ForEach(['','血糖','血压','家常菜','健康知识'],(name:string)=>{
          ListItem(){
            Button(name||'全部').height(52).fontSize(this.textSize()).fontColor(this.topic===name?white:ink).backgroundColor(this.topic===name?warm:white)
              .onClick(()=>this.filterPosts(name))
          }
        })
      }.height(56).width('100%').listDirection(Axis.Horizontal).scrollBar(BarState.Off)
      Text('饮食科普仅供参考，请遵医嘱。').fontSize(this.textSize()-1).fontColor(warm).width('100%')
    }.width('100%').padding(14).backgroundBlurStyle(BlurStyle.Thin).backgroundColor('#b3ffffff').border({width:1,color:white}).borderRadius(30)
    if(this.recipeList.length>0){
      Text('已加载 '+this.recipeList.length+' 篇  ·  下拉刷新'+(this.morePosts?'，上滑查看更多':'')).width('100%').fontSize(this.textSize()-2).fontColor(muted)
    }
    ForEach(this.recipeList,(item:Recipe)=>{this.articleCard(item,false)},(item:Recipe)=>item.id+item.updated_at)
    if(this.loadingPosts){this.label('正在加载…')}
    else if(this.postError){
      this.label(this.postError)
      this.action('刷新重试',false,()=>{this.scroll.scrollTo({xOffset:0,yOffset:0});this.loadPosts()})
    }else if(!this.recipeList.length){
      this.label('暂无匹配的文章')
      this.action('查看全部',false,()=>{this.postInput='';this.filterPosts('')})
    }else if(this.morePosts){
      this.action('加载更多',false,()=>this.loadPosts(true))
    }else{this.label('已全部加载')}
    this.action('刷新文章',false,()=>{this.scroll.scrollTo({xOffset:0,yOffset:0});this.loadPosts()})
  }

  @Builder
  header(){
    Row({space:10}){
      Column({space:4}){
        Text(this.page===0?'知颐 · 每日健康':titles[this.page]).fontSize(this.elder?17:14).fontColor(warm).width('100%')
        Text((this.page===0&&this.elder?(new Date().getHours()<12?'上午好，':new Date().getHours()<18?'下午好，':'晚上好，'):'')+this.person()).fontSize(28).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
      }.layoutWeight(1)
      Image(this.elder?$r('app.media.kit_elder'):$r('app.media.kit_daughter')).width(48).height(48).borderRadius(24).backgroundColor(sand).border({width:2,color:white}).onClick(()=>this.go(4))
    }.width('100%')
    if(!this.elder && this.data.list.length>1){
      List({space:10}){
        ForEach(this.data.list,(person:Person)=>{
          ListItem(){
            Button(person.name+' · '+person.age+'岁').height(56).fontSize(16).fontColor(person.id===this.data.id?white:ink)
              .backgroundColor(person.id===this.data.id?ink:white).onClick(()=>this.choose(person.id))
          }
        })
      }.listDirection(Axis.Horizontal).scrollSnapAlign(ScrollSnapAlign.START).height(60).width('100%')
    }
    if(this.pending){
      this.label('当前有未保存的内容。切换老人会丢弃这些输入和待确认的指标。')
      this.action('丢弃并切换',false,()=>this.switchTo(this.pending))
      this.action('保留内容，暂不切换',true,()=>{this.pending=''})
    }
    if(this.busy){this.label('正在同步…')}
    if(this.note){Text(this.note).width('100%').fontColor(ink).fontSize(this.textSize()).padding(14).backgroundColor(white).borderRadius(16)}
  }
  build(){
    Column(){
      Stack(){
      Refresh({refreshing:$$this.refreshPosts}){
      Scroll(this.scroll){
        Column({space:22}){
          if(!this.token){
            if(this.authStep===1){this.roleGuide()}
            else if(this.authStep===2){this.registration()}
            else{this.login()}
          }
          else{
            this.header()
            if(this.page===4){
              if(this.elder&&this.data.consent){this.elderInvite()}
              else if(!this.elder){this.familyBinding()}
              Column({space:14}){
                this.heading('账号与设置')
                this.label(this.name+(this.elder?' · 老人大字模式':' · 子女'))
                Text('上次同步 '+(this.seen||'尚未同步')).fontColor(muted).fontSize(this.textSize()).width('100%')
                this.action('刷新资料',false,()=>{this.run('state')})
                this.action('退出登录',false,()=>{this.run('logout')})
              }.card()
            }else if(!this.data.id||!this.data.consent){
              this.label(!this.data.id?'尚未绑定老人，请向老人获取绑定码。':'尚未登记采集授权，请联系系统管理员。')
              if(!this.elder){this.familyBinding()}
              this.action('刷新资料',false,()=>{this.run('state')})
              this.action('退出登录',false,()=>{this.run('logout')})
            }else if(this.page===0){this.home()}
            else if(this.page===1){this.medicine()}
            else if(this.page===2){this.readings()}
            else{this.food()}
          }
        }.enabled(!this.busy).width('100%').constraintSize({maxWidth:660}).padding({left:12,right:12,top:26,bottom:24}).opacity(this.alpha).translate({y:(1-this.alpha)*18})
      }.height('100%').width('100%').align(Alignment.Top).scrollBar(BarState.Off)
        .onReachEnd(()=>{if(this.page===3&&!this.openPost&&this.morePosts&&!this.loadingPosts&&!this.postError)this.loadPosts(true)})
      }.height('100%').width('100%').visibility(this.openPost?Visibility.Hidden:Visibility.Visible).pullToRefresh(this.page===3&&this.data.consent)
        .onRefreshing(()=>{this.loadPosts()})
      if(this.openPost&&this.page===3&&this.data.consent){
        this.articleDetail(this.openPost)
      }
      }.layoutWeight(1).width('100%')
      if(this.token&&this.page===2&&!this.historyView&&this.data.consent&&this.values.some((v:string)=>v.trim().length>0)){
        Button('保存本次测量').width('94%').height(54).margin({top:8,bottom:8}).fontSize(this.textSize())
          .backgroundColor(warm).fontColor(white).fontWeight(FontWeight.Bold).enabled(!this.busy).onClick(()=>this.record())
      }
      if(this.token&&!this.openPost){this.dock()}
    }.padding(8).height('100%').width('100%').linearGradient({angle:135,colors:[['#badfce',0],['#eaf4ef',0.34],['#fcf1dd',0.65],['#b8dfd7',1]]})
  }
}
