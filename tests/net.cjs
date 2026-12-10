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

// a phone file name never becomes a library title (app.js prettyName/prettyRaw)
(()=>{
 const as=fs.readFileSync('app.js','utf8');
 const code=as.slice(as.indexOf('function looksLikeFileId'),as.indexOf('function prettyT'));
 const c3={Date};vm.createContext(c3);vm.runInContext(code,c3);
 assert.equal(c3.looksLikeFileId('bf6f8127-7921-49b2-90c4-0022485f3a11'),true);
 assert.equal(c3.looksLikeFileId('VID_20261210_213045.mp4'),true);
 assert.equal(c3.looksLikeFileId('اجتماع الفريق'),false);
 assert.equal(c3.prettyName('bf6f8127-7921-49b2-90c4-0022485f3a11.mp4','video'),'فيديو '+new Date().getDate()+'/'+(new Date().getMonth()+1));
 assert.equal(c3.prettyName('ترانيم.mp4','audio'),'ترانيم');
 const ts=new Date(2026,11,10,21,30).getTime();
 assert.equal(c3.prettyRaw({t:'bf6f8127-7921-49b2-90c4-0022485f3a11',k:'video',ts}),'فيديو 10/12');
 assert.equal(c3.prettyRaw({t:'كورال',k:'video',ts}),'كورال');
 assert.ok(fs.readFileSync('app.js','utf8').includes('${prettyT(l)}'));
 console.log('file name titles: passed');
})();

// the stored title is escaped once by libRow; the label must not escape it again
(()=>{
 const as=fs.readFileSync('app.js','utf8');
 const grab=n=>{const i=as.indexOf('function '+n+'(');if(i<0)throw new Error('missing '+n);let d=0;for(let k=as.indexOf('{',i);k<as.length;k++){if(as[k]==='{')d++;else if(as[k]==='}'){d--;if(!d)return as.slice(i,k+1)}}throw new Error('unbalanced '+n)};
 const code=['esc','unesc','looksLikeFileId','prettyName','prettyRaw','prettyT'].map(grab).join('\n');
 const c4={Date};vm.createContext(c4);vm.runInContext(code,c4);
 const stored='كورال & ترانيم "العيد"';
 const l={t:c4.esc(stored),k:'audio',ts:0};
 assert.equal(c4.prettyT(l),c4.esc(stored));
 assert.equal(c4.prettyT(l).includes('&amp;amp;'),false);
 assert.equal(c4.prettyT(l).includes('&amp;quot;'),false);
 assert.equal(c4.unesc(c4.prettyRaw(l)),stored);
 const ts=new Date(2026,11,10,21,30).getTime();
 assert.equal(c4.prettyT({t:c4.esc('bf6f8127-7921-49b2-90c4-0022485f3a11'),k:'video',ts}),'فيديو 10/12');
 assert.ok(fs.readFileSync('dash.js','utf8').includes("textContent=unesc(prettyRaw(l))"));
 assert.ok(fs.readFileSync('dash.js','utf8').includes("a.download=unesc(prettyRaw(l))"));
 console.log('title escaped once: passed');
})();
