// Only rewrite complete, explicitly labelled measurements for the editable preview.
// Do not infer units or missing digits, especially phrases such as “一百二”.
const digits:string='零一二三四五六七八九'

function integerValue(raw:string):number {
  if(/^[零一二三四五六七八九]{1,3}$/.test(raw)){
    let result=0
    for(let i=0;i<raw.length;i++)result=result*10+digits.indexOf(raw.charAt(i))
    return result
  }
  let rest=raw
  let hundreds=0
  if(/^[一二三四五六七八九]百/.test(rest)){
    hundreds=digits.indexOf(rest.charAt(0))*100
    rest=rest.slice(2)
    if(!rest)return hundreds
    if(/^零[一二三四五六七八九]$/.test(rest))return hundreds+digits.indexOf(rest.charAt(1))
    if(rest.startsWith('十'))return -1
  }
  if(!/^[一二三四五六七八九]?十[一二三四五六七八九]?$/.test(rest))return -1
  const tens=rest.startsWith('十')?1:digits.indexOf(rest.charAt(0))
  return hundreds+tens*10+(rest.endsWith('十')?0:digits.indexOf(rest.charAt(rest.length-1)))
}

function writtenNumber(raw:string):string {
  const normalized=raw.replace(/〇/g,'零').replace(/两百/g,'二百')
  const parts=normalized.split('点')
  if(parts.length>2||parts.length===2&&!/^[零一二三四五六七八九]$/.test(parts[1]))return raw
  const n=integerValue(parts[0])
  if(n<0)return raw
  return parts.length===2?n.toString()+'.'+digits.indexOf(parts[1]).toString():n.toString()
}

export function spokenMetrics(text:string):string {
  const pattern=/(收缩压|舒张压|高压|低压|心率|血氧饱和度|血氧|血糖|体温|血压)(?:是|为|量到|测得|：|:)?\s*(?:百分之)?([零〇一二两三四五六七八九十百点]+)(?=$|[\s，。、,！!？?；;]|度|次|毫米汞柱|毫摩尔|高压|低压|收缩压|舒张压|心率|血糖|体温|血氧|比|\/)/g
  let output=''
  let cursor=0
  let match=pattern.exec(text)
  while(match!==null){
    const raw=match[2]
    const end=match.index+match[0].length
    output+=text.slice(cursor,end-raw.length)+writtenNumber(raw)
    cursor=end
    if(match[1]==='血压'){
      const low=/^([比\/])([零〇一二两三四五六七八九十百]+)(?=$|[\s，。、,！!？?；;]|毫米汞柱)/.exec(text.slice(end))
      if(low!==null){
        output+=low[1]+writtenNumber(low[2])
        cursor+=low[0].length
        pattern.lastIndex=cursor
      }
    }
    match=pattern.exec(text)
  }
  return output+text.slice(cursor)
}
