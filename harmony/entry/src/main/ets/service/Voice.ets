import { VoiceCue } from './SpeechOutput'
import { speechRecognizer } from '@kit.CoreSpeechKit'
import { abilityAccessCtrl, common } from '@kit.AbilityKit'

const careWords:string[]=['血压','收缩压','舒张压','高压','低压','毫米汞柱','心率','血氧','血糖','空腹血糖','餐后血糖','体温','用药提醒','服药','健康食谱','历史记录','小康']

// Interim text can be revised. Only completed clauses are stable between callbacks.
export class VoiceTranscript {
  private committed:string=''
  private partial:string=''
  private ended:boolean=false

  update(text:string,final:boolean,last:boolean):string {
    const value=text.trim()
    if(!this.ended&&value){
      const next=(this.committed&&value.startsWith(this.committed)?value:this.committed+value).slice(0,800)
      if(final){
        this.committed=next
        this.partial=''
        this.ended=last
      }else{
        this.partial=next
      }
    }
    return (this.partial||this.committed).slice(0,800)
  }
}

export interface VoiceEvents {
  onStatus: (status:string)=>void
  onText: (text:string)=>void
  onError: (message:string)=>void
  onActivity: (active:boolean)=>void
  onDone: ()=>void
}

// Each session owns its engine. Late permission/engine callbacks cannot revive a cancelled session.
export class VoiceInput {
  private engine:speechRecognizer.SpeechRecognitionEngine|undefined=undefined
  private serial:number=0
  private session:string=''
  private finishing:boolean=false
  private audioEnded:boolean=false
  private tailTimer:number=-1
  private completionTimer:number=-1
  private cue:VoiceCue=new VoiceCue()
  private timer:number=-1
  private events:VoiceEvents|undefined=undefined

  private release():void {
    clearTimeout(this.timer)
    clearTimeout(this.tailTimer)
    clearTimeout(this.completionTimer)
    this.finishing=false
    this.audioEnded=false
    const engine=this.engine
    this.engine=undefined
    if(engine){try{engine.shutdown()}catch(_){}}
  }
  cancel():void {
    this.serial++
    this.cue.stop()
    this.events?.onActivity(false)
    const engine=this.engine
    const session=this.session
    this.session=''
    if(engine&&session){try{engine.cancel(session)}catch(_){}}
    this.release()
    this.events?.onStatus('idle')
    this.events=undefined
  }
  // Keep the microphone open briefly for the last syllable after a manual stop.
  finish():void {
    if(!this.engine||!this.session||this.finishing)return
    const ticket=this.serial
    this.waitForResult(ticket)
    this.tailTimer=setTimeout(()=>this.flush(ticket),380)
  }
  private waitForResult(ticket:number):void {
    if(this.finishing)return
    this.finishing=true
    clearTimeout(this.timer)
    this.timer=setTimeout(()=>this.fail(ticket,'等待识别超时，请重试或打字输入。'),8000)
    this.events?.onActivity(false)
    this.events?.onStatus('finishing')
  }
  // Native endpoint detection already closed the audio stream. A queued manual
  // finish must not ask the recognizer to close it a second time.
  private nativeEnd(ticket:number):void {
    this.audioEnded=true
    clearTimeout(this.tailTimer)
    this.waitForResult(ticket)
  }
  private flush(ticket:number):void {
    if(ticket!==this.serial||this.audioEnded||!this.engine||!this.session)return
    try{this.engine.finish(this.session)}catch(_){
      // Native end-of-speech can race with finish. Allow the final callbacks to drain.
      if(ticket!==this.serial||this.audioEnded)return
      clearTimeout(this.timer)
      this.timer=setTimeout(()=>this.fail(ticket,'录音已结束，请核对文字或重试。'),1500)
    }
  }
  private complete(ticket:number):void {
    if(ticket!==this.serial)return
    const events=this.events
    this.serial++
    this.session=''
    this.release()
    this.events=undefined
    events?.onActivity(false)
    events?.onStatus('idle')
    this.cue.play(true)
    events?.onDone()
  }
  private fail(ticket:number,message:string):void {
    if(ticket!==this.serial)return
    const events=this.events
    this.cancel()
    events?.onError(message)
  }
  async start(context:common.UIAbilityContext,events:VoiceEvents):Promise<void> {
    this.cancel()
    const ticket=this.serial
    const transcript=new VoiceTranscript()
    this.events=events
    events.onStatus('starting')
    this.timer=setTimeout(()=>this.fail(ticket,'语音服务准备超时，请重试或打字输入。'),20000)
    try{
      if(!canIUse('SystemCapability.AI.SpeechRecognizer'))throw new Error('当前设备不支持语音识别，请打字输入。')
      const permission=await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context,['ohos.permission.MICROPHONE'])
      if(ticket!==this.serial)return
      if(permission.authResults.length!==1||permission.authResults[0]!==0)throw new Error('未获得麦克风权限，可在系统设置中开启，或直接打字输入。')
      const engine=await speechRecognizer.createEngine({language:'zh-CN',online:1,extraParams:{locate:'CN',recognizerMode:'long'}})
      if(ticket!==this.serial){try{engine.shutdown()}catch(_){};return}
      this.engine=engine
      await this.cue.play()
      if(ticket!==this.serial)return
      const session='care_'+Date.now().toString()+'_'+ticket.toString()
      this.session=session
      let lastResult=false
      let completed=false
      const listener:speechRecognizer.RecognitionListener={
        onStart:(id:string,_message:string)=>{
          if(ticket!==this.serial||id!==this.session)return
          if(this.finishing)return
          clearTimeout(this.timer)
          events.onStatus('listening')
        },
        onEvent:(id:string,code:number,_message:string)=>{
          if(ticket!==this.serial||id!==this.session)return
          if(code===1&&!this.finishing)events.onActivity(true)
          // Long-mode VAD boundaries end a clause, not the recording.
          if(code===3)events.onActivity(false)
        },
        onResult:(id:string,result:speechRecognizer.SpeechRecognitionResult)=>{
          if(ticket!==this.serial||id!==this.session||lastResult)return
          if(!result.result.trim())return
          events.onText(transcript.update(result.result,result.isFinal,result.isLast))
          if(result.isFinal&&result.isLast){
            lastResult=true
            this.nativeEnd(ticket)
            clearTimeout(this.timer)
            if(completed)this.complete(ticket)
            else this.timer=setTimeout(()=>this.complete(ticket),1500)
          }
        },
        onComplete:(id:string,_message:string)=>{
          if(ticket!==this.serial||id!==this.session||completed)return
          completed=true
          this.nativeEnd(ticket)
          clearTimeout(this.timer)
          // Allow a final transcript already in the callback queue to replace
          // interim text before shutting down the engine.
          if(lastResult)this.complete(ticket)
          else this.completionTimer=setTimeout(()=>this.complete(ticket),220)
        },
        onError:(id:string,_code:number,_message:string)=>{
          if(id!==this.session)return
          this.fail(ticket,'本次语音未能识别，请重试或打字输入。')
        }
      }
      engine.setListener(listener)
      engine.startListening({
        sessionId:session,
        audioInfo:{audioType:'pcm',sampleRate:16000,soundChannel:1,sampleBit:16},
        extraParams:{recognitionMode:0,maxAudioDuration:28800000,sessionGeneralLexicon:careWords}
      })
    }catch(e){
      const message=(e as Error).message
      this.fail(ticket,message&&message.includes('请')?message:'当前语音服务不可用，请检查设备语音服务或打字输入。')
    }
  }
}
