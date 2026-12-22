import mysql from 'mysql2/promise';
import {AsyncLocalStorage} from 'node:async_hooks';
import fs from 'node:fs';
import path from 'node:path';
export async function createStore(root){
 const config={host:process.env.DB_HOST||'127.0.0.1',port:Number(process.env.DB_PORT||3306),user:process.env.DB_USER,password:process.env.DB_PASSWORD,database:process.env.DB_NAME,charset:'utf8mb4',decimalNumbers:true,connectionLimit:8};
 if(!config.user||!config.database||!config.password)throw Error('请在web/.env配置MySQL连接，系统不使用本地库或演示回退');
 if(!/^[a-zA-Z0-9_]+$/.test(config.database))throw Error('数据库名只能包含字母数字下划线');
 if(process.env.DB_SSL_CA)config.ssl={ca:fs.readFileSync(process.env.DB_SSL_CA)};
 const pool=mysql.createPool(config),scope=new AsyncLocalStorage();
 try{for(const statement of fs.readFileSync(path.join(root,'database/mysql.sql'),'utf8').split(';').map(s=>s.trim()).filter(Boolean))await pool.query(statement)}catch(e){await pool.end();throw e}
 async function all(query,...args){try{const [rows]=await (scope.getStore()||pool).query(query,args);return rows}catch(e){if(e.code==='ER_DUP_ENTRY')throw Object.assign(Error('数据已存在，请刷新重试'),{status:409});throw e}}
 async function one(query,...args){return (await all(query,...args))[0]}
 const run=all;
 async function transaction(fn){
  const c=scope.getStore(),key=config.database+'_write';
  const [locks]=await c.query('SELECT GET_LOCK(?,10) acquired',[key]);
  if(locks[0].acquired!==1)throw Object.assign(Error('数据库繁忙，请稍后重试'),{status:409});
  try{await c.beginTransaction();try{const value=await fn();await c.commit();return value}catch(e){await c.rollback();throw e}}
  finally{await c.query('SELECT RELEASE_LOCK(?)',[key])}
 }
 async function request(fn){const c=await pool.getConnection();try{return await scope.run(c,fn)}finally{c.release()}}
 return {all,one,run,transaction,request,close:()=>pool.end()};
}
