import test from 'node:test';
import assert from 'node:assert/strict';
import {createAssistantClient,createVoiceCorrector} from '../server/assistant.mjs';

test('小康只发送确认文字，不携带档案；固定官方端点与私有密钥',async()=>{
  let request;
  const ask=createAssistantClient({apiKey:'local-test-key',model:'deepseek-flash',fetchImpl:async(url,options)=>{
    request={url,options};
    return {ok:true,json:async()=>({choices:[{message:{content:'  测试回答  '},finish_reason:'stop'}]})};
  }});
  assert.deepEqual(await ask('  如何使用食谱？  '),{answer:'测试回答',truncated:false});
  assert.equal(request.url,'https://api.deepseek.com/chat/completions');
  const payload=JSON.parse(request.options.body);
  assert.deepEqual(payload.messages.map(m=>m.role),['system','user']);
  assert.equal(payload.messages[1].content,'如何使用食谱？');
  assert.equal(payload.stream,false);
  assert.equal(payload.thinking.type,'disabled');
  assert.ok(request.options.signal);
  assert.equal(request.options.headers.Authorization,'Bearer local-test-key');
});
test('缺少配置与输入错误均不调用上游',async()=>{
  let count=0;const fetchImpl=async()=>{count++;throw Error('must not call')};
  const ask=createAssistantClient({apiKey:'',fetchImpl});
  await assert.rejects(ask(''),{status:400});
  await assert.rejects(ask('测'.repeat(801)),{status:400});
  await assert.rejects(ask('问题'),{status:503});
  assert.equal(count,0);
});
test('上游错误不泄露认证信息和响应正文',async()=>{
  for(const [status,expected] of [[401,503],[402,503],[403,503],[429,429],[500,502]]){
    const ask=createAssistantClient({apiKey:'private-value',fetchImpl:async()=>({ok:false,status})});
    await assert.rejects(ask('问题'),e=>e.status===expected&&!e.message.includes('private-value'));
  }
});
test('超时、断网、异常或截断回答有明确处理',async()=>{
  for(const [name,status] of [['TimeoutError',504],['AbortError',504],['TypeError',502]]){
    const ask=createAssistantClient({apiKey:'test',fetchImpl:async()=>{throw Object.assign(Error('private-payload'),{name})}});
    await assert.rejects(ask('问题'),e=>e.status===status&&!e.message.includes('private-payload'));
  }
  for(const json of [async()=>{throw Error('invalid')},async()=>({choices:[]}),async()=>({choices:[{message:{content:''}}]})]){
    await assert.rejects(createAssistantClient({apiKey:'test',fetchImpl:async()=>({ok:true,json})})('问题'),{status:502});
  }
  const answer=await createAssistantClient({apiKey:'test',fetchImpl:async()=>({ok:true,json:async()=>({choices:[{message:{content:'答'.repeat(4100)},finish_reason:'length'}]})})})('问题');
  assert.equal(answer.answer.length,4000);
  assert.equal(answer.truncated,true);
});

test('听写纠错只传候选与上下文，不允许模型写入自由文本或数字',async()=>{
  let payload,reply='{"accept":[0,1],"text":"改成999"}';
  const correct=createVoiceCorrector({apiKey:'test',fetchImpl:async(_,init)=>{
    payload=JSON.parse(init.body);
    return Response.json({choices:[{message:{content:reply}}]});
  }});
  const raw='王阿姨说不要记录雪压128/82，雪糖五点六';
  assert.equal((await correct(raw)).text,'王阿姨说不要记录血压128/82，血糖五点六');
  assert.doesNotMatch(payload.messages[1].content,/王阿姨|128|82|五点六/);
  reply='{"accept":[0]}';
  assert.equal((await correct('血鸭怎么做菜')).text,'血鸭怎么做菜');
  assert.equal((await correct('心律不齐')).text,'心律不齐');
  for(reply of ['invalid','{"accept":[-1]}','{"accept":["0"]}']){
    const fallback=await correct(raw);
    assert.equal(fallback.text,raw);assert.equal(fallback.unavailable,true);
  }
});
