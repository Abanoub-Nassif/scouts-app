(function(){var ua=navigator.userAgent||'',ios=/iPhone|iPad|iPod/.test(ua)||(/Macintosh/.test(ua)&&navigator.maxTouchPoints>1);if(!ios)return;window.__ios=true;
var a=document.getElementById('b-uni');if(!a)return;
a.href='../';a.removeAttribute('aria-disabled');a.removeAttribute('rel');
a.innerHTML='<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M14 4h6v6"/><path d="M20 4 10 14"/><path d="M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/></svg>افتح الموقع الآن';
var h=document.querySelector('.hint');if(h)h.textContent='على الآيفون الموقع بيشتغل زي التطبيق. افتحه من Safari واختار «إضافة إلى الشاشة الرئيسية».';
var m=document.querySelector('.meta');if(m)m.style.display='none';
var pl=document.querySelector('.pill');if(pl)pl.lastChild.textContent=' للآيفون والأندرويد';
})();
fetch('release.json',{cache:'no-store'}).then(r=>r.json()).then(r=>{
 const $=s=>document.querySelector(s);
 const set=(id,o)=>{if(window.__ios)return;const a=$(id);if(o&&/^https:\/\/github\.com\/Abanoub-Nassif\/scouts-app\/releases\//.test(o.url||'')){a.href=o.url;a.removeAttribute('aria-disabled');a.rel='noopener noreferrer'}};
 if(r.version){$('#ver').textContent='النسخة '+r.version}
 set('#b-uni',r.universal);
 if(r.universal&&r.universal.size)$('#m-size').textContent=r.universal.size;
 if(r.date)$('#m-date').textContent=r.date;
 if(r.universal&&/^[a-f0-9]{64}$/.test(r.universal.sha256||''))$('#m-sha').textContent=r.universal.sha256;
}).catch(()=>{});
(function(){var w=document.getElementById('car');if(!w)return;var P=[].slice.call(w.children),N=P.length,i=0,L=['الرئيسية','الأخبار','المكتبة','لوحة الأدمن'],T=[-3,3,-2,3];
var d=document.getElementById('cd'),lb=document.getElementById('cl'),auto=true,mv=false,x0=null;
for(var k=0;k<N;k++){d.appendChild(document.createElement('i'))}
function r(){P.forEach(function(p,k){var o=k-i;p.style.setProperty('--o',o);p.style.setProperty('--a',Math.abs(o));p.style.setProperty('--t',o===0?T[k]:0);p.classList.toggle('hid',Math.abs(o)>1);p.setAttribute('aria-hidden',o!==0)});
[].forEach.call(d.children,function(e,k){e.className=k===i?'on':''});lb.textContent=L[i]}
function g(n){i=Math.max(0,Math.min(N-1,n));r()}
function stop(){auto=false}
document.getElementById('cn').onclick=function(){stop();g(i+1)};document.getElementById('cp').onclick=function(){stop();g(i-1)};
P.forEach(function(p,k){p.addEventListener('click',function(){if(!mv){stop();g(k)}})});
w.addEventListener('pointerdown',function(e){x0=e.clientX;mv=false});
addEventListener('pointerup',function(e){if(x0===null)return;var dx=e.clientX-x0;x0=null;if(Math.abs(dx)>40){mv=true;stop();g(i+(dx<0?1:-1));setTimeout(function(){mv=false},50)}});
if(!matchMedia('(prefers-reduced-motion:reduce)').matches)setInterval(function(){if(auto&&!document.hidden)g(i>=N-1?0:i+1)},3500);
r();
})();
