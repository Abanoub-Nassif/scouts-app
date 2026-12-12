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

// the player gets a 720p Cloudinary copy with every side a multiple of 16, not the original
(()=>{
 const cs=fs.readFileSync('cloud.js','utf8');
 const code=cs.slice(cs.indexOf('function v16'),cs.indexOf('function postRow'));
 const c2={};vm.createContext(c2);vm.runInContext(code,c2);
 const orig='https://res.cloudinary.com/btzuhvgh/video/upload/v1700000000/scouts/clip.mp4';
 const T=',q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4';
 assert.equal(c2.playUrl(orig),'https://res.cloudinary.com/btzuhvgh/video/upload/w_720'+T+'/v1700000000/scouts/clip.mp4');
 /* both sides rounded to 16: 1080 is not, which is what paints a green pad on some decoders */
 const d1=c2.v720Dims(1080,1920);assert.equal(d1.w,720);assert.equal(d1.h,1280);
 const d2=c2.v720Dims(1920,1080);assert.equal(d2.w,1280);assert.equal(d2.h,720);
 const d3=c2.v720Dims(1000,1000);assert.equal(d3.w,720);assert.equal(d3.h,720);
 /* a 4:5 clip keeps its shape and every side is a multiple of 16 */
 const d4=c2.v720Dims(1080,1350);assert.equal(d4.w%16,0);assert.equal(d4.h%16,0);assert.equal(d4.w,720);
 assert.equal(c2.v720Dims(0,0),null);
 /* a fresh upload was measured as drawn: the whole box is asked for */
 assert.equal(c2.playUrl(orig,{w:720,h:1280},true),'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720,h_1280'+T+'/v1700000000/scouts/clip.mp4');
 /* a stored document may carry a size from before its rotation: width only */
 assert.equal(c2.playUrl(orig,{w:720,h:1280}),'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720'+T+'/v1700000000/scouts/clip.mp4');
 /* the stored 720 copy wins over building one on the fly */
 assert.equal(c2.itemPlayUrl({url:orig,url720:'https://res.cloudinary.com/btzuhvgh/video/upload/x/a.mp4'}),'https://res.cloudinary.com/btzuhvgh/video/upload/x/a.mp4');
 assert.equal(c2.itemPlayUrl({url:orig,w:1080,h:1920}),'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720'+T+'/v1700000000/scouts/clip.mp4');
 /* dims left over from an upload that reported them before the rotation are still harmless */
 assert.equal(c2.itemPlayUrl({url:orig,w:1920,h:1080}),'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_1280'+T+'/v1700000000/scouts/clip.mp4');
 const done='https://res.cloudinary.com/btzuhvgh/video/upload/w_720,q_auto:eco/v1/clip.mp4';
 assert.equal(c2.playUrl(done),done);
 assert.equal(c2.playUrl('https://example.test/clip.mp4'),'https://example.test/clip.mp4');
 assert.equal(c2.playUrl(''),'');
 assert.equal(c2.playUrl('https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg'),'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg');
 /* a sound file keeps its own extension: through the video branch it became voice.m4a.mp4, a
    public id Cloudinary does not have, and every recording on the site went 404 */
 const m4a='https://res.cloudinary.com/btzuhvgh/video/upload/v1700000000/scouts/voice.m4a';
 assert.equal(c2.itemPlayUrl({url:m4a}),m4a);
 assert.equal(c2.cleanUrl(m4a),m4a);
 assert.ok(!c2.itemPlayUrl({url:m4a}).includes('.m4a.mp4'));
 /* a clip the plan cannot transform is handed over as uploaded, with no rewrite at all */
 const big='https://res.cloudinary.com/btzuhvgh/video/upload/v1700000000/scouts/big.mov';
 assert.equal(c2.itemPlayUrl({url:big,no720:1}),big);
 /* the guard reads the path, so a query does not slip a recording past it */
 const m4aq=m4a+'?_a=BAM';
 assert.equal(c2.itemPlayUrl({url:m4aq}),m4aq);
 assert.equal(c2.playUrl(m4aq),m4aq);
 /* what an upload stores is already the shape the player asks for, so one key is warmed and read */
 assert.ok(c2.cleanUrl(c2.playUrl(big,{w:720,h:1280},true)).endsWith('.mp4'));
 /* a stored copy built at Main 3.1 is raised to 4.0 on its way to the player */
 assert.equal(c2.cleanUrl('https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720,q_auto:eco,vc_h264:main:3.1,ac_aac,f_mp4/v1/a.mov'),'https://res.cloudinary.com/btzuhvgh/video/upload/c_scale,w_720,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4/v1/a.mp4');
 assert.ok(fs.readFileSync('app.js','utf8').includes('src="${itemPlayUrl(m)}"'));
 assert.ok(fs.readFileSync('dash.js','utf8').includes("l.k==='video'?itemPlayUrl(l)"));
 console.log('video play url: passed');
})();

// the poster is an image, not the clip: the whole transformation is replaced, and the reader
// builds the frame from the 720 copy instead of trusting a stored field
(()=>{
 const cs=fs.readFileSync('cloud.js','utf8');
 const as=fs.readFileSync('app.js','utf8');
 const code=cs.slice(cs.indexOf('function v16'),cs.indexOf('function postRow'))
   +'\n'+as.slice(as.indexOf('function mediaPosterOf'),as.indexOf('function pMedia'));
 const c3={};vm.createContext(c3);vm.runInContext(code,c3);
 const H='https://res.cloudinary.com/btzuhvgh/video/upload';
 const T='c_scale,w_720,h_1280,q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4';
 const orig=H+'/v1700000000/scouts/clip.mp4';
 const want=H+'/so_0.5,w_720,q_auto,f_jpg/v1700000000/scouts/clip.jpg';
 /* Cloudinary follows the f_ before the extension, so an f_mp4 left in the chain came back as video */
 assert.equal(c3.posterFrom720(H+'/'+T+'/v1700000000/scouts/clip.mp4'),want);
 assert.equal(c3.posterFrom720(orig),want);
 assert.equal(c3.mediaPosterOf({src:orig,url720:H+'/'+T+'/v1700000000/scouts/clip.mp4',poster:H+'/so_0.5,w_720,q_auto/'+T+'/v1700000000/scouts/clip.jpg'}),want);
 assert.equal(c3.mediaPosterOf({src:orig,poster:'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg'}),'https://res.cloudinary.com/btzuhvgh/image/upload/v1/p.jpg');
 assert.equal(c3.mediaPosterOf({src:'https://example.test/clip.mp4'}),'');
 /* the saved file is only an mp4 when it came through the f_mp4 copy */
 assert.ok(fs.readFileSync('dash.js','utf8').includes("l.k==='video'&&l.url.indexOf('f_mp4')>-1"));
 console.log('video poster: passed');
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
 /* Bebo: the title is the name he typed and only that, so a file id shows nothing */
 assert.equal(c3.prettyRaw({t:'bf6f8127-7921-49b2-90c4-0022485f3a11',k:'video',ts}),'');
 assert.equal(c3.prettyRaw({t:'',k:'video',ts}),'');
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
 /* a stored file id is not a title: nothing shows */
 assert.equal(c4.prettyT({t:c4.esc('bf6f8127-7921-49b2-90c4-0022485f3a11'),k:'video',ts}),'');
 assert.ok(fs.readFileSync('dash.js','utf8').includes("textContent=unesc(prettyRaw(l))"));
 assert.ok(fs.readFileSync('dash.js','utf8').includes("a.download=unesc(prettyRaw(l))"));
 console.log('title escaped once: passed');
})();
