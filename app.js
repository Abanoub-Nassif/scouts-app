/* ---- safety helpers: all stored text is HTML-escaped once, when a row is built ---- */
function esc(s){return String(s==null?'':s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;').replace(/'/g,'&#39;')}
/* A phone file name is not a title: UUIDs, camera names, hashes, anything with an extension.
   Those used to reach the library as the item's title because the upload form filled itself
   from the picked file's name. */
function looksLikeFileId(s){
  const v=String(s==null?'':s).trim();
  if(!v||/\s/.test(v))return false;
  if(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(v))return true;
  if(/\.(mp4|mov|m4v|3gp|webm|mkv|m4a|mp3|aac|wav|ogg|pdf|jpe?g|png|heic)$/i.test(v))return true;
  if(/^(IMG|VID|PXL|AUD|SCREEN|REC)[-_ ]?\d/i.test(v))return true;
  if(v.length>=18&&/^[0-9a-f][0-9a-f\-_]+$/i.test(v))return true;
  return false;
}
/* the name to put in the form when a file is picked: never the raw file name */
function prettyName(raw,kind){
  const base=String(raw==null?'':raw).replace(/\.[^.]+$/,'');
  if(base&&!looksLikeFileId(base))return base;
  const d=new Date();
  return (kind==='audio'?'تسجيل':kind==='video'?'فيديو':'ملف')+' '+d.getDate()+'/'+(d.getMonth()+1);
}
/* what an item shows as its name: the stored title when a human wrote one, otherwise nothing.
   Bebo: a file's title is the name he typed and only that, no date and no "فيديو 10/12". */
function prettyRaw(l){
  const t=String((l&&l.t)||'').trim();
  return (t&&!looksLikeFileId(t))?t:'';
}
/* libRow already escaped the stored title: escaping again would show &amp;amp; */
function prettyT(l){return prettyRaw(l)}
/* an item whose stored title is a file id shows the name of its kind instead of a blank line */
function kindName(l){const k=String((l&&l.k)||'');return k==='video'?'فيديو':(k==='audio'?'صوت':'ملف')}
function unesc(s){return String(s==null?'':s).replace(/&#39;/g,"'").replace(/&quot;/g,'"').replace(/&gt;/g,'>').replace(/&lt;/g,'<').replace(/&amp;/g,'&')}
function safeUrl(u){u=String(u||'');return /^(https:\/\/res\.cloudinary\.com\/[A-Za-z0-9_\-\/.%~]+|blob:https:\/\/[A-Za-z0-9_.\-:]+\/[A-Za-z0-9\-]+)$/.test(u)?u:''}
function safePhoto(u){u=String(u||'');return /^data:image\/(png|jpeg|webp);base64,[A-Za-z0-9+\/=]+$/.test(u)?u:safeUrl(u)}
function safeTok(t){t=String(t||'');return /^[A-Za-z0-9]{24}(?:[A-Za-z0-9]{2})?$/.test(t)?t:''}
/* shared app logic (moved out of index.html) */
/* asset root: works from / and from /dash/ alike */
const ASSET=(function(){try{const s=document.currentScript&&document.currentScript.src;if(s)return s.replace(/app\.js(\?.*)?$/,'');}catch(e){}return location.pathname.indexOf('/dash/')>-1?'../':'./'})();
const LOGO=ASSET+'assets/icons/logo-tile-256.webp';document.querySelectorAll('img[data-l]').forEach(i=>i.src=LOGO);/* the membership card shows the plain emblem, no tile */document.querySelectorAll('.id-card .hd img[data-l]').forEach(i=>i.src=ASSET+'assets/icons/logo-emblem-768.webp');
const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)];
function B(sel,ev,fn){const e=$(sel);if(e)e.addEventListener(ev,fn)}
const S=sel=>$(sel)||document.createElement('span'); /* detached stand-in so a missing node never throws */
var HP_PLAY='<svg viewBox="0 0 24 24" fill="currentColor" stroke="currentColor" stroke-width="2.2" stroke-linejoin="round"><path d="M7 4.5l12 7.5-12 7.5z"/></svg>',HP_PAUSE='<svg viewBox="0 0 24 24" fill="currentColor"><rect x="6" y="4.5" width="4" height="15" rx="1.4"/><rect x="14" y="4.5" width="4" height="15" rx="1.4"/></svg>';
const SNAME={all:'للكل',a:'أشبال',k:'كشافة',m:'متقدم'};
function skey(s){s=String(s||'');if(s.indexOf('كل')>-1)return'all';if(s.indexOf('أشبال')>-1)return'a';if(s.indexOf('متقدم')>-1)return'm';return'k'}
const POSTIMG='data:image/svg+xml;utf8,'+encodeURIComponent("<svg xmlns='http://www.w3.org/2000/svg' width='640' height='360' viewBox='0 0 640 360'><defs><linearGradient id='g' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#8fbdea'/><stop offset='.55' stop-color='#bcd8f2'/><stop offset='.56' stop-color='#33648c'/><stop offset='1' stop-color='#22486b'/></linearGradient></defs><rect width='640' height='360' fill='url(#g)'/><circle cx='516' cy='72' r='34' fill='#ffe9b0'/><path d='M0 202 Q160 186 320 202 T640 202 V360 H0 Z' fill='#2d5f8a' opacity='.55'/><path d='M320 118 v112' stroke='#3a2f16' stroke-width='6'/><path d='M333 130 L333 226 L248 226 Z' fill='#fffdf8'/><path d='M309 140 L309 226 L386 226 Z' fill='#c9a24a'/><path d='M238 234 q82 26 164 0 l-14 24 q-68 20 -136 0 Z' fill='#4a3d99'/><text x='320' y='332' font-family='sans-serif' font-size='26' fill='#eaf2fb' text-anchor='middle'>رحلة الشراع يوم الجمعة</text></svg>");
const NEWS=[]; /* live from Firestore */
const SAMPLE={pdf:{t:'application/pdf',e:'pdf',d:''},video:{t:'video/mp4',e:'mp4',d:''},audio:{t:'audio/mpeg',e:'mp3',d:''},image:{t:'image/png',e:'png',d:''}};
let UID=100;const uid=p=>p+(++UID);
const LIB=[]; /* live from Firestore */
const ICONS={
 sail:'<path d="M12 3v14M12 3l7 12H12M4 19h16l-2 2H6z"/>',
 compass:'<circle cx="12" cy="12" r="9"/><path d="M15 9l-2 6-4 0 2-6z"/>',
 star:'<path d="M12 3l2.7 5.6 6.3.9-4.5 4.4 1 6.1-5.5-2.9-5.5 2.9 1-6.1L3 9.5l6.3-.9z"/>',
 book:'<path d="M5 4h12a2 2 0 012 2v14H7a2 2 0 01-2-2z"/><path d="M9 8h6"/>',
 audio:'<path d="M9 18V6l10-2v11"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="15" r="2.5"/>'};
function icon(n){return `<svg class="i" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${ICONS[n]||ICONS.book}</svg>`}
function site(){return location.href.split('#')[0].split('?')[0]}
function enc(m){return ''} /* identity never travels in a link; cloud.js supplies the token link */
function dec(t){try{const k=t.indexOf('SCOUTS1.');if(k<0)return null;const o=JSON.parse(decodeURIComponent(escape(atob(t.slice(k+8).trim()))));return o&&o.n?o:null}catch(e){return null}}
function qrSVG(m){const data=enc(m);if(!data)return '<div class="meta" style="padding:26px 8px;text-align:center;line-height:1.7">الكارت مش جاهز<br><small>مفيش توكن للعضو ده لسه</small></div>';const q=qrcode(0,'M');q.addData(data);q.make();const n=q.getModuleCount();let r='';for(let y=0;y<n;y++)for(let x=0;x<n;x++)if(q.isDark(y,x))r+=`<rect x="${x+2}" y="${y+2}" width="1" height="1" fill="#14274a"/>`;const z=n+4;return `<svg width="200" height="200" viewBox="0 0 ${z} ${z}" shape-rendering="crispEdges"><rect width="${z}" height="${z}" fill="#fff"/>${r}</svg>`}
const ROUTES=['login','qr','name','home','news','library','profile','dash','view','read','post'];let READ=null,POST=null;
let authed=false;const PUB=['login','qr','name'];
function cur(){return ROUTES.find(r=>{const e=$('#pg-'+r);return !!(e&&e.classList.contains('show'))})||'login'}
function stopMedia(){try{viewTok++}catch(e){}
 $$('audio,video').forEach(m=>{try{if(!m.paused)m.pause()}catch(e){}});
 const v=$('#v-el');if(v){try{v.pause();v.removeAttribute('src');v.load()}catch(e){}}
 if(viewUrl){try{URL.revokeObjectURL(viewUrl)}catch(e){}viewUrl=null}}
const SCROLL={};
function go(r,push=true){const prevR=(typeof cur==='function')?cur():'';if(prevR&&prevR!==r)SCROLL[prevR]=window.scrollY;if(location.pathname.indexOf('/dash/')>-1&&r!=='dash'&&!$('#pg-'+r)){location.href=ASSET+'index.html#'+(ROUTES.includes(r)?r:'home');return r}if(r==='dash'&&!$('#pg-dash')){location.href='dash/';return 'dash'}stopMedia();try{if(r!=='read')readerStop()}catch(e){}if(!ROUTES.includes(r))r='login';if(!authed&&!PUB.includes(r))r='login';
 const PG=$('#pg-'+r);if(!PG)return r
 $$('.page').forEach(p=>p.classList.remove('show'));PG.classList.add('show');
 const h='#'+r+(r==='view'&&VIEW?'='+VIEW.id:(r==='read'&&READ?'='+READ.id:(r==='post'&&POST?'='+POST.id:'')));
 if(location.hash!==h){if(push){const d=((history.state&&history.state.d)||0)+1;history.pushState({d},'',h)}else history.replaceState(history.state||{d:0},'',h)}
 window.scrollTo(0,(r==='home'||r==='news'||r==='library')?(SCROLL[r]||0):0);if(r==='qr')startScan();else stopScan();renderTabs();try{if(r==='library'&&typeof pdfCovers==='function')pdfCovers()}catch(e){}return r}
function back(){const d=history.state&&history.state.d;if(d>0)history.back();else go(authed?'home':'login',false)}
function applyHash(){if(location.pathname.indexOf('/dash/')>-1)return;let h=(location.hash||'').replace('#','');let id=null;if(!authed&&h&&h!=='login'){try{sessionStorage.setItem('scouts-want',h)}catch(e){}}if(h.indexOf('view=')===0){id=h.slice(5);h='view'}else if(h.indexOf('read=')===0){id=h.slice(5);h='read'}else if(h.indexOf('post=')===0){id=h.slice(5);h='post'}
 if(!ROUTES.includes(h))h=authed?'home':'login';
 if(h==='view'){VIEW=LIB.find(x=>x.id===id)||null;if(!VIEW)h='library'}
 if(h==='read'){READ=LIB.find(x=>x.id===id&&x.k==='pdf')||null;if(!READ)h='library'}
 if(h==='post'){POST=NEWS.find(x=>x.id===id)||null;if(!POST)h='news'}
 if(h==='dash'&&!(me&&(['stage','super','owner'].includes(me.r))))h='profile';
 if(authed&&PUB.includes(h))h='home';
 go(h,false);if(h==='view')renderView();if(h==='read')renderReader();if(h==='post')renderPost()}
window.addEventListener('popstate',()=>{if(window.__ivBack){window.__ivBack=false;return}const iv=document.getElementById('imgv');if(iv&&!iv.hidden&&iv.classList.contains('show')){ivClose(true);return}const om=document.querySelector('.modal.show');if(om){const st=history.state;if(!st||st.m!==om.id){closeM(om.id,true);return}}applyHash()});
document.addEventListener('click',e=>{const g=e.target.closest('[data-go]');if(g){go(g.dataset.go);return}const b=e.target.closest('[data-back]');if(b)back()});
const TABS=[['home','الرئيسية','<path d="M3 11l9-8 9 8M5 10v10h14V10"/>'],['news','الأخبار','<path d="M4 5h14v14H6a2 2 0 01-2-2zM8 9h6M8 13h6"/>'],['library','المكتبة','<path d="M4 5h5v15H4zM11 5h5v15h-5zM18 6l3 1-4 13-3-1"/>'],['profile','حسابي','<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 4-6 8-6s8 2 8 6"/>']];
let lastTabIdx;
function renderTabs(){if(!document.querySelector('.tabbar'))return;const vis=document.querySelector('.page.show .tabbar');$$('.tabbar').forEach(tb=>{const act=tb.dataset.tabs;tb.innerHTML='<span class="tab-ind"></span>'+TABS.map(([k,t,ic])=>`<div class="${k===act?'on':''}" data-go="${k}"><i><svg class="i" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${ic}</svg></i>${t}</div>`).join('');const ind=tb.querySelector('.tab-ind'),ni=TABS.findIndex(x=>x[0]===act);if(ni<0)return;if(tb===vis){if(lastTabIdx!==undefined&&lastTabIdx!==ni){ind.style.transition='none';ind.style.setProperty('--i',lastTabIdx);void ind.offsetWidth;ind.style.transition='';ind.style.setProperty('--i',ni)}else ind.style.setProperty('--i',ni);lastTabIdx=ni}else ind.style.setProperty('--i',ni)})}
NEWS.forEach((n,i)=>{n.id='n'+(i+1);if(i<2)n.pin=1;if(n.vid)n.media=[{k:'video',src:'data:'+SAMPLE.video.t+';base64,'+SAMPLE.video.d}]});
/* ===== post detail, video cards, image viewer ===== */
/* the poster is built from the 720 copy, never trusted from the stored field: an older save
   left the f_mp4 transformation in the URL and Cloudinary answered with the video itself */
function mediaPosterOf(m){
 if(!m)return '';
 const st=typeof m.poster==='string'?m.poster:'';
 if(st&&st.indexOf('/video/upload/')<0&&!/\.(mp4|mov|webm|m4v|3gp)(\?.*)?$/i.test(st))return st;
 /* a library doc can carry a number or an object here, and itemPlayUrl calls indexOf on it */
 const o={url:String(m.url==null?'':m.url),url720:String(m.url720==null?'':m.url720),src:String(m.src==null?'':m.src),no720:!!m.no720};
 let s='';try{s=String(itemPlayUrl(o)||o.src||'')}catch(e){s=o.src}
 if(!/res\.cloudinary\.com\/.+\/video\/upload\//.test(s))return '';
 return s.replace(/\/video\/upload\/(?:[a-z]+[_,][^\/]*\/)?/,'/video/upload/so_0.5,w_720,q_auto,f_jpg/').replace(/\.(mp4|mov|webm|m4v|3gp)(\?.*)?$/i,'.jpg');
}
function pMedia(n){if(!n.media||!n.media.length)return '';
 const ims=[],vids=[];n.media.forEach((m,i)=>{(m.k==='video'?vids:ims).push([m,i])});
 let h='';
 if(ims.length){const c=Math.min(ims.length,5);h+=`<div class="p-media pm${c}" data-pm="${c}">`+ims.slice(0,5).map(([m,i],k)=>`<img src="${m.thumb||m.src}" alt="" loading="lazy" decoding="async" data-img="${n.id}:${i}">`+(k===4&&ims.length>5?`<span class="pm-more">+${ims.length-5}</span>`:'')).join('')+`</div>`}
 vids.forEach(([m,i])=>{const p=mediaPosterOf(m);h+=`<div class="vcard${p?'':' nov'}" data-vplay="${n.id}:${i}" role="button" aria-label="فيديو"${p?` style="background-image:url(${p})"`:''}><span class="vpl">${PLAYSVG}</span><span class="vtag">فيديو</span></div>`});
 return h}
/* shape-based layout (Facebook-like): classify by first photo / pair, once images have loaded */
function pmShape(im){const r=im.naturalWidth/(im.naturalHeight||1);return r>1.15?'w':(r<.87?'t':'s')}
function pmFit(box){const ims=[...box.querySelectorAll('img')];if(!ims.length||ims.some(i=>!i.naturalWidth))return;
 const c=+box.dataset.pm,sh=ims.map(pmShape);let cls='';
 if(c===1){const r=Math.max(.8,Math.min(2,ims[0].naturalWidth/ims[0].naturalHeight));box.style.setProperty('--ar',r)}
 else if(c===2)cls=sh[0]==='w'&&sh[1]==='w'?'stack':'side';
 else if(c===3||c===4)cls=sh[0]==='w'?'wtop':'';
 box.dataset.lay=cls}
document.addEventListener('load',e=>{const t=e.target;if(t&&t.tagName==='IMG'&&t.parentNode&&t.parentNode.classList&&t.parentNode.classList.contains('p-media'))pmFit(t.parentNode)},true);
function openPost(id,autoplay){POST=NEWS.find(x=>x.id===id)||null;if(!POST)return;go('post');renderPost();if(autoplay){const v=$('#post-body video');if(v){try{v.play()}catch(e){}}}}
function renderPost(){const n=POST;if(!n)return;const el=$('#post-body');if(!el)return;
 const tt=$('#post-title');if(tt)tt.textContent=n.t||'منشور';
 el.innerHTML=`<div class="p-head">${avMarkup(n.by,authorPhoto(n),'avatar pav')}<div class="p-who"><b>${n.by||'قادة المجموعة'}</b><small>${n.w||''}${n.adm?' · <span class="aud adm">أخبار الأدمنز</span>':(n.s&&SNAME[n.s]?' · <span class="aud">'+SNAME[n.s]+'</span>':'')}</small></div></div>`
  +(n.body?`<div class="pf-text">${n.body}</div>`:'')
  +(()=>{const ms=n.media||[],ims=ms.map((m,i)=>[m,i]).filter(x=>x[0].k!=='video');let h='';if(ims.length){h+=`<div class="pst">`+ims.map(([m,i],k)=>`<figure><img src="${m.src}" alt="" decoding="async" data-img="${n.id}:${i}">`+(ims.length>1?`<span class="pst-n">${k+1} / ${ims.length}</span>`:'')+`</figure>`).join('')+`</div>`}
   ms.forEach(m=>{if(m.k==='video')h+=`<video class="pf-v" src="${itemPlayUrl(m)}" controls playsinline preload="metadata"${mediaPosterOf(m)?` poster="${mediaPosterOf(m)}"`:''}></video>`});return h})();}
/* image viewer: zoom, pan, download */
let ivM=null,ivS=1,ivX=0,ivY=0,ivMin=1,ivOpen=1;
const IV_MAX=4;
function ivApply(){const im=$('#imgv-img');if(!im)return;im.style.transform=`translate(${ivX}px,${ivY}px) scale(${ivS})`;const z=$('#imgv-z');if(z)z.textContent=Math.round(ivS*100)+'%'}
/* 1 = the picture at the width of the screen (a small one keeps its own size);
   the smallest scale is the whole picture inside the frame, the largest is 4x */
function ivFit(){
 const im=$('#imgv-img'),st=$('#imgv-stage');if(!im||!st)return;
 const bw=st.clientWidth||1,bh=st.clientHeight||1,w=im.offsetWidth||0,h=im.offsetHeight||0;
 ivMin=w&&h?Math.min(1,bw/w,bh/h):1;
 ivOpen=Math.max(ivMin,Math.min(IV_MAX,1));
 ivS=Math.max(ivMin,Math.min(IV_MAX,ivS||1));
 if(ivS<=ivMin+.002){ivX=0;ivY=0}
 ivApply();
}
function ivSet(s){ivS=Math.max(ivMin,Math.min(IV_MAX,s));if(ivS<=ivMin+.002){ivX=0;ivY=0}ivApply()}
function ivZoom(k){ivSet(ivS*k)}
/* a picture bigger than the frame can be dragged; one that fits stays put so a tap closes it */
function ivBig(){const im=$('#imgv-img'),st=$('#imgv-stage');if(!im||!st)return false;return (im.offsetWidth||0)*ivS>st.clientWidth+1||(im.offsetHeight||0)*ivS>st.clientHeight+1}
function openImg(postId,idx){const n=NEWS.find(x=>x.id===postId);if(!n)return;const m=(n.media||[])[idx];if(!m||m.k==='video')return;
 ivM={src:m.src,name:(n.t?String(n.t).slice(0,28):'صورة')+'-'+(idx+1)+'.jpg'};ivS=1;ivX=0;ivY=0;ivMin=1;
 const v=$('#imgv');if(!v)return;v.hidden=false;v.classList.add('show');
 const im=$('#imgv-img');im.onload=()=>ivFit();im.src=m.src;if(im.complete&&im.naturalWidth)ivFit();else ivApply();
 try{history.pushState({...(history.state||{}),iv:1},'',location.hash)}catch(e){}}
function ivClose(fromPop){const v=$('#imgv');if(!v||v.hidden)return;v.classList.remove('show');v.hidden=true;const im=$('#imgv-img');if(im)im.src='';ivM=null;
 if(!fromPop){try{if(history.state&&history.state.iv){window.__ivBack=true;history.back()}}catch(e){}}}
async function imgSave(){if(!ivM)return;const src=ivM.src,name=ivM.name;
 try{const r=await fetch(src,{cache:'no-store'});if(!r.ok)throw new Error('http');const b=await r.blob();
  if(!/^image\//.test(b.type||'')||b.size<600)throw new Error('notimage');
  saveF(new File([b],name,{type:b.type||'image/jpeg'}));toast('اتحمّلت الصورة')}catch(e){toast('مقدرتش أنزّل الصورة، جرّب تاني')}}
B('#imgv-x','click',()=>ivClose());
B('#imgv-i','click',()=>ivZoom(1.4));
B('#imgv-o','click',()=>ivZoom(1/1.4));
B('#imgv-d','click',()=>imgSave());
(function(){const st=$('#imgv-stage');if(!st)return;let pts=new Map(),d0=0,s0=1,px=0,py=0,pan=false;
 st.addEventListener('pointerdown',e=>{pts.set(e.pointerId,{x:e.clientX,y:e.clientY});if(pts.size===1){pan=true;px=e.clientX;py=e.clientY}
  else if(pts.size===2){pan=false;const a=[...pts.values()];d0=Math.hypot(a[0].x-a[1].x,a[0].y-a[1].y);s0=ivS}
  try{st.setPointerCapture(e.pointerId)}catch(x){}});
 st.addEventListener('pointermove',e=>{if(!pts.has(e.pointerId))return;pts.set(e.pointerId,{x:e.clientX,y:e.clientY});
  if(pts.size===2&&d0>0){const a=[...pts.values()],d=Math.hypot(a[0].x-a[1].x,a[0].y-a[1].y);ivSet(s0*d/d0);return}
  if(pan&&ivBig()){ivX+=e.clientX-px;ivY+=e.clientY-py;px=e.clientX;py=e.clientY;ivApply()}});
 const up=e=>{pts.delete(e.pointerId);if(pts.size<2)d0=0;if(!pts.size)pan=false};
 st.addEventListener('pointerup',up);st.addEventListener('pointercancel',up);
 st.addEventListener('dblclick',()=>ivSet(ivS>1.05?1:2));
 st.addEventListener('click',e=>{if(e.target===st&&ivS<=ivOpen+.002)ivClose()});
 st.addEventListener('wheel',e=>{if(!e.ctrlKey)return;e.preventDefault();ivZoom(e.deltaY<0?1.12:1/1.12)},{passive:false});
 window.addEventListener('resize',()=>{if(ivM)ivFit()});
})();
document.addEventListener('click',e=>{
 const im=e.target.closest('[data-img]');
 if(im){e.preventDefault();e.stopPropagation();const p=im.dataset.img.split(':');openImg(p[0],+p[1]||0);return}
 const vp=e.target.closest('[data-vplay]');
 if(vp){e.preventDefault();e.stopPropagation();openPost(vp.dataset.vplay.split(':')[0],true);return}
 const po=e.target.closest('[data-post]');
 if(po){if(e.target.closest('video,a,button,input,textarea'))return;openPost(po.dataset.post);return}
});
function newsCard(n){return `<article class="post" data-post="${n.id}" role="button"><div class="p-head">${avMarkup(n.by,authorPhoto(n),'avatar pav')}<div class="p-who"><b>${n.by||'قادة المجموعة'}</b><small>${n.w} · ${n.adm?'<span class="aud adm">أخبار الأدمنز</span>':`<span class="aud">${SNAME[n.s]}</span>`}</small></div></div>${n.t?`<h3 class="p-title">${n.t}</h3>`:''}${n.body?`<p class="p-text">${n.body}</p>`:''}${pMedia(n)}</article>`}
const KIND={pdf:'PDF',video:'فيديو',audio:'صوت'};
const PLAYSVG='<svg viewBox="0 0 24 24" stroke-width="2.2" stroke-linejoin="round"><path d="M7 4.5l12 7.5-12 7.5z"/></svg>';
function wave(){const h=[10,22,14,30,18,34,12,26,16,8,24,14];return '<div class="wv">'+h.map(x=>`<i style="height:${x}px"></i>`).join('')+'</div>'}
function cover(l){
 /* the frame Cloudinary pulls from the clip, the way the app's posterUrl does: a stored
    poster alone left every video tile on the plain gradient when none was saved */
 let post='';
 try{post=l.k==='video'?mediaPosterOf(l):(typeof l.poster==='string'?l.poster:'')}catch(e){post=''}
 let bg=post?` style="background:#000 url(${esc(post)}) center/cover"`:'';
 let inner='',xcls='';
 if(l.k==='pdf'&&l.coverURL){inner=`<div class="pp pi"><img src="${l.coverURL}" alt=""></div><span class="bd">PDF${l.pg?' · '+l.pg+' صفحة':''}</span>`}
 else if(l.k==='pdf')inner=`<div class="pp"><b></b><u></u><u></u><u></u><u></u></div><span class="bd">PDF${l.pg?' · '+l.pg+' صفحة':''}</span>`;
 else if(l.k==='video')inner=`<div class="pl">${PLAYSVG}</div><span class="bd">فيديو</span><span class="dur">${l.dur||''}</span>`;
 else inner=wave()+`<span class="bd">صوت</span><span class="dur">${l.dur||''}</span>`;
 const dl=DL.has(l.id)?'<span class="dlb">✓ محمّل</span>':(dlReady?'':'<span class="dlb wait">…</span>');
 return `<div class="cv c${l.col||0}${xcls}"${bg}>${inner}${dl}</div>`}
function libCard(l,adm){const may=!!adm&&canMod(l);return `<div class="lit" data-lid="${l.id}">${cover(l)}${may?`<button class="lpin ${l.pin?'on':''}" data-pin="lib:${l.id}" aria-label="تثبيت">${PINSVG}</button><button class="ldel" data-del="lib:${l.id}" aria-label="مسح"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/></svg></button>`:''}<div class="lt">${prettyT(l)?`<h3>${prettyT(l)}</h3>`:''}<div class="meta">${KIND[l.k]} · ${l.sz||''}</div></div></div>`}
const filt=(arr,k)=>k==='all'?arr.filter(x=>x.s!=='admins'||isAdm()):arr.filter(x=>x.s===k||x.s==='all'||(x.s==='admins'&&isAdm()));
const isAdm=()=>!!me&&(['stage','super','owner'].includes(me.r));
const isSupA=()=>!!me&&(['super','owner'].includes(me.r));
const uidOf=()=>{try{return (typeof fauth!=='undefined'&&fauth.currentUser)?fauth.currentUser.uid:''}catch(e){return ''}};
const canMod=(l)=>!!l&&(isSupA()||(isAdm()&&(l.s===skey(me&&me.s)||(l.s==='admins'&&!!l.uid&&l.uid===uidOf()))));
const nVis=(n,k)=>n.adm?isAdm():(k==='all'||n.s==='all'||n.s===k);
function stagger(el){[...el.children].forEach((c,i)=>{c.classList.add('item');c.style.animationDelay=Math.min(i*55,330)+'ms'})}
let libF='all',DL=new Set(),dlReady=false;
let BOOT={posts:false,library:false,done:false,fail:false};const LCH=[['all','الكل'],['pdf','ملفات PDF'],['video','فيديو'],['audio','صوت'],['dl','المحمّل']];
/* the library's content type: one button opens a sheet with the five types, so they never
   sit next to each other on the page. Picking one still sets the same libF the filter always used. */
const LICO={
 all:'<rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><rect x="14" y="14" width="7" height="7" rx="1"/>',
 pdf:'<path d="M6 3h8l4 4v14H6zM14 3v5h4M9 12h6m-6 4h6"/>',
 video:'<rect x="3" y="5" width="18" height="14" rx="3"/><path d="m10 9 5 3-5 3z"/>',
 audio:'<path d="M4 13v-2a8 8 0 1 1 16 0v2M4 12h2a2 2 0 0 1 2 2v4H6a2 2 0 0 1-2-2zm16 0h-2a2 2 0 0 0-2 2v4h2a2 2 0 0 0 2-2z"/>',
 dl:'<path d="M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4"/>'};
const lico=k=>`<svg class="i" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${LICO[k]||LICO.all}</svg>`;
let libSheetOpen=false,libSheetY=0;
function libFilterUI(){
 const b=$('#lib-filter');
 if(b){b.classList.toggle('on',libF!=='all');b.setAttribute('aria-expanded',libSheetOpen?'true':'false')}
 setHTML('#lib-opts', LCH.map(([k,t])=>`<button class="lopt${k===libF?' on':''}" type="button" data-lf="${k}" aria-pressed="${k===libF?'true':'false'}">${lico(k)}<span>${t}</span><svg class="lchk" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="m5 12 4 4 10-10"/></svg></button>`).join(''));
}
function openLibSheet(){const m=$('#lib-sheet');if(!m||libSheetOpen)return;
 libSheetOpen=true;libSheetY=window.scrollY;m.hidden=false;document.documentElement.classList.add('lsheet-open');libFilterUI();
 const sh=m.querySelector('.lsheet');if(sh)setTimeout(()=>{try{sh.focus({preventScroll:true})}catch(e){}},50)}
/* closing puts the page back exactly where it was: the sheet is an overlay, so the
   list never moves and the same card is still under the finger */
function closeLibSheet(){if(!libSheetOpen)return;
 libSheetOpen=false;const m=$('#lib-sheet');if(m)m.hidden=true;
 document.documentElement.classList.remove('lsheet-open');libFilterUI();
 const b=$('#lib-filter');if(b){try{b.focus({preventScroll:true})}catch(e){}}
 if(Math.abs(window.scrollY-libSheetY)>1)window.scrollTo(0,libSheetY)}
B('#lib-filter','click',e=>{e.preventDefault();if(libSheetOpen)closeLibSheet();else openLibSheet()});
document.addEventListener('click',e=>{
 if(e.target.closest('[data-lsheet-close]')){e.preventDefault();closeLibSheet();return}
 if(e.target.closest('#lib-sheet [data-lf]'))closeLibSheet()});
document.addEventListener('keydown',e=>{if((e.key==='Escape'||e.key==='Esc')&&libSheetOpen){e.preventDefault();closeLibSheet()}});
/* the app's empty screen (EmptyFill): one quiet icon over a muted line, centred in the space
   left under the header. The icons are the app's own Material glyphs, filled, at the size and
   opacity the app draws them. */
const LIB_EMPTY={
 all:['المكتبة فاضية لسه','M22.47 5.2c-.47-.24-.96-.44-1.47-.61v12.03c-1.14-.41-2.31-.62-3.5-.62-1.9 0-3.78.54-5.5 1.58V5.48C10.38 4.55 8.51 4 6.5 4c-1.79 0-3.48.44-4.97 1.2-.33.16-.53.51-.53.88v12.08c0 .58.47.99 1 .99.16 0 .32-.04.48-.12C3.69 18.4 5.05 18 6.5 18c2.07 0 3.98.82 5.5 2 1.52-1.18 3.43-2 5.5-2 1.45 0 2.81.4 4.02 1.04.16.08.32.12.48.12.52 0 1-.41 1-.99V6.08c0-.37-.2-.72-.53-.88zM10 16.62C8.86 16.21 7.69 16 6.5 16s-2.36.21-3.5.62V6.71C4.11 6.24 5.28 6 6.5 6c1.2 0 2.39.25 3.5.72v9.9zM19 .5l-5 5V15l5-4.5V.5z'],
 pdf:['مفيش ملفات لسه','M8 16h8v2H8zm0-4h8v2H8zm6-10H6c-1.1 0-2 .9-2 2v16c0 1.1.89 2 1.99 2H18c1.1 0 2-.9 2-2V8l-6-6zm4 18H6V4h7v5h5v11z'],
 video:['مفيش فيديوهات لسه','M15 8v8H5V8h10m1-2H4c-.55 0-1 .45-1 1v10c0 .55.45 1 1 1h12c.55 0 1-.45 1-1v-3.5l4 4v-11l-4 4V7c0-.55-.45-1-1-1z'],
 audio:['مفيش صوتيات لسه','M12 14c1.66 0 3-1.34 3-3V5c0-1.66-1.34-3-3-3S9 3.34 9 5v6c0 1.66 1.34 3 3 3zm-1-9c0-.55.45-1 1-1s1 .45 1 1v6c0 .55-.45 1-1 1s-1-.45-1-1V5zm6.91 6c-.49 0-.9.36-.98.85C16.52 14.2 14.47 16 12 16s-4.52-1.8-4.93-4.15a.998.998 0 0 0-.98-.85c-.61 0-1.09.54-1 1.14.49 3 2.89 5.35 5.91 5.78V20c0 .55.45 1 1 1s1-.45 1-1v-2.08a6.993 6.993 0 0 0 5.91-5.78c.1-.6-.39-1.14-1-1.14z'],
 dl:['لسه محمّلتش حاجة','M19 9h-4V3H9v6H5l7 7 7-7zm-8 2V5h2v6h1.17L12 13.17 9.83 11H11zm-6 7h14v2H5z']};
function emptyFill(k){const e=LIB_EMPTY[k]||LIB_EMPTY.all;
 return '<div class="fill-empty"><svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="'+e[1]+'"/></svg><span>'+e[0]+'</span></div>'}
const SKCARD='<div class="sk"><div class="sk-r"><div class="sk-av"></div><div class="sk-lines"><div class="sk-l" style="width:42%"></div><div class="sk-l" style="width:26%"></div></div></div><div class="sk-l" style="width:88%"></div><div class="sk-l" style="width:64%"></div><div class="sk-b"></div></div>';
function skeletons(n){return Array.from({length:n},()=>SKCARD).join('')}
function bootErr(){return '<div class="empty booterr"><b>\u0645\u0634 \u0642\u0627\u062f\u0631\u064a\u0646 \u0646\u062c\u064a\u0628 \u0627\u0644\u0628\u064a\u0627\u0646\u0627\u062a \u062f\u0644\u0648\u0642\u062a\u064a</b><button id="boot-retry" type="button">\u062c\u0631\u0651\u0628 \u062a\u0627\u0646\u064a</button></div>'}
/* write only when the markup really changed: a repeat render used to rebuild every
   card, restart the entrance animation and flash the list empty for a frame */
const _H = {};
function setHTML(sel, html) { const el = $(sel); if (!el) return false; if (_H[sel] === html) return false; _H[sel] = html; el.innerHTML = html; return true; }
function renderAll(){if(!$('#home-news'))return;
 const K=skey(me&&me.s);
 const hn=NEWS.filter(x=>nVis(x,K)&&x.pin),hl=filt(LIB,K).filter(x=>x.pin&&x.k!=='audio');let ll=filt(LIB,K);if(libF==='dl'){if(dlReady)ll=ll.filter(x=>DL.has(x.id))}else if(libF!=='all')ll=ll.filter(x=>x.k===libF);
 const chk=$('#lib-chk');if(chk)chk.hidden=dlReady;
 const booting=!BOOT.done&&!BOOT.fail, failed=BOOT.fail&&!NEWS.length&&!LIB.length;
 const chg=[];
 const hp=filt(LIB,K).filter(x=>x.k==='audio'&&x.pin);
 const homeEmpty=!hn.length&&!hl.length&&!hp.length;
 if(setHTML('#home-news', hn.length?hn.map(newsCard).join(''):(booting?skeletons(2):(failed?bootErr():''))))chg.push('home-news');
 if(setHTML('#home-lib', hl.length?hl.map(x=>libCard(x)).join(''):(booting?skeletons(2):(failed?bootErr():''))))chg.push('home-lib');
 /* a section header shows only when its row has something in it: a pinned video
    used to leave an empty "الأخبار" header and arrow above the library */
 const nh=$('#home-news-head'),lh=$('#home-lib-head'),keepHead=!!booting||!!failed;
 if(nh)nh.classList.toggle('off',!hn.length&&!keepHead);
 if(lh)lh.classList.toggle('off',!hl.length&&!hp.length&&!keepHead);
 const hEmpty=homeEmpty&&!booting&&!failed, hs=$('#pg-home .screen');
 if(hs)hs.classList.toggle('home-empty',hEmpty);
 const he=$('#home-empty');if(he)he.hidden=!hEmpty;
 const nl=NEWS.filter(x=>nVis(x,K));
 if(setHTML('#news-list', nl.length?nl.map(newsCard).join(''):(booting?skeletons(2):(failed?bootErr():''))))chg.push('news-list');
 const ne=$('#news-empty');if(ne)ne.hidden=!!nl.length||booting||failed;
 libFilterUI();
 const lla=ll.filter(x=>x.k==='audio'),lls=ll.filter(x=>x.k!=='audio');
 const libHTML=lls.length?lls.map(x=>libCard(x)).join(''):(booting&&libF==='all'?skeletons(2):(failed?bootErr():''));
 /* an empty library puts its line in the middle of the space under the filters,
    the way the app should show it, instead of hugging the filter chips */
 const libEmpty=!lls.length&&!lla.length&&!booting&&!failed;
 if(setHTML('#lib-list', libEmpty?emptyFill(libF):libHTML))chg.push('lib-list');
 const lbe=$('#lib-list');if(lbe)lbe.classList.toggle('is-empty',libEmpty);
 if(setHTML('#lib-audio', lla.map(x=>audioCardHTML(x)).join('')))chg.push('lib-audio');
 /* the entrance animation only runs for containers that really changed */
 chg.forEach(id=>{const el=$('#'+id);if(el)stagger(el)});
 if(typeof renderHomePlayer==='function')renderHomePlayer();
 if(typeof pdfCovers==='function')pdfCovers();
}
function fmt(s){return Math.floor(s/60)+':'+String(Math.floor(s%60)).padStart(2,'0')}
let stream=null,scanOn=false,det=null,track=null;
const cam=$('#cam'),cv=document.createElement('canvas'),cx=cv.getContext('2d',{willReadFrequently:true});
function msg(t,err){const e=$('#scanmsg');e.textContent=t;e.className='sub'+(err?' camerr':'');e.style.textAlign='center'}
function accept(text){ /* cloud.js owns card login: a card is a token, and the token document holds the credentials. Never sign anyone in from the code itself. */
 msg('لسه بنحمّل، جرّب تاني بعد لحظة',1);return false}
function decodeCanvas(){const d=cx.getImageData(0,0,cv.width,cv.height);const r=window.jsQR&&jsQR(d.data,d.width,d.height,{inversionAttempts:'attemptBoth'});return r&&r.data}
async function tick(){if(!scanOn)return;
 if(cam.readyState>=2&&cam.videoWidth){try{let txt=null;
  if(det){const r=await det.detect(cam);if(r.length)txt=r[0].rawValue}
  if(!txt){const w=Math.min(640,cam.videoWidth),h=Math.round(w*cam.videoHeight/cam.videoWidth);cv.width=w;cv.height=h;cx.drawImage(cam,0,0,w,h);txt=decodeCanvas()}
  if(txt){if(accept(txt))return;await new Promise(r=>setTimeout(r,1200))}}catch(e){}}
 setTimeout(tick,120)}
async function startScan(){stopScan();$('#scanner').classList.remove('done');
 if(!navigator.mediaDevices||!navigator.mediaDevices.getUserMedia){msg(window.isSecureContext?'المتصفح ده مش بيدعم الكاميرا':'الكاميرا محتاجة https',1);return}
 msg('بنفتح الكاميرا…');
 try{stream=await navigator.mediaDevices.getUserMedia({video:{facingMode:{ideal:'environment'},width:{ideal:1280}},audio:false})}
 catch(e){msg(e&&e.name==='NotAllowedError'?'الكاميرا مرفوضة':'مفيش كاميرا',1);return}
 if(cur()!=='qr'){stream.getTracks().forEach(t=>t.stop());stream=null;return}
 track=stream.getVideoTracks()[0];cam.srcObject=stream;try{await cam.play()}catch(e){}
 $('#scanner').classList.add('live');
 try{if('BarcodeDetector' in window)det=new BarcodeDetector({formats:['qr_code']})}catch(e){det=null}
 msg('بيدور على الكود…');scanOn=true;tick()}
function stopScan(keepMsg){scanOn=false;if(stream){stream.getTracks().forEach(t=>t.stop());stream=null}track=null;cam.srcObject=null;$('#scanner').classList.remove('live')}
B('#imgbtn','click',()=>$('#qr-img').click());
B('#qr-img','change',e=>{const f=e.target.files[0];e.target.value='';if(!f)return;const im=new Image();im.onload=()=>{const k=Math.min(1,1200/Math.max(im.width,im.height));cv.width=Math.round(im.width*k);cv.height=Math.round(im.height*k);cx.drawImage(im,0,0,cv.width,cv.height);const t=decodeCanvas();URL.revokeObjectURL(im.src);if(!t){msg('مفيش QR في الصورة',1);return}accept(t)};im.onerror=()=>msg('الصورة مش بتفتح',1);im.src=URL.createObjectURL(f)});
B('#toggle-pass','click',()=>{const i=$('#login-pass'),sh=i.type==='password';i.type=sh?'text':'password';$('#toggle-pass').innerHTML=sh?'<svg class="i" viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17.94 17.94A10.9 10.9 0 0 1 12 19C6 19 2 12 2 12a18.5 18.5 0 0 1 4.06-5.06M9.9 4.24A9.1 9.1 0 0 1 12 4c6 0 10 8 10 8a18.5 18.5 0 0 1-2.16 3.19M14.12 14.12a3 3 0 1 1-4.24-4.24"/><path d="M1 1l22 22"/></svg>':'<svg class="i" viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/></svg>'});
let me={n:'',s:'',i:'',r:''}; /* nobody until Firestore says who */
B('#login-btn','click',()=>cloudLogin());
B('#login-pass','keydown',e=>{if(e.key==='Enter')cloudLogin()});
var PH={};try{PH=JSON.parse(localStorage.getItem('scouts-ph')||'{}')}catch(e){}
function admOf(m){return m&&typeof ADMINS!=='undefined'?ADMINS.find(a=>a.id===m.i):null}
function gOf(a){return a&&a.g==='f'?'f':'m'}
function lw(g){return g==='f'?'شفتان':'القائد'}
function stageRole(g,st){return (g==='f'?'شفتان':'قائد')+' مرحلة '+(st||'كشافة')}
function ttl(a){if(!a)return '';if(a.n==='المالك'||a.n==='الأدمن الكبير')return '';
 const r=a.role||a.r,g=gOf(a);
 if(r==='owner')return g==='f'?'المالكة ':'المالك ';
 if(r==='super')return g==='f'?'الأدمن الكبيرة ':'الأدمن الكبير ';
 return lw(g)+' '}
function dispName(m){const a=admOf(m);if(a)return ttl(a)+a.n;let mem=null;try{mem=(typeof MEMBERS!=='undefined'&&m&&m.n)?MEMBERS.find(x=>x.n===m.n):null}catch(e){}return mem&&(mem.r==='stage'||mem.r==='captain')?lw(mem.g)+' '+m.n:m.n}
/* first two names only (a compound like عبد X / أبو X counts as one) */
function shortName(n){const p=String(n==null?'':n).replace(/\s+/g,' ').trim().split(' ').filter(Boolean);const u=[];for(let i=0;i<p.length;i++){let w=p[i];if(/^(عبد|أبو|ابو|أم|ام|ابن|بن|بنت)$/.test(w)&&i+1<p.length)w+=' '+p[++i];u.push(w);if(u.length===2)break}return u.join(' ')}
/* the home greeting: same title prefix as dispName, name cut to two */
function shortDisp(m){const a=admOf(m);if(a)return ttl(a)+shortName(a.n);let mem=null;try{mem=(typeof MEMBERS!=='undefined'&&m&&m.n)?MEMBERS.find(x=>x.n===m.n):null}catch(e){}return (mem&&(mem.r==='stage'||mem.r==='captain')?lw(mem.g)+' ':'')+shortName(m&&m.n)}
function phOf(m){const a=m&&admOf(m);return m&&(PH[m.i]||(a&&a.photo))||''}
function drawProfileQR(){const el=document.querySelector('#prof-qr');if(!el||!me)return;try{el.innerHTML=qrSVG(me)}catch(e){}}
function avPhoto(u){u=safePhoto(u)||'';if(!u)return '';return u.replace(/\/(image|video)\/upload\/(v\d+\/)/,'/$1/upload/c_thumb,g_face,w_240,h_240,q_auto/$2')}
/* one rule for every avatar on the site: a photo shows alone, the initial is
   only for people who have no photo at all (no letter flashes while it loads) */
function avIni(name){return unesc(String(name==null?'':name)).trim()[0]||'م'}
function avMarkup(name,photo,cls,extra){
 const p=avPhoto(photo||'');
 return '<div class="'+(cls||'avatar')+(p?' ph':'')+'" aria-hidden="true" style="'+(extra?extra+';':'')+(p?'background-image:url('+p+')':'')+'">'+(p?'':avIni(name))+'</div>';
}
function setAvatar(el,name,photo){if(!el)return;const p=avPhoto(photo||'');el.classList.toggle('ph',!!p);el.style.backgroundImage=p?'url('+p+')':'';el.textContent=p?'':avIni(name)}
/* the author's photo when we know it (own posts, or a member record we may read) */
function authorPhoto(n){
 if(!n)return '';
 try{
  if(n.uid&&typeof CUR!=='undefined'&&CUR&&n.uid===CUR.uid&&typeof me!=='undefined'&&me&&me.photo)return safePhoto(me.photo)||'';
  const list=(typeof MEMBERS!=='undefined'&&MEMBERS)||[];
  const eq=(a,b)=>a&&b&&unesc(String(a))===unesc(String(b));
  const m=list.find(x=>n.uid&&x.uid===n.uid)||list.find(x=>eq(x.n,n.by));
  if(m&&m.photo)return safePhoto(m.photo)||'';
  const ad=(typeof ADMINS!=='undefined'&&ADMINS)||[];
  const a=ad.find(x=>eq(x.n,n.by));
  if(a&&a.photo)return safePhoto(a.photo)||'';
  if(n.ph)return safeUrl(n.ph)||'';
 }catch(e){}
 return '';
}
function setName(n){const m=me||{n:n},d=dispName(m),ph=phOf(m);S('#home-name').textContent=unesc(shortDisp(m));S('#prof-name').textContent=unesc(d);['home-avatar','news-avatar','lib-avatar','prof-avatar','dash-avatar','dash-avatar-m'].forEach(id=>setAvatar($('#'+id),n,ph))}
function setMe(m){me=m;authed=true;setName(m.n);const st=m.s||'كشافة';S('#prof-stage').textContent=st;const hs=$('#home-stage');if(hs)hs.textContent=st==='كل المراحل'?st:'مرحلة '+st;const us=$('#up-stage');if(us)us.value=st;const cs=$('#cr-stage-val');if(cs)cs.value=st;drawProfileQR();renderAll();if(typeof syncCaptain==='function')syncCaptain()}
B('#logout-btn','click',()=>{authed=false;try{localStorage.removeItem('scouts-me')}catch(e){}go('login');toast('تم تسجيل الخروج')});
$$('.sel').forEach(sel=>{const cu=sel.querySelector('.cur');if(!cu)return;cu.addEventListener('click',()=>sel.classList.toggle('open'));sel.querySelectorAll('.opt').forEach(o=>o.addEventListener('click',()=>{sel.querySelectorAll('.opt').forEach(x=>{x.classList.remove('on');const s=x.querySelector('span');if(s)s.remove()});o.classList.add('on');o.innerHTML=o.textContent.trim()+' <span>✓</span>';cu.innerHTML=o.textContent.replace('✓','').trim()+' '+cu.querySelector('svg').outerHTML;if(sel.id==='cr-stage')updCard();sel.classList.remove('open')}))});
function rid(){const c='ABCDEFGHJKMNPQRSTUVWXYZ23456789';let r='';for(let i=0;i<8;i++)r+=c[Math.floor(Math.random()*c.length)];return r}
let newM={n:'',s:'',i:''};
B('#print-btn','click',()=>window.print());
let toastT=null;

/* copy buttons: selection stays locked, so anything worth copying gets a button */
function copyText(t){
  if(!t)return;
  const ok=()=>toast('اتنسخ ✓');
  const fb=()=>{try{const ta=document.createElement('textarea');ta.value=t;ta.style.position='fixed';ta.style.opacity='0';document.body.appendChild(ta);ta.select();document.execCommand('copy');ta.remove();ok()}catch(e){toast('مقدرناش ننسخ',1)}};
  try{if(navigator.clipboard&&navigator.clipboard.writeText)navigator.clipboard.writeText(String(t)).then(ok,fb);else fb()}catch(e){fb()}
}
function copyIcon(){return '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="9" y="9" width="11" height="11" rx="2.5"/><path d="M15 5.5A2.5 2.5 0 0012.5 3H6.5A2.5 2.5 0 004 5.5v6A2.5 2.5 0 006.5 14"/></svg>'}
function copyBtn(t,cls){const b=document.createElement('button');b.type='button';b.className='cpbtn'+(cls?' '+cls:'');b.setAttribute('aria-label','نسخ');b.innerHTML=copyIcon();b.addEventListener('click',e=>{e.stopPropagation();e.preventDefault();copyText(t)});return b}
function wireCopy(scope){
  if(!scope)return;
  scope.querySelectorAll('input[type=text],input:not([type]),input[type=tel]').forEach(inp=>{
    if(inp.dataset.cpw)return;
    if(!/^(cr-pass|mf-pass|adm-pass)$/.test(inp.id))return;
    inp.dataset.cpw='1';
    const host=inp.closest('.input,.dinput')||inp.parentElement;
    if(host&&!host.querySelector('.cpbtn'))host.appendChild(copyBtn(()=>''));
    const btn=host&&host.querySelector('.cpbtn');
    if(btn)btn.onclick=e=>{e.stopPropagation();e.preventDefault();copyText(inp.value)};
  });
  scope.querySelectorAll('.df').forEach(row=>{
    const b=row.querySelector('b');if(!b||b.dataset.cpw)return;
    const t=(b.textContent||'').trim();
    if(!/^[+0-9][0-9 +()-]{6,}$/.test(t))return;
    b.dataset.cpw='1';
    const btn=copyBtn(t,'mini');b.appendChild(btn);
  });
}

function toast(m,err){const t=$('#toast');t.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><path d="M8.5 12.2l2.4 2.4 4.6-4.9"/></svg><span></span>';t.querySelector('span').textContent=m;try{const pm=String(m).match(/كلمة السر\s*([A-Za-z0-9]{6,})/);const old=t.querySelector('.cpbtn');if(old)old.remove();if(pm){const b=copyBtn(pm[1],'mini');b.style.marginInlineStart='8px';t.appendChild(b)}}catch(e){}t.classList.toggle('err',!!err);t.classList.add('show');clearTimeout(toastT);toastT=setTimeout(()=>t.classList.remove('show'),err?4000:3200)}
/* ---- service worker: install now, activate now, reload once on update ---- */
/* ---- offline / online notice (glass, same look as the app toasts) ----
   rules: it shows while the connection is down, hides itself when it comes
   back, can be swiped away in any direction, and can never stay stuck: a probe
   runs every few seconds, so a missed event or a reload cannot freeze it. */
const NETN=$('#netnote');let netT=null,netState='on',netDismissed=false,netProbing=false;
const NETSIG='<path d="M2 8.8A16 16 0 0122 8.8M5 12.2a11 11 0 0114 0M8.5 15.6a6 6 0 017 0"/><path d="M12 19.5h.01"/>';
function netNote(kind,force){
  if(!NETN)return;
  const off=kind==='off';
  if(!force&&kind===netState)return;
  netState=kind;
  if(off&&netDismissed)return;          /* he swiped it away: stay quiet until it changes */
  if(!off)netDismissed=false;
  NETN.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">'+NETSIG+(off?'<path d="M3 3l18 18"/>':'')+'</svg><span></span>';
  NETN.querySelector('span').textContent=off?'انت أوفلاين، التطبيق شغال من آخر نسخة':'انت أونلاين تاني';
  NETN.className='netnote show '+(off?'off':'on');
  NETN.style.transform='';NETN.style.opacity='';
  clearTimeout(netT);
  /* the notice is a glance, not a status bar: it clears itself either way */
  netT=setTimeout(()=>{NETN.classList.remove('show')},off?1800:2200);
}
function validReachability(d){return !!d&&d.id==='./'&&d.name==='كشافة مارمينا وأبي سيفين'}
async function netProbe(){
  try{
    const c=new AbortController(),t=setTimeout(()=>c.abort(),2000);
    const r=await fetch((location.pathname.indexOf('/dash/')>-1?'../':'')+'manifest.webmanifest?__ping=1&_='+Date.now(),{method:'GET',cache:'no-store',signal:c.signal});
    clearTimeout(t);
    return r.status===200&&!r.redirected&&validReachability(await r.json());
  }catch(e){return false}
}
async function netSync(){
  if(netProbing)return;netProbing=true;
  /* several tries a few seconds apart: a radio waking up after the page comes back to the front must not look like offline */
  let ok=await netProbe();
  if(!ok){await new Promise(r=>setTimeout(r,500));ok=await netProbe()}
  netProbing=false;
  netNote(ok?'on':'off');
}
window.addEventListener('offline',()=>netSync());
window.addEventListener('online',()=>netSync());
document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible'){netTick=0;netSync()}});
/* first check right away, then keep checking: covers opening the page while
   offline, and a reconnect whose event never arrives */
setTimeout(netSync,600);
let netTick=0;setInterval(()=>{netTick+=1;if(netTick>=(netState==='off'?8:60)){netTick=0;netSync()}},1000);/* poll ~60s online, ~8s offline */
/* swipe the notice away in any direction, like a notification */
if(NETN){
  let sx=null,sy=null;
  const reset=()=>{NETN.style.transform='';NETN.style.opacity=''};
  NETN.addEventListener('pointerdown',e=>{sx=e.clientX;sy=e.clientY;try{NETN.setPointerCapture(e.pointerId)}catch(err){}});
  NETN.addEventListener('pointermove',e=>{
    if(sx==null)return;
    const dx=e.clientX-sx,dy=Math.min(0,e.clientY-sy);
    if(Math.abs(dx)>4||dy<-4){
      NETN.style.transform='translate(calc(-50% + '+dx+'px),'+dy+'px)';
      NETN.style.opacity=String(Math.max(0,1-Math.max(Math.abs(dx),Math.abs(dy))/90));
    }
  });
  const end=e=>{
    if(sx==null)return;
    const dx=(e&&typeof e.clientX==='number'?e.clientX:sx)-sx;
    const dy=(e&&typeof e.clientY==='number'?e.clientY:sy)-sy;
    sx=null;sy=null;reset();
    if(Math.abs(dx)>36||dy<-36){netDismissed=true;NETN.classList.remove('show')}
  };
  NETN.addEventListener('pointerup',end);
  NETN.addEventListener('pointercancel',end);
}
if('serviceWorker' in navigator&&location.protocol.startsWith('http')){
  let hadCtl=!!navigator.serviceWorker.controller,claimed=false,didReload=false;
  /* busy = a sheet is open, a field is focused, or a save is running.
     A new version never reloads the page under the user's hands. */
  function busyNow(){
    if(window.__saving)return true;
    const ae=document.activeElement;
    if(ae&&(ae.isContentEditable||/^(INPUT|TEXTAREA|SELECT)$/.test(ae.tagName)))return true;
    return !!document.querySelector('.modal.show');
  }
  function upBar(){
    let b=document.getElementById('upbar');
    if(!b){
      b=document.createElement('div');b.id='upbar';b.className='upbar';
      b.innerHTML='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 11-3.2-6.9"/><path d="M21 3v6h-6"/></svg><span></span>';
      b.querySelector('span').textContent='فيه تحديث، اضغط للتحديث';
      b.onclick=()=>{if(didReload)return;didReload=true;location.reload()};
      document.body.appendChild(b);
    }
    requestAnimationFrame(()=>b.classList.add('show'));
  }
  navigator.serviceWorker.addEventListener('controllerchange',()=>{
    if(didReload)return;
    /* the very first takeover on a fresh install is not an update */
    if(!hadCtl&&!claimed){claimed=true;return;}
    hadCtl=true;
    if(busyNow()){upBar();return;}
    didReload=true;location.reload();
  });
  navigator.serviceWorker.register((location.pathname.indexOf('/dash/')>-1?'../':'')+'sw.js?v=2026-12-10-d',{updateViaCache:'none'}).then(reg=>{
    const watch=w=>{if(!w)return;w.addEventListener('statechange',()=>{
      if(w.state==='installed'&&navigator.serviceWorker.controller){try{w.postMessage({type:'SKIP_WAITING'})}catch(_){}}
    });};
    watch(reg.installing);
    reg.addEventListener('updatefound',()=>watch(reg.installing));
    setTimeout(()=>{reg.update().catch(()=>{})},1200);
    document.addEventListener('visibilitychange',()=>{
      if(document.visibilityState==='visible')reg.update().catch(()=>{});
    });
  }).catch(()=>{});
}
/* ---- footer, on the account page only ---- */
function addMadeby(){
  const html='Made with <span class="hb">\u2764\uFE0F</span> by <a href="https://github.com/Abanoub-Nassif" target="_blank" rel="noopener">Abanoub Nassif</a>';
  const sc=document.querySelector('#pg-profile .screen');
  if(sc&&!sc.querySelector('.madeby')){const f=document.createElement('div');f.className='madeby';f.innerHTML=html;sc.appendChild(f)}
}
addMadeby();
renderAll();
/* dashboard lives in its own page now */
B('#open-dash','click',()=>{location.href='dash/'});
if(document.readyState!=='loading')wireCopy(document);else document.addEventListener('DOMContentLoaded',()=>wireCopy(document));

document.addEventListener('click',e=>{if(e.target.closest('#boot-retry')){e.preventDefault();if(typeof retryBoot==='function')retryBoot()}});
