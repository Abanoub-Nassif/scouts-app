fetch('release.json',{cache:'no-store'}).then(r=>r.json()).then(r=>{
 const $=s=>document.querySelector(s);
 const set=(id,o)=>{const a=$(id);if(o&&/^https:\/\/github\.com\/Abanoub-Nassif\/scouts-app\/releases\//.test(o.url||'')){a.href=o.url;a.removeAttribute('aria-disabled');a.rel='noopener noreferrer'}};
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
