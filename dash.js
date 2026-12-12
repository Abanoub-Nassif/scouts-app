function D2(sel,ev,fn){const e=$d(sel);if(e)e.addEventListener(ev,fn)}
/* captain dashboard - split out of index.html (same scope, runs after the app script) */
/* ================= captain dashboard ================= */
const DST={a:'أشبال',k:'كشافة',m:'متقدم'};
const DPT={ov:'نظرة عامة',members:'الأعضاء',posts:'النشر',library:'المكتبة',admins:'الأدمنز'};
let MEMBERS=[]; /* filled from Firestore by cloud.js - no demo rows */
let dPanel='ov',mdCur=null,editId=null,postType='news',postFile=null,postObj=null,postAud='all',postMedia=[];
const $d=s=>document.querySelector(s), $$d=s=>[...document.querySelectorAll(s)];
const DMON=['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر'];
function dDate(v){if(!v)return'—';const p=String(v).split('-');if(p.length<3)return v;const d=+p[2],m=+p[1]-1;if(!DMON[m])return v;return d+' '+DMON[m]+' '+p[0]}
function dAge(bd){return ageFromBirth(bd)??'—'}
const isSup=()=>!!me&&(me.r==='super'||me.r==='owner');
let dSF='all';
function dKey(){return isSup()?dSF:skey(me&&me.s)}
/* the members screen lists members only: admins and the owner have their own
   screen, and opening one of them here showed the member form with fields an
   admin never has (mother's name, mother's phone, address, notes) */
/* the members page is the plain members of the stage: an admin row belongs in the
   admins tab, and opening one here showed a member form with mother and address
   fields that do not apply to it */
function dMy(){const k=dKey();return MEMBERS.filter(m=>m.r==='member'&&(k==='all'||m.s===k))}
/* the plain members only: what the counters count and what the all-members sheet prints */
function dPlain(){return dMy().filter(m=>m.r==='member')}
function dPosts(){const k=dKey();return NEWS.filter(x=>k==='all'||x.s===k||x.s==='admins')}
function dLibs(){const k=dKey();return LIB.filter(x=>k==='all'?(x.s!=='admins'||isSup()):(x.s===k||(x.s==='admins'&&isAdm())))}
const DIC={
 ov:'<rect x="3" y="3" width="7" height="9" rx="2"/><rect x="14" y="3" width="7" height="5" rx="2"/><rect x="14" y="12" width="7" height="9" rx="2"/><rect x="3" y="16" width="7" height="5" rx="2"/>',
 mem:'<circle cx="9" cy="8" r="3.4"/><path d="M2.5 20c0-3.6 2.9-5.6 6.5-5.6s6.5 2 6.5 5.6"/><path d="M17 5.5a3 3 0 010 5.6"/>',
 news:'<path d="M4 5h16v14H4z"/><path d="M8 9h8M8 13h5"/>',
 file:'<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4"/>',
 audio:'<path d="M9 18V6l10-2v11"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="15" r="2.5"/>',
 chev:'<path d="M14 6l-6 6 6 6"/>'};
function stageTxt(m){
 if(!m)return '—';
 if(m.r==='owner')return 'المالك';
 const s=m.s||'';
 if(!s||s==='all')return 'كل المراحل';
 return DST[s]||SNAME[s]||s;
}
function dic(n){return `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${DIC[n]||DIC.news}</svg>`}
let _dashShown=false;
function dashLoaded(){if(_dashShown)return;_dashShown=true;const e=$d('#dload');if(e)setTimeout(()=>e.classList.add('gone'),250)}
setTimeout(()=>{try{if(['stage','captain','super','owner'].indexOf(me&&me.r)>-1)dashLoaded()}catch(e){}},6000);   /* signed-in admins are never trapped behind the loader; anyone else stays behind it until the page sends them away */
document.addEventListener('click',e=>{const s=e.target.closest('.dstat');if(!s)return;setPanel(s.dataset.stat)});
function renderDash(){
 if(!$d('#dstats'))return;
 const my=dMy(),ps=dPosts(),ls=dLibs();
 $d('#dstats').innerHTML=[
  ['mem',dPlain().length,'عضو في المرحلة'],
  ['news',ps.length,'منشور خبر'],
  ['file',ls.filter(x=>x.k!=='audio').length,'ملف وفيديو'],
  ['audio',ls.filter(x=>x.k==='audio').length,'تسجيل صوتي']].map(([ic,n,l],i)=>`<div class="dstat" data-stat="${['members','posts','library','library'][i]}" style="animation:rise .45s var(--e) ${i*60}ms both"><div class="st-top"><div class="ic">${dic(ic)}</div><b>${n}</b></div><span>${l}</span></div>`).join('');
 $d('#ov-posts-count').textContent=ps.length+' منشور';
 $d('#ov-posts').innerHTML=ps.slice(0,4).map((p,i)=>`<div class="drow" style="animation-delay:${i*55}ms"><div class="dic">${dic(p.ic||'news')}</div><div class="dn"><b>${p.t}</b><small>${p.w||'دلوقتي'}${p.adm?' · للأدمنز':''}</small></div><span class="dtag">${p.s==='admins'?'للأدمنز':SNAME[p.s]}</span></div>`).join('')||dem('لسه مفيش منشورات','posts');
 const nw=[...my].sort((a,b)=>String(b.join).localeCompare(String(a.join))).slice(0,3);
 $d('#ov-members-count').textContent=my.length===1?'عضو واحد':(my.length===2?'عضوان':(my.length<=10?my.length+' أعضاء':my.length+' عضو'));
 $d('#ov-members').innerHTML=nw.map((m,i)=>`<div class="drow" data-mid="${m.id}" role="button" tabindex="0" style="animation-delay:${i*55}ms">${avMarkup(m.n,m.photo,'dmav','width:34px;height:34px;font-size:12px')}<div class="dn"><b>${m.n}</b><small>${dAge(m.bd)} سنة · ${stageTxt(m)}${m.phone?' · '+m.phone:''}</small></div></div>`).join('')||dem('لسه مفيش أعضاء جداد','people');
 renderMembers();renderPostList();if(typeof renderAdmins==='function'&&isSup())renderAdmins();
 setAvatar($d('#dash-avatar'),me&&me.n,me&&me.photo);
 setAvatar($d('#dash-avatar-m'),me&&me.n,me&&me.photo);
}
/* the app's quiet empty screen: one muted icon over the line, same as EmptyFill */
const DEM={posts:'<path d="M4 5h14v14H6a2 2 0 01-2-2zM8 9h6M8 13h6"/>',
 people:'<circle cx="12" cy="8" r="4"/><path d="M4 21c0-4 4-6 8-6s8 2 8 6"/>',
 files:'<path d="M4 5h5v15H4zM11 5h5v15h-5zM18 6l3 1-4 13-3-1"/>',
 admins:'<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6z"/><path d="M9 12l2 2 4-4"/>'};
function dem(t,k){return '<div class="dempty"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'+(DEM[k]||DEM.posts)+'</svg><span>'+t+'</span></div>'}
function renderMembers(){
 const q=($d('#mem-search').value||'').trim();
 const list=dMy().slice().sort((a,b)=>String(b.join||'').localeCompare(String(a.join||''))).filter(m=>!q||m.n.includes(q)||String(m.id||'').toLowerCase().includes(q.toLowerCase())||String(m.phone||'').includes(q)||String(m.dadPh||'').includes(q)||String(m.momPh||'').includes(q));
 const emptyTxt=q?'مفيش عضو بالاسم ده':'مفيش أعضاء في المرحلة دي لسه — الأدمنز في تبويب الأدمنز';
 $d('#mem-list').innerHTML=list.map((m,i)=>`<div class="dmrow" data-mid="${m.id}" style="animation-delay:${Math.min(i*40,240)}ms"><div class="dmwho">${avMarkup(m.n,m.photo,'dmav')}<div><b>${m.n}</b><small>${m.id}<span class="smob"> · ${stageTxt(m)} · ${dAge(m.bd)} سنة</span></small></div></div><div class="dmcell c-stage"><span class="tag" style="margin:0">${stageTxt(m)}</span></div><div class="dmcell c-age">${dAge(m.bd)} سنة</div><div class="dmcell mut c-phone"><i>الموبايل</i>${m.phone||'—'}</div><div class="dmcell mut c-dad"><i>الأب</i>${m.dadPh||'—'}</div><div class="dchev">${dic('chev')}</div></div>`).join('')||dem(emptyTxt,'people');
}
const PINSVG='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 17v5M9 3h6l-1 6 3 3v2H7v-2l3-3z"/></svg>';
const TRASH='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/></svg>';
function renderPostList(){
 const ps=dPosts(),ls=dLibs();
 $d('#posts-list').innerHTML=ps.map((p,i)=>{const mine=!!(p.uid&&typeof fauth!=='undefined'&&fauth.currentUser&&p.uid===fauth.currentUser.uid);const can=isSup()||(p.s==='admins'?mine:p.s===skey(me&&me.s));const canDel=can||mine;return `<div class="drow" style="animation-delay:${Math.min(i*45,240)}ms"><div class="dic">${dic(p.ic||'news')}</div><div class="dn"><b>${p.t}</b><small>${p.w||'دلوقتي'}${p.adm?' · للأدمنز':''}</small></div><span class="dtag">${p.s==='admins'?'للأدمنز':SNAME[p.s]}</span>${can?`<button class="dpin ${p.pin?'on':''}" data-pin="news:${p.id}" aria-label="تثبيت">${PINSVG}</button>`:''}${canDel?`<button class="ddel" data-del="news:${p.id}" aria-label="مسح">${TRASH}</button>`:''}</div>`}).join('')||dem('لسه مفيش منشورات','posts');
 $d('#lib-dash-list').innerHTML=ls.map(l=>libCard(l,1)).join('')||dem('لسه مفيش ملفات','files');
}
function setPanel(p){if(!$d('.dpanel'))return;dPanel=p;
 $$d('.dpanel').forEach(x=>x.classList.toggle('on',x.dataset.panel===p));
 $$d('[data-panel]').forEach(b=>{if(b.classList.contains('dnav-btn')||b.closest('.dnavm'))b.classList.toggle('on',b.dataset.panel===p)});
 $d('#dash-title').textContent=DPT[p]||'نظرة عامة';
 /* the admins panel carries its own big heading, so the page title steps aside there */
 document.body.classList.toggle('p-admins',p==='admins');
 window.scrollTo(0,0);
}
function fillStageSel(sel,withAll,cur){const o=[['a','أشبال'],['k','كشافة'],['m','متقدم']];if(withAll)o.push(['all','للكل']);if(isSup()){sel.innerHTML=o.map(([k,t])=>`<option value="${k}">${t}</option>`).join('');sel.disabled=false;sel.value=cur&&o.some(x=>x[0]===cur)?cur:(dSF!=='all'?dSF:'k')}else{const k=skey(me&&me.s);sel.innerHTML=`<option value="${k}">${DST[k]||'كشافة'}</option>`;sel.value=k;sel.disabled=true}}
function openPublish(t){fillStageSel($d('#post-stage'),true);$d('#post-pin').checked=false;setPostType(t==='file'?'file':(t||'news'));
 /* the rules let a stage admin publish to their own stage or to admins only */
 $$d('#post-aud button').forEach(b=>{if(b.dataset.a==='all')b.style.display=isSup()?'':'none'});
 setAud(isSup()?'all':'stage');$d('#post-title').value='';$d('#post-desc').value='';$d('#post-file-name').textContent='اختار ملف';postFile=null;postObj=null;clearVidPrev();openM('modal-post');setTimeout(()=>{segIndPos();$d('#post-title').focus()},260)}
function setAud(a){postAud=a;try{const ps=$d('#post-sub');if(ps)ps.textContent=a==='admins'?'بيوصل للأدمنز بس':a==='all'?'بيوصل لكل المراحل':'بيوصل لأعضاء مرحلة '+(DST[$d('#post-stage').value]||me.s||'كشافة')+' بس'}catch(e){}$$d('#post-aud button').forEach(b=>b.classList.toggle('on',b.dataset.a===a));syncPostStage()}
function syncPostStage(){const w=$d('#post-stage-wrap');if(w)w.style.display=(postType!=='news'||postAud==='stage')?'flex':'none'}
function renderPostMedia(){const w=$d('#post-media-thumbs');if(!w)return;w.innerHTML=postMedia.map((m,i)=>m.k==='image'?`<div class="pt"><img src="${safeUrl(m.url)}" alt=""><button type="button" data-pm="${i}">×</button></div>`:`<div class="pt vid"><span>${esc(m.name)}</span><button type="button" data-pm="${i}">×</button></div>`).join('')}
function segIndPos(){const ind=$d('#post-type-ind');if(!ind)return;const i=$$d('#post-type button').findIndex(b=>b.classList.contains('on'));ind.style.setProperty('--i',Math.max(i,0))}
function setPostType(t){postType=t;$$d('#post-type button').forEach(b=>b.classList.toggle('on',b.dataset.t===t));segIndPos();$d('#post-file-wrap').style.display=(t==='news'||t==='audio')?'none':'flex';$d('#post-rec-wrap').style.display=t==='audio'?'block':'none';recReset();$d('#post-file-name').textContent=t==='audio'?'اختار ملف صوتي':(t==='video'?'اختار فيديو':'اختار ملف PDF');const fh=$d('#post-file-hint');if(fh)fh.textContent=t==='video'?'فيديو بس':'PDF بس';$d('#post-file').accept=t==='audio'?'audio/*,.m4a,.mp3,.aac,.wav,.ogg,.opus,.flac,.amr':(t==='video'?'video/*,.mkv,.avi,.mts,.m2ts,.3gp,.ogv,.wmv,.flv,.mpg,.mpeg':'application/pdf');$d('#post-title').placeholder=t==='news'?'اكتب عنوان الخبر':'اسم الملف';$d('#post-desc').placeholder=t==='news'?'اكتب المنشور هنا…':'تفاصيل قصيرة تظهر تحت العنوان';$d('#post-media-wrap').style.display=t==='news'?'flex':'none';$d('#post-aud-wrap').style.display='flex';postMedia=[];renderPostMedia();syncPostStage();postFile=null;postObj=null;clearVidPrev()}
function fsz(n){return n>=1048576?(n/1048576).toFixed(1).replace('.0','')+' ميجا':Math.max(1,Math.round(n/1024))+' كيلو'}
function sendPost(){
 const t=$d('#post-title').value.trim();
 if(!t){toast('اكتب العنوان الأول',1);$d('#post-title').focus();return}
 if(postType==='audio'&&!postObj){toast('سجّل صوت أو ارفع ملف الأول',1);return}
 let item;
 const ps=$d('#post-stage').value||'k';if(postType==='news'){
  item={id:uid('n'),s:postAud==='admins'?'admins':(postAud==='stage'?ps:'all'),adm:postAud==='admins'?1:0,t,w:'دلوقتي',by:me&&me.n,ic:'star',pin:$d('#post-pin').checked,body:$d('#post-desc').value.trim()};
  const fin=ms=>{if(ms.length)item.media=ms;NEWS.unshift(item);closeM('modal-post');renderAll();renderDash();setPanel('posts');toast('اتنشر ✓')};
  if(postMedia.length){Promise.all(postMedia.map(m=>new Promise(res=>{const r=new FileReader();r.onload=()=>res({k:m.k,src:r.result});r.onerror=()=>res(null);r.readAsDataURL(m.f)}))).then(ms=>fin(ms.filter(Boolean)))}else fin([]);
  return;
 }
 else{const k=postType==='audio'?'audio':(postType==='video'?'video':'pdf');
  item={id:uid('l'),s:postAud==='admins'?'admins':(postAud==='all'?'all':ps),adm:postAud==='admins'?1:0,t,k,pin:$d('#post-pin').checked,col:Math.floor(Math.random()*4),sz:'1.2 ميجا',dur:k==='pdf'?'':'0:10',pg:k==='pdf'?10:0};
  if(postObj){item.blob=postObj;item.sz=fsz(postObj.size);item.real=1;if(k==='video')mkPoster(item);if(k==='audio'&&recDur)item.dur=fmt(recDur)}
  LIB.unshift(item)}
 closeM('modal-post');renderAll();renderDash();setPanel(postType==='news'?'posts':'library');toast('اتنشر ✓');
}
function mkPoster(item){try{const u=URL.createObjectURL(item.blob),v=document.createElement('video');v.muted=true;v.preload='auto';v.src=u;v.onloadeddata=()=>{v.currentTime=Math.min(1,(v.duration||2)/2)};v.onseeked=()=>{try{const c=document.createElement('canvas');c.width=320;c.height=Math.round(320*v.videoHeight/v.videoWidth)||180;c.getContext('2d').drawImage(v,0,0,c.width,c.height);item.poster=c.toDataURL('image/jpeg',.7);item.dur=fmt(Math.round(v.duration||0));renderAll();renderDash()}catch(e){}URL.revokeObjectURL(u)}}catch(e){}}
const profileIcons={
 basic:'<circle cx="12" cy="8" r="4"/><path d="M4 21v-2a8 5 0 0 1 16 0v2"/>',
 contact:'<path d="M5 4h4l2 5-2.5 1.5a12 12 0 0 0 6 6L16 14l5 2v4a2 2 0 0 1-2 2A17 17 0 0 1 3 6a2 2 0 0 1 2-2z"/>',
 family:'<circle cx="7" cy="7" r="3"/><circle cx="17" cy="7" r="3"/><path d="M2 20v-3a5 5 0 0 1 8-4m12 7v-3a5 5 0 0 0-8-4"/><circle cx="12" cy="16" r="2"/><path d="M8 22a4 3 0 0 1 8 0"/>',
 notes:'<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M8 8h8m-8 4h8m-8 4h5"/>'
};
function profileIcon(k){return `<svg aria-hidden="true" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${profileIcons[k]}</svg>`}
function profileRow(label,value,phone=false){
 const dial=phone?String(value||'').replace(/[ ()-]/g,''):'';
 const actions=/^\+?[0-9]{7,}$/.test(dial)?`<a class="dprofile-phone" href="tel:${dial}" aria-label="اتصال">${profileIcon('contact')}</a><button type="button" class="dprofile-phone" data-profile-copy aria-label="نسخ الرقم">${copyIcon()}</button>`:'';
 return `<div class="dprofile-row"><div><dt>${label}</dt><dd ${phone?'dir="auto"':''}>${value||'—'}</dd></div>${actions}</div>`;
}
function profileSection(title,icon,rows){return `<section class="dprofile-sec" data-profile-section="${icon}"><h3>${profileIcon(icon)}${title}</h3><dl>${rows.join('')}</dl></section>`}
function profileBody(m,admin){
 const stage=m.s?m.s==='all'?'كل المراحل':DST[m.s]||SNAME[m.s]||m.s:'—';
 const role=m.r||m.role;
 const roleLabel=role==='stage'?(m.g==='f'?'شفتان':'قائد'):admin?admRole(m):'عضو';
 const age=dAge(m.bd);
 return `<div class="dprofile">
 <header class="dprofile-head">${admin?pho(m):avMarkup(m.n,m.photo,'pho')}<div><strong>${admin?ttl(m):''}${m.n}</strong><div class="dprofile-tags">${m.id?`<span dir="ltr">${m.id}</span>`:''}<span>${stage}</span><span>${roleLabel}</span></div></div></header>
 <div class="dprofile-card"><div class="qrbox">${qrSVG(admin?adminMe(m):{n:m.n,s:stage,i:m.id})}</div><span>${admin?'كارت الأدمن':'كارت العضو'}</span></div>
 ${profileSection('البيانات الأساسية','basic',[profileRow('الاسم الكامل',m.n),profileRow('النوع',m.g==='f'?'بنت':'ولد'),profileRow('تاريخ الميلاد',dDate(m.bd)),profileRow('السن',age==='—'?age:age+' سنة'),profileRow('المرحلة',stage)])}
 ${profileSection('التواصل','contact',[profileRow('الموبايل',m.phone,true),...(admin?[]:[profileRow('العنوان',m.addr)])])}
 ${admin?'':profileSection('ولي الأمر','family',[profileRow('اسم الأب',m.dad),profileRow('رقم الأب',m.dadPh,true),profileRow('اسم الأم',m.mom),profileRow('رقم الأم',m.momPh,true)])+profileSection('ملاحظات','notes',[profileRow('ملاحظات',m.notes)])}
 </div>`;
}
document.addEventListener('click',e=>{const copy=e.target.closest('[data-profile-copy]');if(copy)copyText(copy.closest('.dprofile-row').querySelector('dd').textContent)});
function openMember(id){
 const m=MEMBERS.find(x=>x.id===id);if(!m)return;mdCur=m;const delb=$d('#md-del');if(delb)delb.style.display=(m.r==='member'&&(isSup()||(isAdm()&&stageKey(m.s)===stageKey(me&&me.s))))?'':'none';
 /* a row that is not a plain member must never lead to the member form */
 const plain=m.r==='member';const edb=$d('#md-edit');if(edb)edb.style.display=plain?'':'none';
 const reb=$d('#md-reissue');if(reb)reb.style.display=(isSup()&&m.tok)?'':'none';
 $d('#md-body').innerHTML=profileBody(m,!plain)+((isSup()&&m.tok)?'<button class="dbtn ghost" id="md-reissue" style="margin-top:14px;width:100%">إعادة إصدار الكارت</button>':'');
 $d('#md-body').scrollTop=0;
 openM('modal-member');try{wireCopy($d('#md-body'))}catch(e){}
}
function openForm(m){
 editId=m?m.id:null;fillStageSel($d('#mf-stage'),false,m?m.s:null);
 $d('#mf-title').textContent=m?'تعديل بيانات العضو':'عضو جديد';
 $d('#mf-name').value=m?m.n:'';segSet('mf-g',m?m.g:'m');$d('#mf-bd').value=m?m.bd||'':'';syncBY('mf');
 $d('#mf-phone').value=m?m.phone||'':'';
 $d('#mf-join').value=m?m.join||'':new Date().toISOString().slice(0,10);
 $d('#mf-dad').value=m?m.dad||'':'';$d('#mf-dadph').value=m?m.dadPh||'':'';
 $d('#mf-mom').value=m?m.mom||'':'';$d('#mf-momph').value=m?m.momPh||'':'';
 $d('#mf-addr').value=m?m.addr||'':'';$d('#mf-notes').value=m?m.notes||'':'';
 syncPhoneNote();
 try{wireCopy($d('#modal-form'))}catch(e){}openM('modal-form');setTimeout(()=>$d('#mf-name').focus(),260);
}
function syncPhoneNote(){const el=$d('#mf-phone-note'),st=$d('#mf-stage');if(!el||!st)return;el.textContent=st.value==='a'?'(اختياري للأشبال)':''}
function saveMember(){
 const n=$d('#mf-name').value.trim();
 if(!n){toast('اكتب اسم العضو',1);$d('#mf-name').focus();return}
 const ph=$d('#mf-phone').value.trim(),dph=$d('#mf-dadph').value.trim(),mph=$d('#mf-momph').value.trim();
 if(!dph&&!mph){toast('لازم رقم واحد على الأقل من أولياء الأمور: الأب أو الأم',1);$d('#mf-dadph').focus();return}
 const v={n:n,g:segGet('mf-g')||'m',bd:$d('#mf-bd').value,phone:$d('#mf-phone').value.trim(),join:$d('#mf-join').value,dad:$d('#mf-dad').value.trim(),dadPh:$d('#mf-dadph').value.trim(),mom:$d('#mf-mom').value.trim(),momPh:$d('#mf-momph').value.trim(),addr:$d('#mf-addr').value.trim(),notes:$d('#mf-notes').value.trim()};
 if(editId){const m=MEMBERS.find(x=>x.id===editId);if(m&&!m.uid){toast('العضو ده مش متسجل على السيرفر، مفيش حفظ',1);return}if(m){Object.assign(m,v);if(isSup())m.s=$d('#mf-stage').value||m.s}toast('اتحفظ ✓')}
 else{MEMBERS.push(Object.assign({id:'SC-'+(1048+MEMBERS.length),s:$d('#mf-stage').value||'k'},v));toast('العضو اتضاف ✓')}
 closeM('modal-form');renderDash();setPanel('members');
}
/* wire dashboard */
function dmenu(open){const dn=$d('#dnavm'),bd=$d('#dnavm-bd'),mb=$d('#dmenu-btn');if(!dn)return;dn.classList.toggle('open',!!open);if(bd)bd.classList.toggle('show',!!open);document.body.classList.toggle('dmenu-open',!!open);if(mb)mb.setAttribute('aria-expanded',open?'true':'false')}
if($d('#dmenu-btn'))D2('#dmenu-btn','click',()=>dmenu(!$d('#dnavm').classList.contains('open')));
if($d('#dnavm-bd'))D2('#dnavm-bd','click',()=>dmenu(false));
if($d('#dnavm-x'))D2('#dnavm-x','click',()=>dmenu(false));
if($d('#dnavm-back'))D2('#dnavm-back','click',()=>{dmenu(false);go('profile')});
window.addEventListener('keydown',e=>{if(e.key==='Escape'&&$d('#dnavm')&&$d('#dnavm').classList.contains('open'))dmenu(false)});
$$d('[data-panel]').forEach(b=>{if(b.classList.contains('dnav-btn')||b.closest('.dnavm'))b.addEventListener('click',()=>{setPanel(b.dataset.panel);if(b.closest('.dnavm'))dmenu(false)})});
$$d('[data-pub]').forEach(b=>b.addEventListener('click',()=>openPublish(b.dataset.pub)));
$$d('[data-close]').forEach(b=>b.addEventListener('click',()=>closeM(b.dataset.close)));
D2('#dash-back','click',()=>go('profile'));
const od=$('#open-dash');if(od)od.addEventListener('click',()=>go('dash'));
D2('#dash-new-member','click',()=>openForm(null));
D2('#md-del','click',()=>{
 const m=mdCur;if(!m)return;
 /* the rules decide this, not the button: a stage admin may remove a plain
    member of their own stage, the owner and super admins may remove anyone
    but the owner's own row */
 const sup=isSup(), own=!!(me&&m.id===me.i);
 const canDel=!!m.uid&&!own&&(sup?(m.r!=='owner'):(isAdm()&&m.r==='member'&&stageKey(m.s)===stageKey(me&&me.s)));
 if(!canDel){toast(sup?'مش هينفع يمسح الصف ده':'تقدر تشيل أعضاء مرحلتك بس',1);return}
 closeM('modal-member');
 delT={kind:'mem',id:m.id};
 const nm=$d('#del-name');if(nm)nm.textContent=m.n||'';
 openM('modal-del');
});
D2('#md-edit','click',()=>{const m=mdCur;closeM('modal-member',true);if(!m)return;openForm(m);
 setTimeout(()=>{const f=(sel,v)=>{const e=document.querySelector(sel);if(e&&v!=null&&v!=='')e.value=unesc(v)};
  f('#mf-name',m.n);f('#mf-phone',m.phone);f('#mf-bd',m.bd);f('#mf-join',m.join);
  f('#mf-dad',m.dad);f('#mf-dadph',m.dadPh);f('#mf-mom',m.mom);f('#mf-momph',m.momPh);
  f('#mf-addr',m.addr);f('#mf-notes',m.notes);syncBY('mf');
  const st=document.querySelector('#mf-stage');if(st&&m.s)st.value=m.s;
  const g=document.querySelector('#mf-g');if(g&&m.g){g.querySelectorAll('[data-g]').forEach(b=>b.classList.toggle('on',b.dataset.g===m.g))}
 },80)});
D2('#mf-save','click',()=>saveMember());
D2('#post-send','click',()=>sendPost());
D2('#post-type','click',e=>{const b=e.target.closest('button[data-t]');if(b)setPostType(b.dataset.t)});
window.addEventListener('resize',()=>{const mp=$d('#modal-post');if(mp&&mp.classList.contains('show'))segIndPos()});

D2('#post-drop','click',()=>$d('#post-file').click());
D2('#post-stage','change',()=>setAud(postAud));
D2('#ov-members','keydown',e=>{if(e.key==='Enter'||e.key===' '){const r=e.target.closest('[data-mid]');if(r){e.preventDefault();openMember(r.dataset.mid)}}});
D2('#ov-members','click',e=>{const r=e.target.closest('[data-mid]');if(r)openMember(r.dataset.mid)});
D2('#post-aud','click',e=>{const b=e.target.closest('button[data-a]');if(b)setAud(b.dataset.a)});
D2('#post-media-drop','click',()=>$d('#post-media').click());
D2('#post-media','change',e=>{[...e.target.files].forEach(f=>{const k=f.type.indexOf('video/')===0?'video':(f.type.indexOf('image/')===0?'image':null);if(!k)return;postMedia.push({k,f,name:f.name,url:k==='image'?URL.createObjectURL(f):''})});e.target.value='';renderPostMedia()});
D2('#post-media-thumbs','click',e=>{const b=e.target.closest('button[data-pm]');if(!b)return;const m=postMedia[+b.dataset.pm];if(m&&m.url)URL.revokeObjectURL(m.url);postMedia.splice(+b.dataset.pm,1);renderPostMedia()});
/* any video the phone can produce: the browser's MIME first, the extension when the MIME is empty
   (a phone hands us .mkv/.mts/.3gp with no type at all, and that must not be refused) */
const VID_EXT=/\.(mp4|m4v|mov|webm|mkv|avi|mts|m2ts|3gp|3g2|ogv|ogg|wmv|flv|mpg|mpeg|ts|asf|divx)$/i;
const AUD_EXT=/\.(m4a|mp3|aac|wav|ogg|oga|opus|flac|weba|amr|3ga)$/i;
const MAX_UP=100*1024*1024, MAX_TRANS=40*1024*1024;
D2('#post-file','change',e=>{const f=e.target.files[0];if(!f)return;
 const isVid=f.type.indexOf('video/')===0||VID_EXT.test(f.name);
 const isAud=f.type.indexOf('audio/')===0||AUD_EXT.test(f.name);
 if(postType==='file'&&!(f.type==='application/pdf'||/\.pdf$/i.test(f.name))){toast('اختار ملف PDF بس',1);e.target.value='';return}
 if(postType==='video'&&!isVid){toast('اختار ملف فيديو بس',1);e.target.value='';return}
 if(postType==='audio'&&!isAud){toast('اختار ملف صوتي أو سجّل بالمايك',1);e.target.value='';return}
 if(f.size>MAX_UP){toast('الملف '+fsz(f.size)+' — أكبر من '+fsz(MAX_UP)+' والخطة مش هتقبله. قصّره أو صغّره الأول',1);e.target.value='';return}
 if(f.size>MAX_TRANS)toast('الملف '+fsz(f.size)+': هيتشغّل بحجمه الأصلي لأن أكبر من حد التحويل، ممكن يتقل شوية');
 postFile=f.name;postObj=f;if(postType==='audio'){recDur=0;recShow(f);return}$d('#post-file-name').textContent=f.name;if(postType==='video')vidPrev(f)});
D2('#mem-search','input',renderMembers);
if($d('#mf-stage'))D2('#mf-stage','change',syncPhoneNote);
D2('#mem-list','click',e=>{const r=e.target.closest('[data-mid]');if(r)openMember(r.dataset.mid)});
D2('#mem-list','keydown',()=>{});
document.addEventListener('keydown',e=>{if(e.key==='Escape')$$d('.modal.show').forEach(m=>closeM(m.id))});
function syncCaptain(){
 const cap=!!(me&&(['stage','super','owner'].includes(me.r)));
 const bl=$('#cap-block');if(bl)bl.style.display=cap?'flex':'none';
 const ct=$('#prof-cap');if(ct){ct.style.display=cap?'inline-block':'none';ct.textContent=me.r==='owner'?bigRole('owner',gOf(me)):(me.r==='super'?bigRole('super',gOf(me)):lw(gOf(me)))}
 const t=$('#cap-title');if(t)t.textContent=me.r==='owner'?bigRole('owner',gOf(me)):(me.r==='super'?(gOf(me)==='f'?'الأدمن الكبيرة':'الأدمن الكبير'):stageRole(gOf(me),me.s||'كشافة'));
 const cs=$('#cap-sub');if(cs)cs.textContent=isSup()?'تدير كل المراحل والأدمنز':'عندك صلاحية النشر وإدارة الأعضاء';
}
const _goDash=go;
go=function(r,push){const out=_goDash(r,push);if(r==='dash'){applyRole();renderDash();setPanel('ov')}return out};


/* ===== offline storage (IndexedDB) ===== */
let _db=null;const MEMDB={};
function idb(){return new Promise((ok,no)=>{if(_db)return ok(_db);try{const r=indexedDB.open('scouts-dl',1);r.onupgradeneeded=()=>r.result.createObjectStore('f');r.onsuccess=()=>{_db=r.result;ok(_db)};r.onerror=()=>no(r.error)}catch(e){no(e)}})}
async function dbPut(k,v){try{const d=await idb();await new Promise((ok,no)=>{const t=d.transaction('f','readwrite');t.objectStore('f').put(v,k);t.oncomplete=ok;t.onerror=()=>no(t.error)})}catch(e){MEMDB[k]=v}}
async function dbGet(k){try{const d=await idb();return await new Promise((ok,no)=>{const r=d.transaction('f').objectStore('f').get(k);r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error)})}catch(e){return MEMDB[k]}}
async function dbDel(k){try{const d=await idb();await new Promise(ok=>{const t=d.transaction('f','readwrite');t.objectStore('f').delete(k);t.oncomplete=ok})}catch(e){delete MEMDB[k]}}
async function dbKeys(){try{const d=await idb();return await new Promise(ok=>{const r=d.transaction('f').objectStore('f').getAllKeys();r.onsuccess=()=>ok(r.result)})}catch(e){return Object.keys(MEMDB)}}
/* delete for the confirmed «حذف»: unlike dbDel it never swallows a failure. True only when the store was read
   back and the key is not there (and no in-memory fallback copy is left); any error, abort or stall is false */
async function dbDelStrict(k){
 const limit=new Promise((_,no)=>setTimeout(()=>no(new Error('timeout')),8000));
 const work=(async()=>{
  const wasMem=Object.prototype.hasOwnProperty.call(MEMDB,k);delete MEMDB[k];
  let d;try{d=await idb()}catch(e){return wasMem&&!(k in MEMDB)}
  await new Promise((ok,no)=>{const t=d.transaction('f','readwrite');t.objectStore('f').delete(k);t.oncomplete=ok;t.onerror=()=>no(t.error||new Error('tx'));t.onabort=()=>no(t.error||new Error('abort'))});
  const left=await new Promise((ok,no)=>{const r=d.transaction('f').objectStore('f').getKey(k);r.onsuccess=()=>ok(r.result);r.onerror=()=>no(r.error)});
  return left===undefined&&!(k in MEMDB);
 })();
 return Promise.race([work,limit]);
}
function b2blob(b64,type){const bin=atob(b64),u=new Uint8Array(bin.length);for(let i=0;i<bin.length;i++)u[i]=bin.charCodeAt(i);return new Blob([u],{type})}
/* a cover we already built is remembered, so home can show it without loading
   pdf.js at all (the heavy part only runs on the library page) */
function coverCacheGet(id){try{const m=JSON.parse(localStorage.getItem('scouts-covers')||'{}');return m[id]||''}catch(e){return ''}}
function coverCachePut(id,url){try{const m=JSON.parse(localStorage.getItem('scouts-covers')||'{}');m[id]=url;const k=Object.keys(m);while(k.length>6)delete m[k.shift()];localStorage.setItem('scouts-covers',JSON.stringify(m))}catch(e){}}
/* the cover and the reader both need the same file: keep the last few in memory
   instead of downloading the same PDF twice (capped, oldest goes first) */
const PDC=new Map();let PDCB=0;
async function pdfBlob(l){
 if(PDC.has(l.id))return PDC.get(l.id);
 const b=await srcBlob(l);
 try{if(b&&b.size<8e6){while((PDC.size>=2||PDCB+b.size>8e6)&&PDC.size){const k=PDC.keys().next().value;PDCB-=PDC.get(k).size||0;PDC.delete(k)}PDC.set(l.id,b);PDCB+=b.size}}catch(e){}
 return b;
}
/* a refused PDF can stay in the browser's own cache as an error page: always ask for a fresh copy */
function freshURL(l){const u=l.url;if(!u||l.k!=='pdf')return u;return u+(u.indexOf('?')>-1?'&':'?')+'_='+Date.now()}
/* a video is stored as the same 720p copy the player streams (playUrl), never the original
   upload: the phone keeps a few MB instead of a hundred, and it plays offline exactly like online */
function dlURL(l){return l.k==='video'?itemPlayUrl(l):freshURL(l)}
async function srcBlob(l){if(l.blob)return l.blob;if(l.url){let r;try{r=await fetch(dlURL(l),{cache:'no-store'})}catch(e){window.__netfail=true;throw e}/* any HTTP answer means the connection is back: clear the offline flag before judging the status */window.__netfail=false;if(!r.ok)throw new Error('fetch');const b=await r.blob();if(l.k==='pdf'&&(await b.slice(0,5).text())!=='%PDF-')throw new Error('notpdf');return b}const x=SAMPLE[l.k];return b2blob(x.d,x.t)}
/* the storage provider answers a blocked file with a JSON error page: check the
   first bytes so that page is never opened or rendered as the document */
async function pdfOK(l){try{if(l.blob)return (await l.blob.slice(0,5).text())==='%PDF-';if(!l.url)return true;const r=await fetch(freshURL(l),{cache:'no-store'});if(!r.ok)return false;const rd=r.body&&r.body.getReader?r.body.getReader():null;if(!rd)return (await (await r.blob()).slice(0,5).text())==='%PDF-';const c=await rd.read();try{rd.cancel()}catch(e){}const v=c&&c.value;return !!v&&v.length>=5&&String.fromCharCode(v[0],v[1],v[2],v[3],v[4])==='%PDF-'}catch(e){return false}}
function extOf(l){if(l.blob&&l.blob.name)return l.blob.name.split('.').pop();
 /* only the f_mp4 copy is an mp4: a clip too big to transform comes down as uploaded, and
    its own extension is in the URL (mov, mkv, avi) */
 if(l.url&&l.k==='video'&&l.url.indexOf('f_mp4')>-1)return 'mp4';
 if(l.url){const m=/\.([a-z0-9]{2,4})(?:\?|$)/i.exec(l.url);if(m)return m[1]}return SAMPLE[l.k]?SAMPLE[l.k].e:'bin'}
dbKeys().then(k=>{DL=new Set(k);dlReady=true;renderAll();if(VIEW)renderView();renderDash()}).catch(()=>{dlReady=true;renderAll()});
/* ===== item page ===== */
let VIEW=null,viewUrl=null,viewTok=0;
const VKIND={pdf:'ملف PDF',video:'فيديو',audio:'صوتية'};
const IPLAY='<svg viewBox="0 0 24 24" fill="currentColor" stroke="currentColor" stroke-width="2.2" stroke-linejoin="round"><path d="M7 4.5l12 7.5-12 7.5z"/></svg>',IDL='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4v11M7 11l5 5 5-5M5 20h14"/></svg>',IOPEN='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4"/></svg>';
function posterOf(l){if(l.poster)return l.poster;try{const c=document.createElement('canvas');c.width=480;c.height=270;const x=c.getContext('2d'),g=x.createLinearGradient(0,0,480,270),P=[['#4a3d99','#2d2563'],['#d9b25a','#a97f2a'],['#2f7f86','#1d4e63'],['#c4566a','#7d2f55']][l.col||0];g.addColorStop(0,P[0]);g.addColorStop(1,P[1]);x.fillStyle=g;x.fillRect(0,0,480,270);return c.toDataURL('image/jpeg',.8)}catch(e){return''}}
function openView(id){const l=LIB.find(x=>x.id===id);if(!l)return;VIEW=l;go('view');renderView()}
async function mediaUrl(l){if(viewUrl){URL.revokeObjectURL(viewUrl);viewUrl=null}if(l.url&&!DL.has(l.id))return l.k==='pdf'?freshURL(l):(l.k==='video'?itemPlayUrl(l):l.url);let b=DL.has(l.id)?(await dbGet(l.id)):null;
 /* a saved copy that is not really a PDF (an old error page) is thrown away and fetched again */
 if(b&&l.k==='pdf'&&(await b.slice(0,5).text())!=='%PDF-'){await dbDel(l.id);DL.delete(l.id);b=null}
 if(!b)b=await srcBlob(l);viewUrl=URL.createObjectURL(b);return viewUrl}
async function renderView(){
 const l=VIEW;if(!l)return;const tok=++viewTok,dl=dlReady&&DL.has(l.id);
 $('#v-kind').textContent=VKIND[l.k];
 let media='';
 if(l.k==='video')media=`<div class="vmedia"><video id="v-el" controls playsinline preload="none" poster="${posterOf(l)}"></video></div>`;
 else if(l.k==='audio')media=`<div class="apl" id="apl"><button class="spd" id="ap-spd">1x</button><div class="ahead"><div class="acov"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 18V6l10-2v11"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="16.5" cy="15" r="2.5"/></svg></div><div><b>${prettyT(l)||kindName(l)}</b><small>صوت${l.sz?' · '+l.sz:''}</small></div></div><div class="wave" id="ap-wave">${Array.from({length:44},(_,i)=>`<i style="height:${14+Math.round(Math.abs(Math.sin(i*1.7)*Math.cos(i*.45))*46)}px"></i>`).join('')}<u id="ap-dot"></u></div><div class="tm"><span id="ap-cur">0:00</span><span id="ap-dur">${l.dur||'0:00'}</span></div><div class="ctl"><button class="apsk" id="ap-b">-10</button><button class="big" id="ap-btn"></button><button class="apsk" id="ap-f">+10</button></div><audio id="v-el" preload="metadata"></audio></div>`;
 else media=l.coverURL?`<div class="vmedia pdfv" style="background:#fff;padding:10px"><img src="${l.coverURL}" alt="" style="width:100%;display:block;border-radius:14px"></div>`:`<div class="vmedia pdfv"><div class="pp"><b></b><u></u><u></u><u></u><u></u><u></u><u></u></div></div>`;
 const primary=l.k==='pdf'?`<button class="btn pri" id="v-play">${IOPEN}<span>افتح الآن</span></button>`:`<button class="btn pri" id="v-play">${IPLAY}<span>شغّل الآن</span></button>`;
 const down=!dlReady?`<button class="btn" id="v-dl" disabled><span>بنتحقق من التنزيلات…</span></button>`:(dl&&l.k==='video'?`<button class="btn dangerb" id="v-del"><span style="display:flex;align-items:center;gap:6px"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v6M14 11v6"/></svg>حذف</span></button>`:dl?`<button class="btn done" id="v-dl" disabled><span style="display:flex;align-items:center;gap:6px">✓ محمّل على موبايلك</span></button>`:`<button class="btn dlprog" id="v-dl"><i></i><span>${IDL}<b style="font-weight:700">تحميل</b></span></button>`);
 const off=(typeof navigator!=='undefined'&&navigator.onLine===false)||window.__netfail===true;
 const note=(l.k==='pdf'&&l.coverFail)?'الملف مش متاح دلوقتي، جرّب تاني بعد شوية.':(!dlReady?'بنتحقق من التنزيلات…':((off&&!dl)?'الملف ده مش محمّل على موبايلك، محتاج نت عشان يفتح. حمّله وانت متصل وهيفتح من غير نت.':''));
 const K=skey(me&&me.s);const more=filt(LIB,K).filter(x=>x.id!==l.id).slice(0,4);
 $('#v-body').innerHTML=media+`<div class="vtitle">${prettyT(l)||kindName(l)}</div><div class="vmeta"><span class="vchip">${KIND[l.k]}</span><span class="vchip">${l.sz||''}</span>${l.dur?`<span class="vchip">${l.dur}</span>`:''}${l.pg?`<span class="vchip">${l.pg} صفحة</span>`:''}<span class="vchip">${SNAME[l.s]}</span>${dl?'<span class="vchip ok">بدون نت ✓</span>':''}</div><div class="vact">${primary}${down}</div>${note?`<div class="vnote">${note}</div>`:""}${dl&&l.k==='video'?'<div id="v-conf"></div>':''}${dl&&l.k!=='video'?'<button class="vrm" id="v-rm">مسح التحميل من الموبايل</button>':''}`+(more.length?`<div class="sec-title" style="margin-top:6px">كمان في المكتبة</div><div class="lgrid">${more.filter(x=>x.k!=='audio').map(x=>libCard(x)).join('')}</div><div class="astack">${more.filter(x=>x.k==='audio').map(x=>audioCardHTML(x)).join('')}</div>`:'');if(l.k==='pdf')pdfCoverURL(l).then(()=>patchCover(l));
 /* the box takes the clip's own shape: the poster gives it first, the video corrects it, so no
    empty strip is left beside a clip that is not 16:9 */
 if(l.k==='video'){const vm=document.querySelector('#v-body .vmedia'),el=document.getElementById('v-el');
  const fitR=(w,h)=>{if(vm&&w>0&&h>0){vm.style.aspectRatio=w+' / '+h;vm.classList.add('fit')}};
  if(el){el.addEventListener('loadedmetadata',()=>fitR(el.videoWidth,el.videoHeight));const p=posterOf(l);
   if(p){const im=new Image();im.onload=()=>fitR(im.naturalWidth,im.naturalHeight);im.src=p}}}
 const el=$('#v-el');
 if(el){const u=await mediaUrl(l);if(tok!==viewTok)return;el.src=u;
  /* a clip this browser cannot open says so in words instead of sitting there black */
  el.onerror=()=>{const vm=document.querySelector('#v-body .vmedia');
   if(vm&&!vm.querySelector('.vbad')){const d=document.createElement('div');d.className='vbad';
    /* the browser says it is offline and the clip is not saved here: that, not a broken clip, is why it will not play */
   const offNow=(typeof navigator!=='undefined'&&navigator.onLine===false)||window.__netfail===true;
   d.textContent=(offNow&&!DL.has(l.id))?'مفيش نت، والفيديو ده مش محمّل على موبايلك. اتصل بالنت أو حمّله وانت متصل وهيفتح من غير نت.':'الفيديو ده مش بيتفتح هنا. جرّب تحمّله وتشغّله من الموبايل، أو افتحه من التطبيق';vm.appendChild(d)}};}
 const IPAUSE='<svg viewBox="0 0 24 24" fill="currentColor"><path d="M6 4h4v16H6zM14 4h4v16h-4z"/></svg>';
 const pb=$('#v-play');
 const ab=$('#ap-btn');
 const sync=()=>{if(l.k==='pdf')return;const pl=el&&!el.paused&&!el.ended;pb.innerHTML=(pl?IPAUSE:IPLAY)+'<span>'+(pl?'إيقاف الآن':'شغّل الآن')+'</span>';if(ab)ab.innerHTML=pl?IPAUSE:IPLAY};
 if(l.k==='audio'&&el){const bars=[...$$('#ap-wave i')],wave=$('#ap-wave'),dot=$('#ap-dot');const upd=()=>{const d=el.duration&&isFinite(el.duration)?el.duration:0,p=d?el.currentTime/d:0;bars.forEach((b,i)=>b.classList.toggle('on',i<Math.round(p*bars.length)));if(dot)dot.style.left=(p*100)+'%';$('#ap-cur').textContent=fmt(el.currentTime);if(d)$('#ap-dur').textContent=fmt(d)};
  el.addEventListener('timeupdate',upd);el.addEventListener('loadedmetadata',upd);el.addEventListener('ended',()=>{el.currentTime=0;upd();sync()});
  const seek=e=>{const r=wave.getBoundingClientRect(),d=el.duration;if(!d)return;el.currentTime=Math.max(0,Math.min(1,(e.clientX-r.left)/r.width))*d;upd()};
  let dragging=false;
  wave.addEventListener('pointerdown',e=>{dragging=true;wave.classList.add('drag');try{wave.setPointerCapture(e.pointerId)}catch(x){}seek(e);e.preventDefault()});
  wave.addEventListener('pointermove',e=>{if(dragging)seek(e)});
  const drop=e=>{dragging=false;wave.classList.remove('drag')};
  wave.addEventListener('pointerup',drop);wave.addEventListener('pointercancel',drop);
  $('#ap-b').onclick=()=>{el.currentTime=Math.max(0,el.currentTime-10);upd()};$('#ap-f').onclick=()=>{el.currentTime=Math.min(el.duration||1e9,el.currentTime+10);upd()};
  const SP=[1,1.25,1.5,2];let si=0;const applySpd=()=>{el.defaultPlaybackRate=SP[si];el.playbackRate=SP[si]};
  applySpd();el.addEventListener('loadedmetadata',applySpd);el.addEventListener('play',()=>{if(el.playbackRate!==SP[si])applySpd()});
  $('#ap-spd').onclick=()=>{si=(si+1)%SP.length;applySpd();$('#ap-spd').textContent=SP[si]+'x'};
  ab.onclick=async()=>{if(el.paused||el.ended){try{await el.play()}catch(x){}}else el.pause();sync()}}
 if(el){['play','pause','ended'].forEach(ev=>el.addEventListener(ev,sync))}
 sync();
 pb.onclick=async()=>{if(l.k==='pdf'){openReader(l);return}if(!el)return;if(el.paused||el.ended){try{await el.play()}catch(x){}}else el.pause();sync()};
 const d=$('#v-dl');if(d&&!dl)d.onclick=()=>doDownload(l);
 /* the delete confirmation opens and closes in place: the player is never rebuilt, so a playing clip keeps playing */
 const vc=$('#v-conf'),vd=$('#v-del');
 const confOff=()=>{if(vc)vc.innerHTML='';if(vd)vd.setAttribute('aria-expanded','false')};
 if(vd&&vc)vd.onclick=()=>{
  if(vc.firstChild){confOff();return}
  vd.setAttribute('aria-expanded','true');
  vc.innerHTML='<div class="vconf"><b>تمسح التحميل المحفوظ على الموبايل؟</b><p>هيتمسح التحميل اللي بيشغّل الفيديو من غير نت. الفيديو نفسه هيفضل في المكتبة وتقدر تحمّله تاني. أي ملف نزّله المتصفح قبل كده مش بيتمسح من هنا.</p><div class="vconfb"><button class="btn dangerb" id="v-del-ok"><span>حذف</span></button><button class="btn" id="v-del-no"><span>إلغاء</span></button></div></div>';
  const no=$('#v-del-no'),ok=$('#v-del-ok');
  no.onclick=confOff;
  ok.onclick=async()=>{
   if(ok.disabled)return;ok.disabled=true;no.disabled=true;
   let gone=false;
   try{gone=await dbDelStrict(l.id)}catch(e){gone=false}
   /* the buttons never stay frozen, and success is only said after the store was read back */
   if(!gone){ok.disabled=false;no.disabled=false;toast('ماتمسحش، جرّب تاني',1);return}
   DL.delete(l.id);
   toast('اتمسح التحميل المحفوظ على الموبايل. أي ملف نزّله المتصفح مش بيتمسح من هنا');
   if(VIEW&&VIEW.id===l.id)renderView();renderAll()};
 };
 const rm=$('#v-rm');if(rm)rm.onclick=async()=>{await dbDel(l.id);DL.delete(l.id);toast('اتمسح من الموبايل');renderView();renderAll()};
}
async function doDownload(l){
 const d=$('#v-dl'),bar=d.querySelector('i'),lab=d.querySelector('b');let p=0;
 const t=setInterval(()=>{p=Math.min(95,p+9+Math.random()*9);bar.style.width=p+'%';lab.textContent='جاري التحميل '+Math.round(p)+'%'},110);
 let b;try{b=await savedOrFetch(l)}catch(e){clearInterval(t);toast((e&&e.message==='notpdf')?'الملف مش متاح دلوقتي، جرّب تاني':'مقدرتش أحمّل، اتأكد من النت',1);if(VIEW&&VIEW.id===l.id)renderView();return}await new Promise(r=>setTimeout(r,l.url?200:1300));clearInterval(t);
 await dbPut(l.id,b);DL.add(l.id);
 try{const u=URL.createObjectURL(b),a=document.createElement('a');a.href=u;a.download=unesc(prettyRaw(l))+'.'+extOf(l);document.body.appendChild(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(u),4000)}catch(e){}
 toast('اتحمّل على الموبايل ✓');if(VIEW&&VIEW.id===l.id)renderView();renderAll();
}
document.addEventListener('click',e=>{
 const lf=e.target.closest('[data-lf]');if(lf){libF=lf.dataset.lf;renderAll();return}
 if(e.target.closest('[data-del],[data-pin]'))return;
 const it=e.target.closest('[data-lid]');if(it&&!e.target.closest('#pg-dash')){openView(it.dataset.lid)}});
/* ===== delete (admin) ===== */
let delT=null;
document.addEventListener('click',e=>{const b=e.target.closest('[data-del]');if(!b)return;e.stopPropagation();const [kind,id]=b.dataset.del.split(':');const arr=kind==='news'?NEWS:(kind==='adm'?ADMINS:LIB);const o=arr.find(x=>x.id===id);if(!o)return;leaveAdminDetails(b);delT={kind,id};$d('#del-name').textContent=o.t||o.n;openM('modal-del')});
D2('#del-ok','click',async()=>{if(!delT)return;const arr=delT.kind==='news'?NEWS:(delT.kind==='adm'?ADMINS:LIB);const i=delT.kind==='mem'||delT.kind==='adm'?-1:arr.findIndex(x=>x.id===delT.id);if(i>-1)arr.splice(i,1);if(delT.kind==='lib'){await dbDel(delT.id);DL.delete(delT.id);if(VIEW&&VIEW.id===delT.id)VIEW=null}delT=null;closeM('modal-del');renderAll();renderDash();renderAdmins()});

/* ===== in-page audio recorder ===== */
let recMR=null,recCh=[],recTm=null,recSec=0,recUrl=null,recStm=null,recDur=0;
function recState(x){['idle','live','done'].forEach(k=>$d('#rec-'+k).style.display=k===x?'block':'none')}
function recReset(){try{if(recMR&&recMR.state!=='inactive'){recMR.onstop=null;recMR.stop()}}catch(e){}if(recStm){recStm.getTracks().forEach(t=>t.stop());recStm=null}clearInterval(recTm);if(recUrl){URL.revokeObjectURL(recUrl);recUrl=null}recDur=0;postObj=null;if($d('#rec-audio'))$d('#rec-audio').removeAttribute('src');if($d('#rec-idle'))recState('idle')}
/* the picked video plays right in the form, in its own shape: a portrait clip gets a tall frame,
   capped so it never fills the screen. The trash button sits on the frame and clears the pick. */
let vidUrl='';
function vidPrev(f){
 const w=$d('#post-vidprev');
 if(!w)return;
 if(vidUrl)URL.revokeObjectURL(vidUrl);
 vidUrl=URL.createObjectURL(f);
 w.innerHTML='<video src="'+vidUrl+'" controls playsinline preload="metadata"></video><button type="button" class="vpdel" aria-label="مسح الفيديو"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/></svg></button>';
 const v=w.querySelector('video');
 v.onloadedmetadata=()=>{if(v.videoWidth&&v.videoHeight)w.style.setProperty('--ar',String(v.videoWidth/v.videoHeight))};
 w.querySelector('.vpdel').onclick=ev=>{ev.preventDefault();ev.stopPropagation();clearVidPrev()};
 w.style.display='flex';
 const d=$d('#post-drop');if(d)d.style.display='none';
}
function clearVidPrev(){
 const w=$d('#post-vidprev');
 if(w){w.innerHTML='';w.style.display='none';w.style.removeProperty('--ar')}
 /* the pick is gone, so the label goes back to the empty form's wording */
 const n=$d('#post-file-name');if(n)n.textContent=postType==='video'?'اختار فيديو':(postType==='audio'?'اختار ملف صوتي':'اختار ملف');
 if(vidUrl){URL.revokeObjectURL(vidUrl);vidUrl=''}
 const d=$d('#post-drop');if(d)d.style.display='';
 const i=$d('#post-file');if(i)i.value='';
 postObj=null;postFile=null;
}
function recShow(f){if(recUrl)URL.revokeObjectURL(recUrl);recUrl=URL.createObjectURL(f);const a=$d('#rec-audio');a.src=recUrl;$d('#rec-info').textContent=(f.name||'تسجيل')+' · '+fsz(f.size)+' · اسمعه قبل ما تنشر';recState('done')}
async function recStart(){
 if(!navigator.mediaDevices||!navigator.mediaDevices.getUserMedia||typeof MediaRecorder==='undefined'){toast('المتصفح ده مش بيسجّل، ارفع ملف',1);return}
 try{recStm=await navigator.mediaDevices.getUserMedia({audio:true})}catch(e){toast(e&&e.name==='NotAllowedError'?'المايك مرفوض':'مفيش مايك');return}
 const types=['audio/webm;codecs=opus','audio/webm','audio/mp4','audio/ogg'];const mt=types.find(t=>MediaRecorder.isTypeSupported&&MediaRecorder.isTypeSupported(t))||'';
 recCh=[];recMR=mt?new MediaRecorder(recStm,{mimeType:mt}):new MediaRecorder(recStm);
 recMR.ondataavailable=e=>{if(e.data&&e.data.size)recCh.push(e.data)};
 recMR.onstop=()=>{clearInterval(recTm);const ty=(recMR.mimeType||mt||'audio/webm').split(';')[0];const ext=ty.includes('mp4')?'m4a':(ty.includes('ogg')?'ogg':'webm');const f=new File(recCh,'تسجيل.'+ext,{type:ty});if(recStm){recStm.getTracks().forEach(t=>t.stop());recStm=null}postObj=f;recDur=recSec;recShow(f);if(!$d('#post-title').value.trim())$d('#post-title').focus()};
 recSec=0;$d('#rec-time').textContent='0:00';recState('live');recMR.start();
 recTm=setInterval(()=>{recSec++;$d('#rec-time').textContent=fmt(recSec)},1000)}
D2('#rec-start','click',recStart);
D2('#rec-stop','click',()=>{if(recMR&&recMR.state!=='inactive')recMR.stop()});
D2('#rec-cancel','click',()=>{recReset();toast('اتلغى التسجيل',1)});
D2('#rec-again','click',()=>{recReset();recStart()});
D2('#rec-upload','click',()=>$d('#post-file').click());
D2('#rec-replace','click',()=>$d('#post-file').click());
D2('#rec-clear','click',recReset);

/* ===== roles & admins ===== */
const ADMINS=[]; /* filled from Firestore by cloud.js */
function adminMe(a){return{n:a.n,g:a.g,s:a.role==='stage'?(DST[a.s]||a.s||''):'كل المراحل',i:a.id,r:a.role==='stage'?'captain':a.role}}
function bigRole(r,g){return r==='owner'?(g==='f'?'المالكة':'المالك'):(g==='f'?'أدمن كبيرة':'أدمن كبير')}
function admRole(a){return a.role==='stage'?stageRole(gOf(a),DST[a.s]||a.s||''):bigRole(a.role,gOf(a))}
/* a local crop or the signed-in user's own photo only ever applies to the signed-in user's OWN card; everyone else shows their saved record photo */
function ownPh(a){try{return(a&&me&&me.i===a.id&&((typeof PH!=='undefined'&&PH&&PH[a.id])||me.photo))||''}catch(e){return ''}}
function pho(a,cls){return avMarkup(a.n,ownPh(a)||a.photo,'pho '+(cls||''))}
function canManage(a){if(!me)return false;if(a.id===me.i)return false;if(a.role==='owner')return false;return isSup()}
function applyRole(){if(!$d('#d-stage-lbl'))return;
 const sup=isSup(),r=me&&me.r;
 const g=gOf(me);
 const lbl=r==='owner'?bigRole('owner',g):(sup?(g==='f'?'الأدمن الكبيرة':'الأدمن الكبير'):stageRole(g,me.s||'كشافة'));
 $d('#d-stage-lbl').textContent=lbl;$d('#d-top-s').textContent=lbl;if($d('#dnavm-stage'))$d('#dnavm-stage').textContent=lbl;
 const t=sup?(g==='f'?'لوحة الأدمن الكبيرة':'لوحة الأدمن الكبير'):(g==='f'?'لوحة الشفتان':'لوحة القائد');$d('#d-top-t').textContent=t;$d('#d-side-sub').textContent=t;
 $d('#d-posts-t').textContent=sup?'كل المنشورات':'منشورات مرحلة '+(me.s||'كشافة');
 $d('#d-posts-s').textContent=sup?'اختار المرحلة اللي تنشر لها':'أي حاجة تنشرها هنا بتوصل لأعضاء '+(me.s||'كشافة')+' بس';
 $d('#post-sub').textContent=sup?'اختار المرحلة اللي هيوصلها':'بيوصل لأعضاء مرحلة '+(me.s||'كشافة')+' بس';
 $d('#mf-sub').textContent=sup?'اختار مرحلة العضو':'البيانات دي بتتسجل في مرحلة '+(me.s||'كشافة');
 /* the admins tab is for every admin, not the super admin only: a stage admin
    sees the admins of their own stage (the members query already brings their
    stage, and the rules refuse anything else) */
 const adm=!!(me&&me.r&&me.r!=='member');
 ['#nav-admins','#navm-admins'].forEach(x=>{$d(x).style.display=adm?'':'none'});
 if($d('#adm-new'))$d('#adm-new').style.display=sup?'':'none';
 $d('#dstagef').style.display=sup?'':'none';
 if($d('#dstagef-adm'))$d('#dstagef-adm').style.display=sup?'':'none';
 if(!sup)dSF='all';
 const pic=me&&ADMINS.find(a=>a.id===me.i);
 renderStageF();
}
/* the stage row exists twice: once above the panels (publishing, overview) and
   once inside the admins panel, under its heading. Both show the same choice. */
function renderStageF(){const html=[['all','كل المراحل'],['a','أشبال'],['k','كشافة'],['m','متقدم']].map(([k,t])=>`<button class="${k===dSF?'on':''}" data-sf="${k}">${t}</button>`).join('');['#dstagef','#dstagef-adm'].forEach(sel=>{const el=$d(sel);if(el)el.innerHTML=html})}
function pickStage(e){const b=e.target.closest('[data-sf]');if(!b)return;dSF=b.dataset.sf;renderStageF();renderDash();renderAdmins()}
D2('#dstagef','click',pickStage);D2('#dstagef-adm','click',pickStage);
function admActions(a){
 const ac=[`<button class="dbtn ghost" data-acard="${a.id}">الكارت</button>`,` <button class="dbtn ghost" data-aqr="${a.id}">QR PDF</button>`];
 if(canManage(a)||a.id===(me&&me.i))ac.push(`<button class="dbtn ghost" data-aedit="${a.id}">تعديل</button>`);
 /* removing an admin is the super admin's job: the rules allow it (isSup() with no
    further condition) and the delete writes the trash copy, the login and the card
    away with them. A stage admin never sees this button. */
 if(isSup()&&a.role!=='owner')ac.push(`<button class="ddel" data-del="adm:${a.id}" aria-label="مسح">${TRASH}</button>`);
 return ac.join('');
}
function admSummary(a){
 const age=dAge(a.bd);
 return `<div class="top2">${pho(a)}<div><b>${a.n}</b><span class="rtag ${a.role==='owner'?'own':(a.role==='super'?'gold':'')}">${admRole(a)}</span></div></div><div class="inf"><div class="kv"><div>ميلاده <b>${dDate(a.bd)}</b></div><div>السن <b>${age} سنة</b></div><div>الموبايل <b dir="ltr">${a.phone||'—'}</b></div></div><div class="qrs">${qrSVG(adminMe(a))}</div></div>`;
}
function admCard(a,i){
 return `<div class="acd" data-aprof="${a.id}" role="button" tabindex="0" aria-label="بيانات ${a.n}" style="animation-delay:${Math.min(i*50,250)}ms"><span class="acd-chev" aria-hidden="true"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M14 7l-5 5 5 5"/></svg></span>${admSummary(a)}<div class="acts">${admActions(a)}</div></div>`;
}
function openProf(a){
 if(!a)return;
 $d('#aprof-body').innerHTML=profileBody(a,true);
 $d('#aprof-body').closest('.mform').scrollTop=0;
 $d('#aprof-actions').innerHTML=admActions(a);
 openM('modal-aprof');
}
function renderAdmins(){if(!$d('#adm-list'))return;
 if(!isSup()){
  /* a stage admin's list holds their own stage and nothing else */
  const mine=ADMINS.filter(a=>a.role==='stage');
  $d('#adm-list').innerHTML=`<div class="ahd">أدمنز مرحلة ${me&&me.s?me.s:''} <em>${mine.length}</em></div><div class="agrid">${mine.map((a,i)=>admCard(a,i)).join('')||dem('لسه مفيش أدمنز للمرحلة دي','admins')}</div>`;
  return;
 }
 const sup=ADMINS.filter(a=>a.role!=='stage'),st=ADMINS.filter(a=>a.role==='stage');
 let i=0;
 /* two sections, each with its own heading and its own full-width grid, so the
    difference between the big admins and the stage admins is plain. A section
    that is empty says so instead of disappearing. */
 if(dSF==='all'){
  const sec=(t,arr)=>`<div class="ahd">${t} <em>${arr.length}</em></div><div class="agrid">${arr.map(a=>admCard(a,i++)).join('')||dem('مفيش أدمنز هنا لسه','admins')}</div>`;
  $d('#adm-list').innerHTML=sec('الأدمنز الكبار',sup)+sec('أدمنز المراحل',st);
  return;
 }
 const f=st.filter(a=>a.s===dSF);
 $d('#adm-list').innerHTML=`<div class="ahd">أدمنز مرحلة ${DST[dSF]} <em>${f.length}</em></div><div class="agrid">${f.map(a=>admCard(a,i++)).join('')||dem('لسه مفيش أدمنز للمرحلة دي','admins')}</div>`}
let admEdit=null,admPhoto='';
function setAdmPhoto(u){admPhoto=u||'';const e=$d('#adm-photo');e.style.backgroundImage=u?`url(${u})`:'';e.textContent=u?'':(($d('#adm-name').value.trim()[0])||'+')}
function openAdm(a){
 admEdit=a||null;$d('#adm-title').textContent=a?'تعديل الأدمن':'أدمن جديد';
 $d('#adm-name').value=a?unesc(a.n):'';segSet('adm-g',a?a.g:'');syncBY('adm');$d('#adm-bd').value=a?a.bd||'':'';$d('#adm-phone').value=a?unesc(a.phone||''):'';
 $d('#adm-role').value=a&&a.role!=='stage'?'super':'stage';$d('#adm-stage').value=a&&a.role==='stage'?a.s:(dSF!=='all'?dSF:'k');
 $d('#adm-dadph').value=a?unesc(a.dadPh||''):'';$d('#adm-dadw').style.display=a?'none':'';
 const own=a&&a.role==='owner';$d('#adm-role').disabled=!!own||(a&&a.id===(me&&me.i));
 $d('#adm-stage-wrap').style.display=$d('#adm-role').value==='stage'?'':'none';
 setAdmPhoto(a?a.photo:'');syncBY('adm');try{wireCopy($d('#modal-adm'))}catch(e){}openM('modal-adm');setTimeout(()=>$d('#adm-name').focus(),260)}
D2('#adm-role','change',()=>{$d('#adm-stage-wrap').style.display=$d('#adm-role').value==='stage'?'':'none'});
D2('#adm-photo-btn','click',()=>$d('#adm-photo-file').click());
D2('#adm-photo','click',()=>$d('#adm-photo-file').click());
D2('#adm-photo-file','change',e=>{const f=e.target.files[0];e.target.value='';if(f)openCrop(f,u=>setAdmPhoto(u))});
D2('#adm-name','input',()=>{if(!admPhoto)$d('#adm-photo').textContent=$d('#adm-name').value.trim()[0]||'+'});
D2('#adm-new','click',()=>openAdm(null));
D2('#adm-save','click',()=>{saveAdmin(admEdit,admPhoto)});
/* the card circle shows what the app shows: the user's own saved crop on this phone first (PH), otherwise the same face-centred thumbnail the avatars use, just larger */
function cardPhotoURL(a){
 let u='';try{u=ownPh(a)||a.photo||''}catch(e){u=a.photo||''}
 u=safePhoto(u)||'';if(!u)return '';
 return u.replace(/\/(image|video)\/upload\/(v\d+\/)/,'/$1/upload/c_thumb,g_face,w_480,h_480,q_auto/$2');
}
let acardA=null,acardReady=null;
function prepareCard(a){const save=$d('#acard-save'),share=$d('#acard-share');save.disabled=share.disabled=true;acardReady=null;cardPNG(a).then(b=>{if(acardA!==a)return;acardReady=new File([b],'كارت-'+a.n+'.png',{type:'image/png'});save.disabled=share.disabled=false}).catch(()=>{if(acardA===a)toast('مقدرتش أجهز صورة الكارت، جرّب تفتحه تاني',1)})}
function openCard(a){acardA=a;const m=adminMe(a);
 /* reissuing a card is the super admin's job: a new card means a new token and a
    new card document, and the rules allow that for the super admin only. */
 const rb=$d('#acard-reissue');
 if(rb)rb.style.display=(isSup()&&a&&a.tok&&a.role!=='owner')?'':'none';
 /* the card is drawn from the token on the member document: same shape every time,
    on any device, and nothing to store */
 $d('#acard-body').innerHTML=`<div class="bigcard"><div class="bh"><small>كشافة مارمينا وأبي سيفين</small></div>${pho(a)}<h3>${ttl(a)}${a.n}</h3><span class="rtag ${a.role==='owner'?'own':(a.role==='super'?'gold':'')}">${admRole(a)}</span><div class="qrbox">${qrSVG(m)}</div><div class="kv2"><span>ميلاده ${dDate(a.bd)}</span><span dir="ltr">${a.phone||''}</span></div></div>${a.role==='owner'?'<div class="meta" style="margin-top:12px;text-align:center;line-height:1.7">كارت المالك للتعريف — الدخول بالاسم والباسورد</div>':''}`;openM('modal-acard');prepareCard(a)}
D2('#acard-reissue','click',async()=>{
 const a=acardA;if(!a||!isSup()||!a.tok||a.role==='owner')return;
 if(!confirm('تعيد إصدار كارت '+unesc(a.n)+'؟ الكارت القديم هيبطل ويتعمل كارت وكلمة سر جداد.'))return;
 const b=$d('#acard-reissue');if(b)b.disabled=true;
 try{await reissueOne(a);toast('اتعمل كارت جديد، نزّل الكارت تاني');openCard(a);}
 catch(er){toast((er&&er.message)||'مقدرتش أعيد الإصدار',1);}
 if(b)b.disabled=false;
});
function cardPNG(a){return new Promise((res,rej)=>{
 const W=720,H=1040,c=document.createElement('canvas');c.width=W;c.height=H;const x=c.getContext('2d');
 x.fillStyle='#fffaf0';x.fillRect(0,0,W,H);const g=x.createLinearGradient(0,0,W,260);g.addColorStop(0,'#4a3d99');g.addColorStop(1,'#2d2563');x.fillStyle=g;x.fillRect(0,0,W,250);
 x.textAlign='center';x.direction='rtl';x.fillStyle='#fff';x.font='700 30px "Noto Kufi Arabic",sans-serif';x.fillText('كشافة مارمينا وأبي سيفين',W/2,80);
 const done=()=>{
  x.fillStyle='#2d2563';x.font='800 44px "Noto Kufi Arabic",sans-serif';x.fillText(ttl(a)+a.n,W/2,400);
  x.fillStyle='#7d5d14';x.font='700 26px "Noto Kufi Arabic",sans-serif';x.fillText(admRole(a),W/2,448);
  const qd=enc(adminMe(a));if(!qd){x.fillStyle='#2d2563';x.font='700 26px "Noto Kufi Arabic",sans-serif';x.fillText('الكارت مش جاهز',W/2,520)}else{const q=qrcode(0,'M');q.addData(qd);q.make();const n=q.getModuleCount(),Z=Math.floor(420/(n+4)),Q=Z*(n+4),ox=(W-Q)/2,oy=480;
  x.fillStyle='#fff';x.fillRect(ox-10,oy-10,Q+20,Q+20);x.fillStyle='#14274a';for(let yy=0;yy<n;yy++)for(let xx=0;xx<n;xx++)if(q.isDark(yy,xx))x.fillRect(ox+(xx+2)*Z,oy+(yy+2)*Z,Z,Z);
  x.fillStyle='#4b5470';x.font='600 26px "Noto Kufi Arabic",sans-serif';x.fillText('ميلاده: '+dDate(a.bd),W/2,oy+Q+60);x.direction='ltr';x.fillText(a.phone||'',W/2,oy+Q+104);}
  try{c.toBlob(b=>b?res(b):rej(new Error('empty image')),'image/png')}catch(e){rej(e)}};
 x.save();x.beginPath();x.arc(W/2,250,80,0,7);x.closePath();x.fillStyle='#fff';x.fill();x.clip();
 const cph=cardPhotoURL(a);if(cph){const im=new Image();im.crossOrigin='anonymous';let finished=false;const finish=ok=>{if(finished)return;finished=true;clearTimeout(timer);if(ok){const iw=im.naturalWidth||im.width,ih=im.naturalHeight||im.height,s=Math.max(160/iw,160/ih),dw=iw*s,dh=ih*s;x.drawImage(im,W/2-dw/2,250-dh/2,dw,dh)}x.restore();done()};const timer=setTimeout(()=>finish(false),8000);im.onload=()=>finish(true);im.onerror=()=>finish(false);im.src=cph}
 else{x.fillStyle='#4a3d99';x.fillRect(W/2-80,170,160,160);x.fillStyle='#fff';x.font='800 70px "Noto Kufi Arabic",sans-serif';x.fillText(a.n.trim()[0]||'',W/2,275);x.restore();done()}})}
async function cardFile(){const b=await cardPNG(acardA);return new File([b],'كارت-'+acardA.n+'.png',{type:'image/png'})}
/* ===== QR cards PDF export ===== */
let qrfCtx=null,logoIm=null,logoImG=null;
function loadJsPDF(){return new Promise((res,rej)=>{if(window.jspdf&&window.jspdf.jsPDF)return res();const s=document.createElement('script');s.src='https://cdnjs.cloudflare.com/ajax/libs/jspdf/2.5.1/jspdf.umd.min.js';s.onload=()=>res();s.onerror=()=>rej(new Error('cdn'));document.head.appendChild(s)})}
function loadLogo(bw){return new Promise(res=>{
 if(bw&&logoImG)return res(logoImG);if(!bw&&logoIm)return res(logoIm);
 const im=new Image();
 im.onload=()=>{logoIm=im;if(!bw)return res(im);
  const t=document.createElement('canvas');t.width=im.naturalWidth;t.height=im.naturalHeight;const tc=t.getContext('2d');tc.drawImage(im,0,0);
  try{const d=tc.getImageData(0,0,t.width,t.height),px=d.data;for(let i=0;i<px.length;i+=4){const g=Math.round(px[i]*.299+px[i+1]*.587+px[i+2]*.114);px[i]=px[i+1]=px[i+2]=g}tc.putImageData(d,0,0)}catch(e){}
  logoImG=t;res(t)};
 im.onerror=()=>res(null);im.src=LOGO})}
async function memberCardURL(m,bw){
 try{await Promise.all([document.fonts.load('800 42px "Noto Kufi Arabic"'),document.fonts.load('700 28px "Noto Kufi Arabic"'),document.fonts.load('600 24px "Noto Kufi Arabic"')])}catch(e){}
 const W=750,H=1110,c=document.createElement('canvas');c.width=W;c.height=H;const x=c.getContext('2d');
 const navy=bw?'#000':'#2d2563',gold=bw?'#000':'#7d5d14',mut=bw?'#000':'#4b5470';
 x.fillStyle=bw?'#fff':'#fffaf0';x.fillRect(0,0,W,H);
 const rr=(a,b,w,h,r)=>{x.beginPath();x.moveTo(a+r,b);x.arcTo(a+w,b,a+w,b+h,r);x.arcTo(a+w,b+h,a,b+h,r);x.arcTo(a,b+h,a,b,r);x.arcTo(a,b,a+w,b,r);x.closePath()};
 if(!bw){x.save();rr(16,16,W-32,H-32,36);x.clip();const g=x.createLinearGradient(0,16,W,214);g.addColorStop(0,'#4a3d99');g.addColorStop(1,'#2d2563');x.fillStyle=g;x.fillRect(16,16,W-32,198);x.restore()}
 x.lineWidth=6;x.strokeStyle=bw?'#000':'#2d2563';rr(16,16,W-32,H-32,36);x.stroke();
 x.textAlign='center';x.direction='rtl';
 x.fillStyle=bw?'#000':'#fff';x.font='700 30px "Noto Kufi Arabic",sans-serif';x.fillText('كشافة مارمينا وأبي سيفين',W/2,88);
 const lg=await loadLogo(bw);if(lg)x.drawImage(lg,W/2-72,118,144,144);
 const q=qrcode(0,'M');q.addData(enc({n:m.n,s:stageTxt(m),i:m.id}));q.make();const n=q.getModuleCount(),Z=Math.floor(430/(n+4)),Q=Z*(n+4),ox=(W-Q)/2,oy=310;
 x.fillStyle='#fff';x.fillRect(ox-14,oy-14,Q+28,Q+28);
 x.lineWidth=3;x.strokeStyle=bw?'#000':'#d8cba8';x.strokeRect(ox-14,oy-14,Q+28,Q+28);
 x.fillStyle=bw?'#000':'#14274a';
 for(let yy=0;yy<n;yy++)for(let xx=0;xx<n;xx++)if(q.isDark(yy,xx))x.fillRect(ox+(xx+2)*Z,oy+(yy+2)*Z,Z,Z);
 const y=oy+Q+92;
 x.fillStyle=navy;x.font='800 42px "Noto Kufi Arabic",sans-serif';x.fillText(m.n,W/2,y);
 x.fillStyle=gold;x.font='700 28px "Noto Kufi Arabic",sans-serif';x.fillText('الفريق: '+stageTxt(m),W/2,y+52);
 x.fillStyle=mut;x.font='600 24px "Noto Kufi Arabic",sans-serif';x.fillText('السن: '+dAge(m.bd)+' سنة',W/2,y+94);
 x.direction='ltr';x.fillText(m.id+(m.phone?' · '+m.phone:''),W/2,y+134);
 return c.toDataURL('image/jpeg',.95);
}
function admScope(){const k=isSup()?dSF:skey(me&&me.s);return ADMINS.filter(a=>k==='all'?true:(a.role==='stage'&&a.s===k)).slice().sort((a,b)=>(a.role==='stage'?1:0)-(b.role==='stage'?1:0)||a.n.localeCompare(b.n,'ar'))}
async function adminCardURL(a,bw){
 try{await Promise.all([document.fonts.load('800 40px "Noto Kufi Arabic"'),document.fonts.load('700 26px "Noto Kufi Arabic"'),document.fonts.load('600 22px "Noto Kufi Arabic"')])}catch(e){}
 const W=750,H=1110,c=document.createElement('canvas');c.width=W;c.height=H;const x=c.getContext('2d');
 const navy=bw?'#000':'#2d2563',gold=bw?'#000':'#7d5d14',mut=bw?'#000':'#4b5470';
 x.fillStyle='#fff';x.fillRect(0,0,W,H);if(!bw){x.fillStyle='#fffaf0';x.fillRect(0,0,W,H)}
 const rr=(a2,b2,w,h,r)=>{x.beginPath();x.moveTo(a2+r,b2);x.arcTo(a2+w,b2,a2+w,b2+h,r);x.arcTo(a2+w,b2+h,a2,b2+h,r);x.arcTo(a2,b2+h,a2,b2,r);x.arcTo(a2,b2,a2+w,b2,r);x.closePath()};
 if(!bw){x.save();rr(16,16,W-32,H-32,36);x.clip();const g=x.createLinearGradient(0,16,W,214);g.addColorStop(0,'#4a3d99');g.addColorStop(1,'#2d2563');x.fillStyle=g;x.fillRect(16,16,W-32,198);x.restore()}
 x.lineWidth=6;x.strokeStyle=bw?'#000':'#2d2563';rr(16,16,W-32,H-32,36);x.stroke();
 x.textAlign='center';x.direction='rtl';
 x.fillStyle=bw?'#000':'#fff';x.font='700 30px "Noto Kufi Arabic",sans-serif';x.fillText('كشافة مارمينا وأبي سيفين',W/2,88);
 const lg=await loadLogo(bw);if(lg)x.drawImage(lg,W/2-72,108,144,144);
 const am=adminMe(a);const qd=enc(am);if(!qd){x.fillStyle=navy;x.font='700 26px "Noto Kufi Arabic",sans-serif';x.fillText('الكارت مش جاهز',W/2,420);x.direction='ltr';return c.toDataURL('image/jpeg',.95)}const q=qrcode(0,'M');q.addData(qd);q.make();const n=q.getModuleCount(),Z=Math.floor(410/(n+4)),Q=Z*(n+4),ox=(W-Q)/2,oy=288;
 x.fillStyle='#fff';x.fillRect(ox-14,oy-14,Q+28,Q+28);
 x.lineWidth=3;x.strokeStyle=bw?'#000':'#d8cba8';x.strokeRect(ox-14,oy-14,Q+28,Q+28);
 x.fillStyle=bw?'#000':'#14274a';
 for(let yy=0;yy<n;yy++)for(let xx=0;xx<n;xx++)if(q.isDark(yy,xx))x.fillRect(ox+(xx+2)*Z,oy+(yy+2)*Z,Z,Z);
 const y=oy+Q+76;
 x.fillStyle=navy;x.font='800 40px "Noto Kufi Arabic",sans-serif';x.fillText(ttl(a)+a.n,W/2,y);
 x.fillStyle=gold;x.font='700 27px "Noto Kufi Arabic",sans-serif';x.fillText(admRole(a),W/2,y+46);
 x.fillStyle=mut;x.font='600 22px "Noto Kufi Arabic",sans-serif';x.fillText('الفريق: '+am.s,W/2,y+88);
 x.fillText('السن: '+dAge(a.bd)+' سنة',W/2,y+126);
 x.direction='ltr';x.fillText(a.id+(a.phone?' · '+a.phone:''),W/2,y+164);
 return c.toDataURL('image/jpeg',.95);
}
async function makeQrPdf(list,bw,fname,cardFn){
 try{
  toast('بيجهّز الـPDF…');
  await loadJsPDF();
  const doc=new window.jspdf.jsPDF({unit:'mm',format:'a4',compress:true});
  const ML=10,GW=8,CW=(210-2*ML-GW)/2,CH=(297-2*ML-GW)/2;
  for(let i=0;i<list.length;i++){
   if(i>0&&i%4===0)doc.addPage();
   const col=i%2,row=Math.floor((i%4)/2);
   const url=await (cardFn||memberCardURL)(list[i],bw);
   doc.addImage(url,'JPEG',ML+col*(CW+GW),ML+row*(CH+GW),CW,CH);
  }
  doc.save(fname);
  toast('اتحمّل ملف الـPDF ✓');
 }catch(e){toast('مقدرتش أعمل الـPDF، اتأكد من النت وحاول تاني',1)}
}
function openQrPdf(kind,id){
 qrfCtx={kind:kind,id:id};
 $d('#qrf-sub').textContent='اختار نسخة الطباعة — '+(kind==='all'?('كل الأعضاء ('+dPlain().length+' عضو)'):kind==='admins'?('الأدمنز ('+admScope().length+' أدمن)'):kind==='admin'?'كارت أدمن واحد':'كارت عضو واحد');
 openM('modal-qrpdf');
}
function qrfGo(bw){
 if(!qrfCtx)return;const kind=qrfCtx.kind,id=qrfCtx.id;closeM('modal-qrpdf');
 let list,fname;
 let cardFn=memberCardURL;
 if(kind==='all'){list=dPlain().slice().sort((a,b)=>a.n.localeCompare(b.n,'ar'));fname='QR-كل-الأعضاء'+(bw?'-ابيض-واسود':'-ملون')+'.pdf'}
 else if(kind==='admins'){list=admScope();cardFn=adminCardURL;fname='QR-الأدمنز'+(isSup()&&dSF!=='all'?'-'+DST[dSF]:'')+(bw?'-ابيض-واسود':'-ملون')+'.pdf'}
 else if(kind==='admin'){const a=ADMINS.find(x=>x.id===id);list=a?[a]:[];cardFn=adminCardURL;fname='QR-'+(a?a.n:'أدمن')+(bw?'-ابيض-واسود':'-ملون')+'.pdf'}
 else{const m=MEMBERS.find(x=>x.id===id);list=m?[m]:[];fname='QR-'+(m?m.n:'عضو')+(bw?'-ابيض-واسود':'-ملون')+'.pdf'}
 if(!list.length){toast('مفيش حد في الاختيار ده',1);return}
 makeQrPdf(list,bw,fname,cardFn);
}
D2('#mem-qr-pdf','click',()=>openQrPdf('all'));
D2('#md-qr','click',()=>{if(mdCur)openQrPdf('one',mdCur.id)});
D2('#adm-qr-pdf','click',()=>openQrPdf('admins'));
function leaveAdminDetails(button){if(button.closest('#modal-aprof'))closeM('modal-aprof',true)}
document.addEventListener('click',e=>{const q=e.target.closest('[data-aqr]');if(q){leaveAdminDetails(q);openQrPdf('admin',q.dataset.aqr)}});
D2('#qrf-color','click',()=>qrfGo(false));
D2('#qrf-bw','click',()=>qrfGo(true));
D2('#acard-share','click',async()=>{if(!acardA||!acardReady)return;try{if(navigator.canShare&&navigator.canShare({files:[acardReady]})){await navigator.share({files:[acardReady],title:'كارت '+acardA.n});return}saveF(acardReady);toast('المشاركة مش متاحة هنا، الصورة بتنزل في التنزيلات')}catch(e){if(e&&e.name==='AbortError')return;toast('المشاركة ما تمتّش، استخدم حفظ كصورة',1)}});
D2('#acard-save','click',()=>{if(!acardReady)return;try{saveF(acardReady);toast('بدأ تنزيل الكارت، راجع التنزيلات')}catch(e){toast('مقدرتش أنزّل الكارت، جرّب المشاركة',1)}});
function saveF(f){const u=URL.createObjectURL(f),a=document.createElement('a');a.href=u;a.download=f.name;document.body.appendChild(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(u),4000)}
document.addEventListener('click',e=>{const c=e.target.closest('[data-acard]');if(c){leaveAdminDetails(c);openCard(ADMINS.find(a=>a.id===c.dataset.acard));return}const d=e.target.closest('[data-aedit]');if(d){leaveAdminDetails(d);openAdm(ADMINS.find(a=>a.id===d.dataset.aedit));return}
 /* the rest of the cell is the profile: a button inside it never gets here */
 if(e.target.closest('button,a'))return;
 const pr=e.target.closest('[data-aprof]');if(pr)openProf(ADMINS.find(a=>a.id===pr.dataset.aprof))});
/* the cell is a button, so the keyboard opens the profile too */
document.addEventListener('keydown',e=>{if(e.key!=='Enter'&&e.key!==' ')return;const t=e.target;if(!t||t.tagName==='BUTTON'||!t.closest)return;const pr=t.closest('[data-aprof]');if(pr){e.preventDefault();openProf(ADMINS.find(a=>a.id===pr.dataset.aprof))}});

/* ===== home mini player (card only - opens the item page, no playback on Home) ===== */
function hpL(){return filt(LIB,skey(me&&me.s)).find(x=>x.k==='audio'&&x.pin)}
function audioCardHTML(l){const bars=Array.from({length:30},(_,i)=>`<i style="height:${8+Math.round(Math.abs(Math.sin(i*1.7)*Math.cos(i*.45))*24)}px"></i>`).join('');return `<div class="apl mini" data-lid="${l.id}" role="button" aria-label="${prettyT(l)||kindName(l)}"><button class="big" tabindex="-1" aria-hidden="true">${HP_PLAY}</button><div class="mb"><div class="mt"><b>${prettyT(l)||kindName(l)}</b><small>صوت${l.sz?' · '+l.sz:''}</small></div><div class="wave">${bars}</div><div class="tm"><span>${l.dur?'0:00':''}</span><span>${l.dur||''}</span></div></div></div>`}
function renderHomePlayer(){
 const box=$('#home-player');if(!box)return;
 const ls=filt(LIB,skey(me&&me.s)).filter(x=>x.k==='audio'&&x.pin);
 if(typeof setHTML==='function')setHTML('#home-player',ls.map(audioCardHTML).join(''));else box.innerHTML=ls.map(audioCardHTML).join('');
}
/* ===== PDF first-page covers (pdf.js) ===== */
var pdfjsP=null;
function loadPdfJs(){if(pdfjsP)return pdfjsP;pdfjsP=new Promise((res,rej)=>{if(window.pdfjsLib)return res();const s=document.createElement('script');s.src=ASSET+'vendor/pdfjs/build/pdf.js';s.onload=()=>{window.pdfjsLib.GlobalWorkerOptions.workerSrc=ASSET+'vendor/pdfjs/build/pdf.worker.js';res()};s.onerror=()=>rej(new Error('cdn'));document.head.appendChild(s)});return pdfjsP}
async function pdfCoverURL(l){
 if(l.coverURL!==undefined)return l.coverURL;
 try{
  await loadPdfJs();
  const b=await pdfBlob(l);const buf=await b.arrayBuffer();
  const doc=await window.pdfjsLib.getDocument({data:buf,isEvalSupported:false}).promise;
  const pg=await doc.getPage(1);
  const base=pg.getViewport({scale:1}),sc=430/base.width,vp=pg.getViewport({scale:sc});
  const c=document.createElement('canvas');c.width=Math.ceil(vp.width);c.height=Math.ceil(vp.height);
  await pg.render({canvasContext:c.getContext('2d'),viewport:vp}).promise;
  l.coverURL=c.toDataURL('image/jpeg',.88);
  coverCachePut(l.id,l.coverURL);
 }catch(e){l.coverTries=(l.coverTries||0)+1;l.coverFail=(e&&e.message==='notpdf')?'notpdf':(l.coverFail||'');if(l.coverTries>=3||l.coverFail==='notpdf')l.coverURL=''}
 return l.coverURL;
}
function patchCover(l){
 if(!l.coverURL)return;
 $$('[data-lid="'+l.id+'"] .cv').forEach(el=>{let pp=el.querySelector('.pp');if(!pp){pp=document.createElement('div');pp.className='pp';el.insertBefore(pp,el.firstChild)}pp.classList.add('pi');pp.innerHTML='<img src="'+l.coverURL+'" alt="">'});
 const vb=$('#v-body .vmedia.pdfv');
 if(vb&&VIEW&&VIEW.id===l.id){vb.innerHTML=`<img src="${l.coverURL}" alt="" style="width:100%;display:block;border-radius:14px">`;vb.style.background='#fff';vb.style.padding='10px'}
}
/* covers cost a full PDF download each, so only while a cover is actually on
   screen, two at a time, and never twice for the same document */
function pdfCovers(){
 /* only on the library page: a cover costs one full PDF download, and the home
   strip is not worth that on a phone */
 if(typeof cur==='function'&&cur()!=='library')return;
 if(!document.querySelector('[data-lid] .cv:not(.img)'))return;
 LIB.filter(l=>l.k==='pdf'&&l.coverURL===undefined&&!l._cb&&(l.coverTries||0)<3).slice(0,2).forEach(l=>{
  l._cb=1;
  pdfCoverURL(l).then(()=>{l._cb=0;patchCover(l)}).catch(()=>{l._cb=0});
 });
}

document.addEventListener('click',e=>{const b=e.target.closest('[data-pin]');if(!b)return;e.stopPropagation();if(typeof fdb!=='undefined')return;const [k,id]=b.dataset.pin.split(':');const o=(k==='news'?NEWS:LIB).find(x=>x.id===id);if(!o)return;o.pin=!o.pin;renderAll();renderDash();toast(o.pin?'اتثبّت في الرئيسية ✓':'اتشال من الرئيسية')},true);

/* ===== gender seg, birth year, crop ===== */
function segSet(id,g){$$d('#'+id+' button').forEach(b=>b.classList.toggle('on',!!g&&b.dataset.g===g))}
function segGet(id){const b=document.querySelector('#'+id+' button.on');return b?b.dataset.g:''}
$$d('#mf-g,#adm-g').forEach(sg=>sg.addEventListener('click',e=>{const b=e.target.closest('button');if(b)segSet(sg.id,b.dataset.g)}));
(function(){if(!$d('#mf-by'))return;const y=new Date().getFullYear();['mf','adm'].forEach(k=>{const sel=$d('#'+k+'-by');if(!sel)return;sel.innerHTML='<option value="">اختار السنة</option>'+Array.from({length:70},(_,i)=>`<option value="${y-i}">${y-i}</option>`).join('');
 sel.addEventListener('change',()=>{const inp=$d('#'+k+'-bd'),old=inp.value||'';const md=old.length>=10?old.slice(4):'-01-01';inp.value=sel.value?sel.value+md:'';syncBY(k)});
 $d('#'+k+'-bd').addEventListener('change',()=>syncBY(k))})})();
function syncBY(k){const v=$d('#'+k+'-bd').value,sel=$d('#'+k+'-by');const yr=v?v.slice(0,4):'';if(yr&&![...sel.options].some(o=>o.value===yr)){sel.add(new Option(yr,yr))}sel.value=yr;const a=$d('#'+k+'-age');if(a){a.textContent=yr?'· '+dAge(v)+' سنة':''}}
ADMINS.forEach(a=>{if(me&&me.i===a.id&&PH[a.id]&&!a.photo)a.photo=PH[a.id]});

/* ===== init (session + route restore) ===== */
if($d('#pg-dash')){renderDash();setPanel('ov');syncCaptain()}
/* do not decide the route on first paint: Firebase has not restored the
   session yet, and routing to #login here is what made a reload log you out.
   cloud.js calls __scoutsRoute() once the first auth state is known. */
window.__scoutsRoute=function(){if(window.__scoutsRouted)return;window.__scoutsRouted=true;applyHash();
 /* the dashboard is its own page: never write #login into its URL */
 if(!history.state)history.replaceState({d:0},'',location.pathname.indexOf('/dash/')>-1?(location.hash||''):(location.hash||'#login'))};
setTimeout(function(){window.__scoutsRoute()},2500);


/* the + button would cover the quick-publish buttons on the overview: hide it while they are on screen */
(function(){const q=document.querySelector('.dquick');if(!q||!('IntersectionObserver' in window))return;new IntersectionObserver(es=>{document.body.classList.toggle('fabhide',es.some(e=>e.isIntersecting))},{threshold:0.01}).observe(q)})();

(function(){const q=document.querySelector('#mem-qr-pdf');if(!q||!q.parentNode)return;const b=document.createElement('button');b.className='dbtn ghost';b.id='mem-revoke-all';b.textContent='إبطال كل الكروت';b.style.display='none';q.parentNode.appendChild(b);const t=setInterval(()=>{if(typeof me!=='undefined'&&me.r==='owner'){b.style.display='';clearInterval(t)}},800);setTimeout(()=>clearInterval(t),20000)})();

/* ===== pdf reader: one continuous scroll, pinch and double-tap zoom =====
   Every page is a box in one column; a page is drawn only while it is near the
   viewport and its canvas is thrown away when it scrolls away, so a 60-page file
   never holds 60 bitmaps. Zoom re-draws at the new scale with a pixel cap for
   low-end phones. Download stays its own button. */
function openReader(l){READ=l;go('read');renderReader()}
var rdDoc=null,rdZ=1,rdTok=0,rdObs=null,rdBase=1,rdRatio=1.414,rdCurP=1,rdBusy=false,rdEmbed=false,rdEmbedURL='';
const RD_MAXPIX=4.2e6,RD_CAPDPR=2,RD_MARGIN=900;
function rdBoxes(){return $$('#rd-pages .rdp')}
function rdBox(p){return document.querySelector('#rd-pages .rdp[data-p="'+p+'"]')}
function rdScale(){return rdBase*rdZ}
function rdWidth(){const st=$('#rd-stage');return Math.max(200,(st?st.clientWidth:360)-18)}
function rdFsReset(fr){if(!fr)return;try{const dd=fr.contentDocument;if(dd&&(dd.fullscreenElement||dd.webkitFullscreenElement))(dd.exitFullscreen||dd.webkitExitFullscreen).call(dd)}catch(e){}try{fr.style.cssText='';if(fr.parentElement)fr.parentElement.style.cssText=''}catch(e){}try{document.body.style.overflow=''}catch(e){}}
function rdClearEmbed(){const fr=$('#rd-frame');rdFsReset(fr);if(fr){try{fr.removeAttribute('src')}catch(e){}}if(rdEmbedURL){try{URL.revokeObjectURL(rdEmbedURL)}catch(e){}rdEmbedURL=''}}
function rdNote(on,txt){const n=$('#rd-note');if(!n)return;const sp=n.querySelector('span');if(sp)sp.textContent=txt||'العارض الكامل مش راضي يفتح.';n.hidden=!on}
function readerStop(){rdTok++;rdClearEmbed();rdNote(false);if(rdObs){rdObs.disconnect();rdObs=null}if(rdDoc){try{rdDoc.destroy()}catch(e){}rdDoc=null}const pg=$('#rd-pages');if(pg)pg.innerHTML=''}
function rdMsg(html){const m=$('#rd-msg'),pg=$('#rd-pages');if(pg)pg.hidden=true;if(m){m.hidden=false;m.innerHTML=html}}
function rdFail(l,why){rdMsg('<b>'+(why==='lib'?'القارئ مقدرش يشتغل دلوقتي، اتأكد من النت وجرّب تاني.':'الملف مش متاح دلوقتي، جرّب تاني.')+'</b><button class="btn pri" id="rd-retry">جرّب تاني</button>');const r=$('#rd-retry');if(r)r.onclick=()=>renderReader()}
function rdFit(){const z=$('#rd-zr');if(z)z.textContent=rdZ>1.02?Math.round(rdZ*100)+'%':'ملائم'}
function rdLayout(){
 const n=rdDoc?rdDoc.numPages:0;const pg=$('#rd-pages');if(!n||!pg)return;
 const w=Math.round(rdWidth()*rdZ);
 if(rdBoxes().length!==n){let h='';for(let i=1;i<=n;i++)h+='<div class="rdp" data-p="'+i+'"></div>';pg.innerHTML=h}
 pg.style.width=w+'px';pg.hidden=false;
 rdBoxes().forEach(bx=>{bx.style.width=w+'px';bx.style.height=Math.round(w*rdRatio)+'px';bx.dataset.done='0';bx.dataset.z='';bx.classList.remove('on');const c=bx.querySelector('canvas');if(c)c.remove()});
 rdWatch();rdFit();
}
function rdWatch(){
 const st=$('#rd-stage');if(!st)return;
 if(rdObs)rdObs.disconnect();
 rdObs=new IntersectionObserver(es=>{es.forEach(e=>{const p=+e.target.dataset.p;if(e.isIntersecting)rdRenderPage(p);else rdFree(p)})},{root:st,rootMargin:RD_MARGIN+'px 0px'});
 rdBoxes().forEach(b=>rdObs.observe(b));
}
function rdRerender(){
 const st=$('#rd-stage');if(!st)return;
 const top=st.scrollTop-RD_MARGIN,bot=st.scrollTop+st.clientHeight+RD_MARGIN;
 rdBoxes().forEach(b=>{const y=b.offsetTop;if(y+b.offsetHeight>top&&y<bot)rdRenderPage(+b.dataset.p)});
}
async function rdRenderPage(p){
 const doc=rdDoc;if(!doc)return;const box=rdBox(p);if(!box)return;
 if(box.dataset.done==='1'&&box.dataset.z===String(rdZ))return;
 if(box.dataset.busy==='1')return;
 box.dataset.busy='1';const tok=rdTok;
 try{
  const pg=await doc.getPage(p);if(tok!==rdTok||!box.isConnected)return;
  const v1=pg.getViewport({scale:1});
  const sc=rdScale();
  const cssW=Math.max(80,Math.round(v1.width*sc)),cssH=Math.max(80,Math.round(v1.height*sc));
  box.style.width=cssW+'px';box.style.height=cssH+'px';
  let dpr=Math.min(window.devicePixelRatio||1,RD_CAPDPR);
  const probe=pg.getViewport({scale:sc*dpr}),px=probe.width*probe.height;
  if(px>RD_MAXPIX)dpr=Math.max(.6,dpr*Math.sqrt(RD_MAXPIX/px));
  const out=pg.getViewport({scale:sc*dpr});
  let c=box.querySelector('canvas');
  if(!c){c=document.createElement('canvas');c.setAttribute('aria-hidden','true');box.appendChild(c)}
  c.width=Math.ceil(out.width);c.height=Math.ceil(out.height);
  c.style.width=cssW+'px';c.style.height=cssH+'px';
  await pg.render({canvasContext:c.getContext('2d'),viewport:out}).promise;
  if(tok!==rdTok||!box.isConnected)return;
  box.dataset.done='1';box.dataset.z=String(rdZ);box.classList.add('on');
 }catch(e){/* a cancelled or failed page just keeps its placeholder */}
 finally{box.dataset.busy='0'}
}
function rdFree(p){
 const box=rdBox(p);if(!box||box.dataset.busy==='1')return;
 box.dataset.done='0';box.dataset.z='';box.classList.remove('on');
 const c=box.querySelector('canvas');if(c){try{c.width=0;c.height=0}catch(e){}c.remove()}
}
function rdApplyZoom(z){
 const st=$('#rd-stage');if(!st||!rdDoc)return;
 const old=rdScale();
 rdZ=Math.max(1,Math.min(5,z));
 const f=old?rdScale()/old:1;
 const top=st.scrollTop,left=st.scrollLeft;
 rdLayout();
 st.scrollTop=top*f;st.scrollLeft=left*f;
 rdRerender();
}
/* the file itself: a saved copy first (works offline), then the network */
async function rdFile(l){
 let b=DL.has(l.id)?await dbGet(l.id):null;
 if(b&&(await b.slice(0,5).text())!=='%PDF-'){await dbDel(l.id);DL.delete(l.id);b=null}
 if(!b)b=await pdfBlob(l);
 return b;
}
(function(){const t=$('#rd-try');if(t)t.onclick=()=>{rdNote(false);renderReader()}})();
function rdShowEmbed(on){
 rdEmbed=on;
 const e=$('#rd-embed'),s=$('#rd-stage');
 if(e)e.hidden=!on;
 if(s)s.hidden=on;
 document.body.classList.toggle('rd-embed-on',on);
}
/* the standard pdf.js viewer (the one book sites use) inside an iframe: its own
   toolbar, real pinch and double-tap zoom, Arabic text as it is in the file.
   If it does not come up in 45 s (a slow phone needs the time to load and parse the viewer; switching early made it look like a reload loop) we go back to our own page below, with a retry. */
function rdTryEmbed(blob,tok){
 return new Promise(res=>{
  const fr=$('#rd-frame');if(!fr)return res(false);
  let url='';try{url=URL.createObjectURL(blob)}catch(e){return res(false)}
  let done=false;
  const finish=ok=>{
   if(done)return;done=true;clearInterval(poll);clearTimeout(tm);clearTimeout(wt);
   if(!ok){try{URL.revokeObjectURL(url)}catch(e){}try{fr.removeAttribute('src')}catch(e){}}
   res(ok);
  };
  const poll=setInterval(()=>{
   if(tok!==rdTok)return finish(false);
   try{
    const w=fr.contentWindow,a=w&&w.PDFViewerApplication;
    if(a&&a.pagesCount>0&&!a.documentLoadFailed){rdEmbedURL=url;rdStyleViewer(fr);rdShowEmbed(true);rdNote(false);finish(true)}
   }catch(e){}
  },350);
  const tm=setTimeout(()=>finish(false),45000);
  const wt=setTimeout(()=>{if(!done&&tok===rdTok)rdNote(true,'العارض بياخد وقت على موبايلك، مستنيينه… أو جرّب تاني.')},7000);
  fr.onerror=()=>finish(false);
  fr.setAttribute('allow','fullscreen');fr.src=ASSET+'vendor/pdfjs/web/viewer.html?file='+encodeURIComponent(url)+'&locale=ar#zoom=page-width&pagemode=none';
 });
}
/* the viewer is Google-like once the extra panels are out of the way: keep the
   page navigation and zoom, drop the sidebar, the editing tools, and the viewer's
   own download/print icons (our تحميل button above is the only download) */
const RD_VIEWER_CSS=":root{--navy:#2d2563;--navy2:#4a3d99;--ink:#1c2a44;--muted:#5b6274;--line:rgba(45,37,99,.1)}#sidebarToggle,#sidebarContainer,#viewFind,#editorModeButtons,#secondaryToolbarToggle,#presentationMode,#openFile,#viewBookmark,#download,#print,#documentProperties,#scaleSelectContainer,#scaleSelect,#toolbarSidebar,.verticalToolbarSeparator,.toolbarButtonSpacer,#toolbarViewerRight{display:none!important}#outerContainer.sidebarOpen #mainContainer{margin-inline-start:0!important}html,body,button,input{font-family:'Noto Kufi Arabic','Noto Sans Arabic','Segoe UI',system-ui,sans-serif!important}html,body{background:#f6ead2!important;color:var(--ink)!important}#outerContainer{background:transparent!important}#viewerContainer{background:transparent!important;top:68px!important}#viewer .page{border:0!important;border-image:none!important;margin:10px auto!important;border-radius:6px!important;box-shadow:0 2px 8px rgba(45,37,99,.18)!important}#viewer .page canvas{border-radius:6px!important}#toolbarContainer{position:absolute!important;top:8px!important;left:10px!important;right:10px!important;width:auto!important;height:52px!important;min-height:0!important;background:rgba(255,255,255,.9)!important;border:1px solid var(--line)!important;border-radius:18px!important;box-shadow:0 2px 8px rgba(45,37,99,.16)!important;padding:0 8px!important}#toolbarContainer:before{display:none!important}#toolbarViewer{height:52px!important;width:100%!important;display:flex!important;align-items:center!important;justify-content:space-between!important;border:0!important;gap:8px!important;padding:0 4px!important}#toolbarViewerLeft,#toolbarViewerMiddle{display:flex!important;align-items:center!important;gap:8px!important}#toolbarViewerMiddle{position:static!important;transform:none!important;margin:0!important}.splitToolbarButton{display:flex!important;gap:8px!important;margin:0!important;box-shadow:none!important;border:0!important}.splitToolbarButtonSeparator{display:none!important}#toolbarViewer .toolbarButton,#toolbarViewer .splitToolbarButton>.toolbarButton,#toolbarViewer .toolbarButton.hiddenLargeView{position:relative!important;width:42px!important;height:42px!important;min-width:42px!important;margin:0!important;border:0!important;border-radius:50%!important;background:linear-gradient(140deg,var(--navy2),var(--navy))!important;box-shadow:0 2px 6px rgba(45,37,99,.25)!important}.toolbarButton:active,#fsBtn:active{transform:scale(.94)}.toolbarButton::before,#toolbarViewer .toolbarButton::before{filter:brightness(0) invert(1)!important;opacity:1!important;position:absolute!important;inset-inline-start:calc(50% - 8px)!important;top:calc(50% - 8px)!important;left:auto!important;right:auto!important;margin:0!important}.toolbarButton:disabled{opacity:.4!important}#pageNumber{box-sizing:border-box!important;width:54px!important;height:40px!important;min-height:0!important;line-height:normal!important;margin:0!important;padding:0 4px!important;font-size:15px!important;font-weight:700!important;border-radius:12px!important;border:1px solid var(--line)!important;background:#fff!important;color:var(--navy)!important;text-align:center!important;box-shadow:none!important}#numPages,.toolbarLabel{font-size:14px!important;font-weight:700!important;color:var(--navy)!important}#fsBtn{display:inline-flex!important;align-items:center;gap:6px;height:42px;padding:0 14px;border:0;border-radius:21px;background:linear-gradient(140deg,var(--navy2),var(--navy));color:#fff;font-size:13.5px;font-weight:700;box-shadow:0 2px 6px rgba(45,37,99,.25);cursor:pointer}#fsBtn svg{width:18px;height:18px;stroke:#fff;fill:none;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}#fsBtn,#numPages,.toolbarLabel,#pageNumber{white-space:nowrap!important}#fsBtn{padding:0 12px!important;font-size:13px!important;line-height:1!important}#toolbarViewer{gap:6px!important}.splitToolbarButton,#toolbarViewerLeft,#toolbarViewerMiddle{gap:6px!important}#toolbarViewerLeft{flex:1 1 auto;min-width:0}#toolbarViewer .toolbarButton::before,#toolbarViewer .toolbarButton.hiddenLargeView::before{filter:none!important;position:absolute!important;inset:0!important;left:0!important;right:0!important;top:0!important;width:100%!important;height:100%!important;margin:0!important;background-color:#fff!important;-webkit-mask-size:20px 20px!important;mask-size:20px 20px!important;-webkit-mask-position:center!important;mask-position:center!important;-webkit-mask-repeat:no-repeat!important;mask-repeat:no-repeat!important;transform:none!important}#toolbarViewer .toolbarButton,#toolbarViewer .splitToolbarButton>.toolbarButton,#toolbarViewer .toolbarButton.hiddenLargeView{width:38px!important;height:38px!important;min-width:38px!important}#fsBtn{height:38px!important;padding:0 10px!important;font-size:12.5px!important;gap:5px!important;flex:0 0 auto}#fsBtn svg{width:16px!important;height:16px!important}#pageNumber{width:44px!important;height:36px!important;font-size:14px!important}#numPages,.toolbarLabel{font-size:13px!important}#toolbarContainer{padding:0 6px!important}#toolbarViewer,#toolbarViewerLeft,#toolbarViewerMiddle,.splitToolbarButton{gap:4px!important}#toolbarViewerMiddle{flex:0 0 auto!important}#mainContainer,#outerContainer{min-width:0!important}html,body{overflow-x:hidden!important;overscroll-behavior-x:none!important}#toolbarContainer{left:12px!important;right:12px!important;padding:0 10px!important}@media (max-width:430px){#fsBtn{width:38px!important;min-width:38px!important;padding:0!important;gap:0!important;font-size:0!important;justify-content:center!important;border-radius:50%!important}}";
/* dark skin for the reader chrome; the PDF page canvases stay white. Applied only while the viewer document has data-theme=dark (set from the app theme). */
const RD_VIEWER_DARK="html[data-theme=dark]{--navy:#cfc9ff;--navy2:#8b7dff;--ink:#e9e7f5;--line:rgba(255,255,255,.1)}html[data-theme=dark],html[data-theme=dark] body{background:#0a0818!important;color:#e9e7f5!important;color-scheme:dark}html[data-theme=dark] #toolbarContainer{background:rgba(22,20,46,.95)!important;border:1px solid rgba(255,255,255,.1)!important;box-shadow:inset 0 1px 0 rgba(255,255,255,.1),0 10px 24px rgba(0,0,0,.5)!important}html[data-theme=dark] #toolbarViewer .toolbarButton,html[data-theme=dark] #toolbarViewer .splitToolbarButton>.toolbarButton,html[data-theme=dark] #toolbarViewer .toolbarButton.hiddenLargeView,html[data-theme=dark] #fsBtn{background:linear-gradient(140deg,#8b7dff,#5a49c9)!important;box-shadow:0 2px 8px rgba(110,90,255,.35)!important}html[data-theme=dark] #pageNumber{background:rgba(255,255,255,.07)!important;color:#d9d4ff!important;border-color:rgba(255,255,255,.14)!important}html[data-theme=dark] #numPages,html[data-theme=dark] .toolbarLabel{color:#cfc9ff!important}html[data-theme=dark] #viewer .page{box-shadow:0 2px 10px rgba(0,0,0,.55)!important}";
function rdSetTheme(d){try{if(d&&d.documentElement)d.documentElement.setAttribute('data-theme',document.documentElement.getAttribute('data-theme')==='dark'?'dark':'light')}catch(e){}}
/* full-screen button inside the viewer bar: the real Fullscreen API when the browser allows it, else the frame fills the window with CSS. Runs from here on the viewer's own document (same origin), so no script is injected into it. */
function rdFsInit(fr){
 const d=fr.contentDocument;if(!d||d.getElementById('fsBtn'))return;
 let cssOn=false;
 const IN='<svg viewBox="0 0 24 24"><path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/></svg>ملء الشاشة';
 const OUT='<svg viewBox="0 0 24 24"><path d="M9 4v5H4M15 4v5h5M9 20v-5H4M15 20v-5h5"/></svg>إغلاق';
 const isFull=()=>!!(d.fullscreenElement||d.webkitFullscreenElement)||cssOn;
 const b=d.createElement('button');b.id='fsBtn';b.type='button';
 const label=()=>{b.innerHTML=isFull()?OUT:IN;b.setAttribute('aria-label',isFull()?'إغلاق ملء الشاشة':'ملء الشاشة');b.title=b.getAttribute('aria-label')};
 const cssMode=on=>{
  cssOn=on;
  try{const pe=fr.parentElement;if(pe)pe.style.cssText=on?'animation:none;transform:none;overflow:visible':''}catch(e){}
  try{fr.style.cssText=on?'position:fixed;inset:0;width:100vw;height:100vh;height:100dvh;z-index:2147483000;background:'+(document.documentElement.getAttribute('data-theme')==='dark'?'#05050a':'#fff')+';border:0':''}catch(e){}
  try{document.body.style.overflow=on?'hidden':''}catch(e){}
  label();
 };
 b.onclick=()=>{
  if(cssOn)return cssMode(false);
  if(d.fullscreenElement||d.webkitFullscreenElement){(d.exitFullscreen||d.webkitExitFullscreen).call(d);return}
  const el=d.documentElement,rq=el.requestFullscreen||el.webkitRequestFullscreen;
  if(rq&&(d.fullscreenEnabled||d.webkitFullscreenEnabled)){
   let r;try{r=rq.call(el)}catch(e){return cssMode(true)}
   if(r&&r.catch)r.catch(()=>cssMode(true));
  }else cssMode(true);
 };
 const host=d.getElementById('toolbarViewerLeft')||d.getElementById('toolbarViewer');
 if(!host)return;host.appendChild(b);label();
 d.addEventListener('fullscreenchange',label);d.addEventListener('webkitfullscreenchange',label);
}
function rdStyleViewer(fr){
 let n=0;
 const put=()=>{
  n++;
  try{
   const d=fr.contentDocument;
   if(d&&d.head&&!d.getElementById('scouts-viewer-css')){
    const st=d.createElement('style');st.id='scouts-viewer-css';st.textContent=RD_VIEWER_CSS;d.head.appendChild(st);const sd=d.createElement('style');sd.id='scouts-viewer-dark';sd.textContent=RD_VIEWER_DARK;d.head.appendChild(sd);
   }
   rdSetTheme(d);if(d&&d.getElementById('toolbarViewerLeft'))rdFsInit(fr);
   if(d&&d.getElementById('scouts-viewer-css')&&d.getElementById('fsBtn')){clearInterval(t);return}
  }catch(e){}
  if(n>20)clearInterval(t);
 };
 const t=setInterval(put,400);put();
}
async function renderReader(){
 const l=READ;if(!l)return;readerStop();const tok=++rdTok;rdZ=1;rdCurP=1;
 $('#rd-title').textContent=unesc(prettyRaw(l));
 const cc=$('#rd-cur');if(cc)cc.textContent='1';
 const tt=$('#rd-total');if(tt)tt.textContent='…';
 rdShowEmbed(false);
 rdMsg('بيجهّز الملف…');
 let b=null;
 try{b=await rdFile(l)}catch(e){if(tok===rdTok)rdFail(l);return}
 if(tok!==rdTok)return;
 if(await rdTryEmbed(b,tok))return;
 if(tok!==rdTok)return;
 rdNote(true);
 await renderReaderFallback(l,b,tok);
}
async function renderReaderFallback(l,b,tok){
 rdShowEmbed(false);
 try{await loadPdfJs()}catch(e){if(tok===rdTok){rdNote(false);rdFail(l,'lib')}return}
 let doc;
 try{
  doc=await window.pdfjsLib.getDocument({data:await b.arrayBuffer(),isEvalSupported:false}).promise;
 }catch(e){if(tok===rdTok){rdNote(false);rdFail(l)}return}
 if(tok!==rdTok){try{doc.destroy()}catch(e){}return}
 rdDoc=doc;
 try{const p1=await doc.getPage(1);const v=p1.getViewport({scale:1});rdRatio=v.height/v.width;rdBase=rdWidth()/v.width}catch(e){rdRatio=1.414;rdBase=1}
 if(tok!==rdTok)return;
 const tt=$('#rd-total');if(tt)tt.textContent=doc.numPages;
 const m=$('#rd-msg');if(m)m.hidden=true;
 rdNote(false);
 rdLayout();
 const st=$('#rd-stage');if(st)st.scrollTop=0;
 rdRerender();
}
/* pinch: two fingers scale the column live, then the pages redraw at the new size */
(function(){
 const st=$('#rd-stage');if(!st)return;let d0=0,z0=1,k=1;
 const dist=t=>Math.sqrt(Math.pow(t[0].clientX-t[1].clientX,2)+Math.pow(t[0].clientY-t[1].clientY,2));
 st.addEventListener('touchstart',e=>{if(e.touches.length===2&&rdDoc){d0=dist(e.touches);z0=rdZ;k=1}},{passive:true});
 st.addEventListener('touchmove',e=>{
  if(!d0||!rdDoc||e.touches.length!==2)return;
  e.preventDefault();
  k=(Math.max(1,Math.min(5,z0*dist(e.touches)/d0)))/z0;
  const pg=$('#rd-pages');if(!pg)return;
  const r=st.getBoundingClientRect();
  pg.style.transformOrigin=((e.touches[0].clientX+e.touches[1].clientX)/2-r.left+st.scrollLeft)+'px '+((e.touches[0].clientY+e.touches[1].clientY)/2-r.top+st.scrollTop)+'px';
  pg.style.transform='scale('+k+')';
 },{passive:false});
 const end=e=>{
  if(!d0)return;
  if(e.touches&&e.touches.length>1)return;
  const z=z0*k;d0=0;const pg=$('#rd-pages');
  if(pg){pg.style.transform='';pg.style.transformOrigin=''}
  rdApplyZoom(z);
 };
 st.addEventListener('touchend',end);st.addEventListener('touchcancel',end);
})();
/* double tap: fit <-> 2.5x. The touch handler decides, and the click event the
   browser synthesizes for the same gesture is ignored, otherwise the two cancel
   each other out and a double tap does nothing. */
(function(){
 const st=$('#rd-stage');if(!st)return;let lt=0,lx=0,ly=0,last=0;
 const toggle=()=>{last=Date.now();rdApplyZoom(rdZ>1.05?1:2.5)};
 const tap=(x,y)=>{const now=Date.now();if(now-lt<320&&Math.sqrt(Math.pow(x-lx,2)+Math.pow(y-ly,2))<36){lt=0;toggle();return}lt=now;lx=x;ly=y};
 st.addEventListener('touchend',e=>{if(!rdDoc||e.touches.length)return;const t=e.changedTouches[0];if(t)tap(t.clientX,t.clientY)},{passive:true});
 st.addEventListener('dblclick',()=>{if(!rdDoc)return;if(Date.now()-last<700)return;toggle()});
})();
/* the page counter follows the scroll, it never drives it */
(function(){
 const st=$('#rd-stage');if(!st)return;let raf=0;
 const upd=()=>{raf=0;if(!rdDoc)return;const y=st.scrollTop+st.clientHeight*.35;let p=1;rdBoxes().forEach(b=>{if(b.offsetTop<=y)p=+b.dataset.p});if(p!==rdCurP){rdCurP=p;const c=$('#rd-cur');if(c)c.textContent=p}};
 st.addEventListener('scroll',()=>{if(!raf)raf=requestAnimationFrame(upd)},{passive:true});
})();
D2('#rd-zr','click',()=>rdApplyZoom(1));
D2('#rd-dl','click',()=>readerSave());
/* Download is its own button: it saves a real file and only says so after it did */
/* the copy already on the phone is the file when the network is down */
async function savedOrFetch(l){
 if(!navigator.onLine&&DL.has(l.id)){const b=await dbGet(l.id);if(b)return b}
 try{return await srcBlob(l)}catch(e){if(DL.has(l.id)){const b=await dbGet(l.id);if(b)return b}throw e}
}
async function readerSave(){
 const l=READ;if(!l||rdBusy)return;rdBusy=true;
 try{
  const b=await savedOrFetch(l);await dbPut(l.id,b);DL.add(l.id);
  const u=URL.createObjectURL(b),a=document.createElement('a');a.href=u;a.download=unesc(prettyRaw(l))+'.'+extOf(l);document.body.appendChild(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(u),4000);
  toast('اتحمّل على الموبايل ✓');renderAll();
 }catch(e){toast((e&&e.message==='notpdf')?'الملف مش متاح دلوقتي، جرّب تاني':'مقدرتش أحمّل، اتأكد من النت',1)}
 rdBusy=false;
   }
