const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict');
const s=fs.readFileSync('app.js','utf8');const code=s.slice(s.indexOf('function validReachability'),s.indexOf('window.addEventListener(\'offline\''));
const c={URL,AbortController,Date,netProbing:false,netState:'on',netNote:k=>{c.notes.push(k);c.netState=k},notes:[],location:{pathname:'/'},setTimeout:()=>0,clearTimeout:()=>{},fetch:async()=>({status:200,redirected:false,json:async()=>({id:'./',name:'كشافة مارمينا وأبي سيفين'})})};
vm.createContext(c);vm.runInContext(code,c);
(async()=>{
 assert.equal(c.validReachability({id:'./',name:'كشافة مارمينا وأبي سيفين'}),true);
 assert.equal(c.validReachability({name:'login portal'}),false);
 await c.netSync();assert.deepEqual(c.notes,['on']);
 c.notes=[];c.fetch=async()=>({status:404,redirected:false,json:async()=>({})});
 // debounce timer resolves immediately for deterministic tests
 c.setTimeout=f=>{f();return 0};await c.netSync();assert.equal(c.notes.at(-1),'off');
 c.fetch=async()=>({status:200,redirected:false,json:async()=>({name:'portal'})});assert.equal(await c.netProbe(),false);
 c.fetch=async()=>({status:200,redirected:true,json:async()=>({id:'./',name:'كشافة مارمينا وأبي سيفين'})});assert.equal(await c.netProbe(),false);
 console.log('reachability classification: passed');
})().catch(e=>{console.error(e);process.exitCode=1});
