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

// the player gets a 720p Cloudinary copy, not the original upload (cloud.js playUrl)
(()=>{
 const cs=fs.readFileSync('cloud.js','utf8');
 const code=cs.slice(cs.indexOf('function playUrl'),cs.indexOf('function postRow'));
 const c2={};vm.createContext(c2);vm.runInContext(code,c2);
 const orig='https://res.cloudinary.com/btzuhvgh/video/upload/v1700000000/scouts/clip.mp4';
 assert.equal(c2.playUrl(orig),'https://res.cloudinary.com/btzuhvgh/video/upload/w_720,q_auto:eco,f_mp4,vc_h264/v1700000000/scouts/clip.mp4');
 const done='https://res.cloudinary.com/btzuhvgh/video/upload/w_720,q_auto:eco/v1/clip.mp4';
 assert.equal(c2.playUrl(done),done);
 assert.equal(c2.playUrl('https://example.test/clip.mp4'),'https://example.test/clip.mp4');
 assert.equal(c2.playUrl(''),'');
 assert.equal(c2.playUrl('https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg'),'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg');
 assert.ok(fs.readFileSync('app.js','utf8').includes('src="${playUrl(m.src)}"'));
 assert.ok(fs.readFileSync('dash.js','utf8').includes("l.k==='video'?playUrl(l.url)"));
 console.log('video play url: passed');
})();
