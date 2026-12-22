import { textToSpeech } from '@kit.CoreSpeechKit'
import { audio } from '@kit.AudioKit'
export class SpeechOutput {
  private engine:textToSpeech.TextToSpeechEngine|undefined=undefined
  private serial:number=0
  private timer:number=-1
  stop():void{
    this.serial++;clearTimeout(this.timer)
    const engine=this.engine;this.engine=undefined
    if(engine){try{engine.stop()}catch(_){};try{engine.shutdown()}catch(_){}}
  }
  async speak(text:string,onState:(active:boolean)=>void,onError:()=>void):Promise<void>{
    this.stop();const ticket=this.serial;onState(true)
    this.timer=setTimeout(()=>{if(ticket===this.serial){this.stop();onState(false);onError()}},45000)
    try{
      if(!canIUse('SystemCapability.AI.TextToSpeech'))throw new Error('unsupported')
      const engine=await textToSpeech.createEngine({language:'zh-CN',person:0,online:1})
      if(ticket!==this.serial){try{engine.shutdown()}catch(_){};return}
      this.engine=engine
      const complete=()=>{if(ticket!==this.serial)return;this.stop();onState(false)}
      engine.setListener({
        onStart:(_id:string,_response:textToSpeech.StartResponse)=>{},
        onComplete:(_id:string,response:textToSpeech.CompleteResponse)=>{if(response.type===1)complete()},
        onStop:(_id:string,_response:textToSpeech.StopResponse)=>{complete()},
        onError:(_id:string,_code:number,_message:string)=>{if(ticket!==this.serial)return;complete();onError()}
      })
      engine.speak(text.slice(0,1500),{requestId:'care_read_'+Date.now().toString(),extraParams:{speed:0.9,volume:0.7,playType:1,queueMode:1}})
    }catch(_){if(ticket===this.serial){this.stop();onState(false);onError()}}
  }
}
export class VoiceCue {
  private renderer:audio.AudioRenderer|undefined=undefined
  private serial:number=0
  stop():void{
    this.serial++
    const renderer=this.renderer;this.renderer=undefined
    if(renderer)renderer.release().catch(()=>{})
  }
  async play(end:boolean=false):Promise<void>{
    this.stop();const ticket=this.serial
    let renderer:audio.AudioRenderer|undefined=undefined
    try{
      renderer=await audio.createAudioRenderer({
        streamInfo:{samplingRate:audio.AudioSamplingRate.SAMPLE_RATE_16000,channels:audio.AudioChannel.CHANNEL_1,sampleFormat:audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,encodingType:audio.AudioEncodingType.ENCODING_TYPE_RAW},
        rendererInfo:{usage:audio.StreamUsage.STREAM_USAGE_VOICE_ASSISTANT,rendererFlags:0}
      })
      if(ticket!==this.serial){await renderer.release();return}
      this.renderer=renderer
      const count=1600,samples=new Int16Array(count)
      for(let i=0;i<count;i++)samples[i]=Math.round(Math.sin(2*Math.PI*(end?540:760)*i/16000)*1800*Math.sin(Math.PI*i/count))
      await renderer.start()
      let offset=0
      while(offset<samples.byteLength&&ticket===this.serial){
        const written=await renderer.write(samples.buffer.slice(offset))
        if(written<=0)break
        offset+=written
      }
      if(ticket===this.serial){await renderer.drain();await renderer.stop()}
    }catch(_){}finally{
      if(renderer){if(this.renderer===renderer)this.renderer=undefined;try{await renderer.release()}catch(_){}}
    }
  }
}
