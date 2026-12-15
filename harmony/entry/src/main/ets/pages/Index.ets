import { common } from '@kit.AbilityKit'
import { Snapshot, Plan, Person, Reading, Login, Payload, post, reminders, measurement, Recipe, RecipeResponse } from '../service/Mobile'

const ink='#243b35'
const warm='#376d64'
const muted='#526d65'
const sand='#dfede5'
const paper='#eff5f2'
const red='#376d64'
const sage='#b7c6c2'
const white='#ffffff'
const fields=['心率 · 次/分','收缩压 · mmHg','舒张压 · mmHg','血氧 · %','体温 · ℃','血糖 · mmol/L']
const ranges=['30–220','50–250','30–150','60–100','34–43','1–40']
function localTime(raw:string):string {
  const d=new Date(raw)
  return (d.getMonth()+1)+'月'+d.getDate()+'日 '+d.toTimeString().slice(0,5)
}
const titles=['今天','用药提醒','身体指标','健康食谱','我的']
const mealsName=['早餐','午餐','晚餐']

@Entry
@Component
struct Index {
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
  @State menu:number=0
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
  private textSize():number{return this.elder?20:16}
  private person():string{
    const p=this.data.list.find((x:Person)=>x.id===this.data.id)
    return p?p.name:'未关联老人'
  }
  aboutToAppear():void{
    this.getUIContext().getFont().registerFont({familyName:'Nunito',familySrc:$rawfile('nunito.ttf')})
    this.timer=setInterval(()=>{if(this.token && !this.busy)this.run('state')},60000)
  }
  aboutToDisappear():void{clearInterval(this.timer)}
  onPageShow():void{if(this.token)this.run('state')}
  private reset():void{
    this.values=['','','','','','']
    this.med=''
    this.times=''
    this.dose=''
    this.recipeList=[]
    this.menu=0
    this.adding=false
    this.pending=''
    this.lastBody=''
  }
  private go(n:number):void{
    if(this.busy)return
    this.page=n
    this.note=''
    this.pending=''
    this.scroll.scrollTo({xOffset:0,yOffset:0})
    this.alpha=0.35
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
    this.seen=''
    this.reset()
    this.go(0)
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
      if(next.id!==this.data.id){this.reset();this.go(0)}
      if(!next.consent)this.reset()
      this.data=next
      this.recipeList=[]
      if(next.id&&next.consent){
        const recipeQuery=new Payload()
        recipeQuery.elderId=next.id
        try { this.recipeList=(JSON.parse(await post('recipes',recipeQuery,this.token)) as RecipeResponse).recipes }
        catch (_) { this.note='食谱同步失败，请刷新重试' }
      }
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
  private choose(id:string):void{
    if(id===this.data.id)return
    if(this.med||this.dose||this.times||this.values.join('')){
      this.pending=id
      return
    }
    this.switchTo(id)
  }
  private switchTo(id:string):void{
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
    .width('100%').padding(22).backgroundColor('#cfffffff').backgroundBlurStyle(BlurStyle.Thin).borderRadius(40)
    .border({width:1,color:'#d9ffffff'}).shadow({radius:20,color:'#142e5148',offsetY:8})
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
        this.label('老人登录后自动使用大字模式。账号由系统管理员创建。')
      }.card()
    }.width('100%').padding({top:40})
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
      if(i===0&&r.heart!=null||i===1&&r.systolic!=null||i===2&&r.oxygen!=null||i===3&&r.temp!=null)return localTime(r.time)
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
    }.layoutWeight(1).padding(16).backgroundColor('#d9ffffff').backgroundBlurStyle(BlurStyle.Thin).borderRadius(24).border({width:1,color:'#33b7c6c2'})
  }
  @Builder
  home(){
    Column({space:16}){
      Row(){
        Text('每日照护').fontSize(this.textSize()-2).fontColor(warm)
        Blank()
        Text(this.counts(true)+' / '+this.counts(false)+' 已确认').fontFamily('Nunito').fontSize(this.textSize()-2).fontColor(warm)
      }.width('100%')
      Text(this.counts(false)?'把每一次用药\n安心记下来。':'今天，也要\n好好照顾自己。').fontSize(this.elder?29:27).fontWeight(FontWeight.Bold).lineHeight(39).fontColor(ink).width('100%')
      Row({space:10}){
        Image($r('app.media.ic_pill_dark')).width(22).height(22)
        Text(this.nextDose()).fontSize(this.textSize()-1).fontColor(warm).layoutWeight(1)
      }.width('100%')
      Image($r('app.media.kit_family')).width('100%').height(130).objectFit(ImageFit.Contain).blendMode(BlendMode.MULTIPLY)
      Button(this.counts(false)?'查看今日用药':'添加用药计划').height(48).padding({left:20,right:20}).fontSize(this.textSize()-1).fontWeight(FontWeight.Bold).backgroundColor(ink).fontColor(white).onClick(()=>this.go(1))
    }.width('100%').padding(24).backgroundColor(sand).borderRadius(40).alignItems(HorizontalAlign.Start)
    Row(){
      Text('最近身体指标').fontSize(this.textSize()+3).fontWeight(FontWeight.Bold).fontColor(ink)
      Blank()
      Button('查看记录').fontSize(this.textSize()-2).fontColor(warm).backgroundColor(white).height(44).padding({left:14,right:14}).onClick(()=>{this.historyView=true;this.go(2)})
    }.width('100%').margin({top:8})
    Row({space:12}){this.metric('心率',0);this.metric('血压 mmHg',1)}.width('100%')
    Row({space:12}){this.metric('血氧',2);this.metric('体温',3)}.width('100%')
    Row({space:14}){
      this.icon($r('app.media.ic_bowlfood_dark'))
      Column({space:5}){
        Text('今天吃点什么').fontSize(this.textSize()+2).fontWeight(FontWeight.Bold).fontColor(ink).width('100%')
        Text('看看为你搭配的一日三餐').fontSize(this.textSize()-2).fontColor(muted).width('100%')
      }.layoutWeight(1)
      Text('›').fontSize(30).fontColor(warm)
    }.width('100%').padding(20).backgroundColor(white).borderRadius(24).onClick(()=>this.go(3))
  }
  @Builder
  readings(){
    Row({space:8}){
      Button('记录测量').layoutWeight(1).height(48).fontSize(this.textSize()).backgroundColor(this.historyView?white:ink).fontColor(this.historyView?ink:white).onClick(()=>this.historyView=false)
      Button('历史记录').layoutWeight(1).height(48).fontSize(this.textSize()).backgroundColor(this.historyView?ink:white).fontColor(this.historyView?white:ink).onClick(()=>this.historyView=true)
    }.width('100%')
    if(!this.historyView){
    Column({space:14}){
      this.heading('记录本次测量')
      this.label('未测项目留空，按保存时间记录。')
      ForEach(fields,(f:string,i:number)=>{
        Row({space:8}){
          Text(f).fontSize(this.textSize()-1).fontColor(ink).layoutWeight(1)
          TextInput({text:this.values[i],placeholder:ranges[i]}).width('46%').height(52).fontSize(this.textSize())
            .type(i<4?InputType.Number:InputType.NUMBER_DECIMAL).backgroundColor(paper)
            .onChange((v:string)=>{this.values[i]=v})
        }.width('100%')
      })
      this.action('保存记录',true,()=>{this.record()})
      if(this.values.some((v:string)=>v.length>0)){
        Button('清空本次输入').fontSize(this.textSize()-1).fontColor(warm).height(48).onClick(()=>{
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
    Column({space:1}){
      Image(this.page===n?active:normal).width(22).height(22)
      Text(title).fontSize(this.elder?16:13).fontColor(this.page===n?white:sage)
    }.height(56).layoutWeight(1).justifyContent(FlexAlign.Center).onClick(()=>this.go(n))
  }
  @Builder
  dock(){
    Row(){
      this.tab(0,'首页',$r('app.media.ic_house_light'),$r('app.media.ic_house_soft'))
      this.tab(1,'用药',$r('app.media.ic_pill_light'),$r('app.media.ic_pill_soft'))
      Column(){
        Button({type:ButtonType.Circle}){
          Image($r('app.media.ic_plus_light')).width(26).height(26)
        }.width(56).height(56).backgroundColor(red).border({width:4,color:paper}).shadow({radius:10,color:'#4d376d64'}).accessibilityText('记录身体指标').onClick(()=>this.go(2))
        Text('记指标').fontSize(this.elder?16:13).fontColor(white)
      }.width(68).translate({y:-20}).onClick(()=>this.go(2))
      this.tab(3,'食谱',$r('app.media.ic_bowlfood_light'),$r('app.media.ic_bowlfood_soft'))
      this.tab(4,'我的',$r('app.media.ic_usercircle_light'),$r('app.media.ic_usercircle_soft'))
    }.padding({left:8,right:8}).height(64).width('100%').backgroundColor('#e02e5148').backgroundBlurStyle(BlurStyle.Thin,{colorMode:ThemeColorMode.DARK}).border({width:1,color:'#88ffffff'}).borderRadius(32)
  }
  @Builder
  food(){
    Column({space:16}){
      Image($r('app.media.kit_meal')).width('100%').height(170).objectFit(ImageFit.Contain).blendMode(BlendMode.MULTIPLY)
      this.heading('今日参考食谱')
      Text('仅供参考，请结合个人饮食禁忌选择。').fontSize(this.textSize()).fontColor(ink).padding(16).backgroundColor(sand).borderRadius(20)
      if(this.recipeList.length){
        Text(this.recipeList[this.menu%this.recipeList.length].title).fontSize(this.textSize()+3).fontWeight(FontWeight.Bold).fontColor(ink)
        ForEach(['早餐','午餐','晚餐'],(title:string,i:number)=>{
          Column({space:6}){
            this.heading(title)
            Text(i===0?this.recipeList[this.menu%this.recipeList.length].breakfast:i===1?this.recipeList[this.menu%this.recipeList.length].lunch:this.recipeList[this.menu%this.recipeList.length].dinner).fontSize(this.textSize()).fontColor(ink).width('100%')
          }.width('100%').padding(16).backgroundColor('#bfffffff').borderRadius(20)
        })
        Text(this.recipeList[this.menu%this.recipeList.length].note).fontSize(this.textSize()).fontColor(muted)
        if(this.recipeList.length>1){this.action('换一份参考食谱',false,()=>{this.menu++})}
      }else{
        this.label('暂无适用的已发布食谱。系统管理员发布后可刷新查看。')
      }
      this.action('刷新食谱',false,()=>{this.run('state')})
    }.card()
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
      this.label('切换将丢弃未保存的输入。')
      this.action('丢弃并切换',true,()=>this.switchTo(this.pending))
      this.action('取消切换',false,()=>{this.pending=''})
    }
    if(this.busy){this.label('正在同步…')}
    if(this.note){Text(this.note).width('100%').fontColor(ink).fontSize(this.textSize()).padding(14).backgroundColor(white).borderRadius(16)}
  }
  build(){
    Column(){
      Scroll(this.scroll){
        Column({space:16}){
          if(!this.token){this.login()}
          else{
            this.header()
            if(this.page===4){
              Column({space:14}){
                this.heading(this.name)
                this.label(this.elder?'老人 · 大字模式':'子女 · 仅管理已绑定老人')
                Text('上次同步 '+(this.seen||'尚未同步')).fontColor(muted).fontSize(this.textSize()).width('100%')
                this.action('刷新资料',false,()=>{this.run('state')})
                this.action('退出登录',false,()=>{this.run('logout')})
              }.card()
            }else if(!this.data.id||!this.data.consent){
              this.label(!this.data.id?'暂无关联档案，请联系系统管理员或刷新重试。':'尚未登记采集授权，请联系系统管理员。')
              this.action('刷新资料',false,()=>{this.run('state')})
              this.action('退出登录',false,()=>{this.run('logout')})
            }else if(this.page===0){this.home()}
            else if(this.page===1){this.medicine()}
            else if(this.page===2){this.readings()}
            else{this.food()}
          }
        }.enabled(!this.busy).width('100%').constraintSize({maxWidth:660}).padding({left:12,right:12,top:24,bottom:28}).opacity(this.alpha)
      }.layoutWeight(1).width('100%').align(Alignment.Top).scrollBar(BarState.Off)
      if(this.token){this.dock()}
    }.padding(8).height('100%').width('100%').linearGradient({angle:135,colors:[['#dcece2',0],['#f7f5ee',0.55],['#dae9e2',1]]})
  }
}
