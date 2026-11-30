/* shared UI: bottom-sheet open/close, the photo crop sheet and the
   profile photo picker. Both pages load this; dash.js keeps the dashboard. */
const _on=(sel,ev,fn)=>{const e=document.querySelector(sel);if(e)e.addEventListener(ev,fn)};

/* Calendar dates, not elapsed milliseconds. ISO only, independent of UTC. */
function ageFromBirth(bd, now=new Date()){
 const m=/^(\d{4})-(\d{2})-(\d{2})$/.exec(bd||'');if(!m)return null;
 const y=+m[1],mo=+m[2],d=+m[3],v=new Date(y,mo-1,d);
 if(v.getFullYear()!==y||v.getMonth()!==mo-1||v.getDate()!==d)return null;
 let a=now.getFullYear()-y;if(now.getMonth()+1<mo||(now.getMonth()+1===mo&&now.getDate()<d))a--;
 return a<0?null:a;
}
function openM(id){const m=document.querySelector('#'+id);if(!m)return;m.classList.add('show');document.body.style.overflow='hidden';
 /* if the top history entry belongs to a sheet that is no longer showing, this
    sheet replaces it; pushing would leave a stale entry for the back button */
 const prev=history.state&&history.state.m;
 const prevEl=prev?document.getElementById(prev):null;
 const prevShown=!!(prevEl&&prevEl.classList.contains('show'));
 try{if(prev&&!prevShown)history.replaceState({d:(history.state&&history.state.d)||0,m:id},'',location.hash);
     else history.pushState({d:((history.state&&history.state.d)||0)+1,m:id},'',location.hash)}catch(e){}}
function closeM(id,fromPop){const m=document.querySelector('#'+id);if(!m)return;
 const back=!fromPop&&history.state&&history.state.m===id;
 m.classList.remove('show');document.body.style.overflow='';if(back)history.back();
 m.querySelectorAll('audio,video').forEach(x=>{try{x.pause()}catch(e){}});
 if(id==='modal-post'&&typeof recReset==='function'){try{recReset()}catch(e){}}}

var CR={im:null,x:0,y:0,sc:1,min:1,cb:null,drag:null};
function crDraw(){const cv=document.querySelector('#crop-cv'),x=cv.getContext('2d');x.fillStyle='#111';x.fillRect(0,0,300,300);if(!CR.im)return;x.drawImage(CR.im,CR.x,CR.y,CR.im.width*CR.sc,CR.im.height*CR.sc)}
function crClamp(){const w=CR.im.width*CR.sc,h=CR.im.height*CR.sc,cx=150,r=140;CR.x=Math.min(cx-r,Math.max(cx+r-w,CR.x));CR.y=Math.min(cx-r,Math.max(cx+r-h,CR.y))}
function openCrop(file,cb){CR.cb=cb;const im=new Image();im.onload=()=>{CR.im=im;CR.min=280/Math.min(im.width,im.height);CR.sc=CR.min;CR.x=150-im.width*CR.sc/2;CR.y=150-im.height*CR.sc/2;document.querySelector('#crop-zoom').value=100;crClamp();crDraw();openM('modal-crop')};im.src=URL.createObjectURL(file)}
(function(){const bx=document.querySelector('#crop-box');if(!bx)return;
 bx.addEventListener('pointerdown',e=>{CR.drag={x:e.clientX,y:e.clientY,ox:CR.x,oy:CR.y};bx.setPointerCapture(e.pointerId)});
 bx.addEventListener('pointermove',e=>{if(!CR.drag||!CR.im)return;const k=300/bx.getBoundingClientRect().width;CR.x=CR.drag.ox+(e.clientX-CR.drag.x)*k;CR.y=CR.drag.oy+(e.clientY-CR.drag.y)*k;crClamp();crDraw()});
 ['pointerup','pointercancel'].forEach(t=>bx.addEventListener(t,()=>{CR.drag=null}));
 _on('#crop-zoom','input',e=>{if(!CR.im)return;const ns=CR.min*(e.target.value/100),k=ns/CR.sc;CR.x=150-(150-CR.x)*k;CR.y=150-(150-CR.y)*k;CR.sc=ns;crClamp();crDraw()});
 _on('#crop-pick','click',()=>document.querySelector('#crop-file').click());
 _on('#crop-file','change',e=>{const f=e.target.files[0];e.target.value='';if(f){const cb=CR.cb;closeM('modal-crop');setTimeout(()=>openCrop(f,cb),200)}});
 _on('#crop-ok','click',()=>{if(!CR.im)return;const o=document.createElement('canvas');o.width=o.height=256;const x=o.getContext('2d'),k=256/280,ox=150-140;x.drawImage(CR.im,(CR.x-ox)*k,(CR.y-ox)*k,CR.im.width*CR.sc*k,CR.im.height*CR.sc*k);const u=o.toDataURL('image/jpeg',.85);closeM('modal-crop');if(CR.cb)CR.cb(u)})})();

function myPhoto(u){if(!me)return;PH[me.i]=u;const a=admOf(me);if(a)a.photo=u;try{localStorage.setItem('scouts-ph',JSON.stringify(PH))}catch(e){}setName(me.n);if(typeof renderAdmins==='function')renderAdmins();
 /* signed in: the cropped square is saved to the account (uploaded + written to the member's own photo field), then it is the only copy and the local crop is dropped */
 if(typeof saveMyPhotoCloud==='function'&&typeof CUR!=='undefined'&&CUR&&CUR.uid){
  toast('بنحفظ الصورة…');
  saveMyPhotoCloud(u).then(url=>{
   if(!url||!me)return;
   delete PH[me.i];try{localStorage.setItem('scouts-ph',JSON.stringify(PH))}catch(e){}
   me.photo=url;const a2=admOf(me);if(a2)a2.photo=url;
   try{const s=JSON.parse(localStorage.getItem('scouts-sess')||'null');if(s&&s.m){s.m.photo=url;localStorage.setItem('scouts-sess',JSON.stringify(s))}}catch(e){}
   setName(me.n);if(typeof renderAdmins==='function')renderAdmins();toast('اتغيرت الصورة واتسجّلت على حسابك ✓')
  }).catch(()=>toast('الصورة اتغيّرت على موبايلك بس، ماتسجّلتش على الحساب. اتأكد من النت وجرّب تاني.',true))
 }else toast('اتغيرت الصورة ✓')}
(function(){const pick=()=>{const f=document.createElement('input');f.type='file';f.accept='image/*';f.onchange=()=>{if(f.files[0])openCrop(f.files[0],myPhoto)};f.click()};
 const b=document.createElement('button');b.className='pbtn';b.type='button';b.textContent='تغيير الصورة الشخصية';b.onclick=pick;const ps=$('#prof-stage');if(ps){ps.after(b);const pa=$('#prof-avatar');if(pa){pa.style.cursor='pointer';pa.onclick=pick}}})();
