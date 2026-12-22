import {test} from 'node:test'
import assert from 'node:assert/strict'
import {pathToFileURL} from 'node:url'
import path from 'node:path'
const {measurementValues:v,recordQuery:q,describeMeasurement:describe}=await import(pathToFileURL(path.resolve('server/assistant-data.mjs')))
const invalid=f=>assert.throws(f,e=>e.status===400)
test('W01 invalid root',()=>{for(const x of [null,'x',[]])invalid(()=>v(x))})
test('W02 empty measurements',()=>invalid(()=>v({})))
test('W03 type and finite',()=>{for(const x of ['60',NaN,Infinity])invalid(()=>v({heart:x}))})
test('W04 lower and upper bounds',()=>{for(const x of [29,221])invalid(()=>v({heart:x}));for(const x of [30,220])assert.equal(v({heart:x})[0],x)})
test('W05 precision',()=>{invalid(()=>v({heart:60.5}));invalid(()=>v({temp:36.51}));assert.equal(v({temp:36.5})[4],36.5)})
test('W06 missing pressure side',()=>{invalid(()=>v({systolic:128}));invalid(()=>v({diastolic:82}))})
test('W07 pressure ordering',()=>{invalid(()=>v({systolic:82,diastolic:82}));invalid(()=>v({systolic:75,diastolic:82}));assert.deepEqual(v({systolic:128,diastolic:82}).slice(1,3),[128,82])})
test('W08 format all and partial',()=>{assert.equal(describe({heart:72,systolic:128,diastolic:82,oxygen:98,temp:36.5,glucose:5.6}).split('，').length,5);assert.equal(describe({heart:72}),'心率 72 次/分');assert.match(describe({temp:37}),/37/)})
test('W09 metric and defaults',()=>{invalid(()=>q({metric:'other'}));assert.deepEqual(q({}),{clause:'1=1',from:'',to:'',limit:10})})
test('W10 date validation',()=>{for(const d of ['2026/01/01','2026-02-29','2026-14-01',1])invalid(()=>q({from:d}));assert.equal(q({from:'2024-02-29'}).from,'2024-02-29')})
test('W11 date order',()=>{invalid(()=>q({from:'2026-01-02',to:'2026-01-01'}));assert.equal(q({from:'2026-01-02',to:'2026-01-02'}).to,'2026-01-02')})
test('W12 limits',()=>{for(const x of [0,31,1.5])invalid(()=>q({limit:x}));for(const x of [1,30])assert.equal(q({metric:'heart',limit:x}).limit,x)})
test('W13 reject non-string date filters',()=>{
 for(const value of [false,0]){
  invalid(()=>q({from:value}))
  invalid(()=>q({to:value}))
 }
 assert.equal(q({from:''}).from,'')
})
