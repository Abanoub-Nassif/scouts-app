/* dark / light theme: runs in <head> so the right colours show on first paint */
(function(){
  var K='scouts-theme',h=document.documentElement;
  function get(){try{return localStorage.getItem(K)==='dark'?'dark':'light'}catch(e){return 'light'}}
  function put(t){try{localStorage.setItem(K,t)}catch(e){}}
  function apply(t){
    h.setAttribute('data-theme',t);
    var m=document.querySelector('meta[name=theme-color]');
    if(!m&&document.head){m=document.createElement('meta');m.name='theme-color';document.head.appendChild(m)}
    if(m){if(!m.dataset.lt)m.dataset.lt=m.getAttribute('content')||'#fffaf0';m.setAttribute('content',t==='dark'?'#07060f':m.dataset.lt)}
    var fr=document.querySelectorAll('iframe');for(var j=0;j<fr.length;j++){try{fr[j].contentDocument.documentElement.setAttribute('data-theme',t)}catch(e){}}
    var bs=document.querySelectorAll('.theme-tg');
    for(var i=0;i<bs.length;i++){bs[i].setAttribute('aria-pressed',t==='dark'?'true':'false');bs[i].setAttribute('aria-label',t==='dark'?'تفعيل الوضع الفاتح':'تفعيل الوضع الداكن')}
  }
  apply(get());
  var SVG='<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><g class="tg-rot"><circle class="tg-sun" cx="12" cy="12" r="4.2" pathLength="1"/>'
   +['M12 2.6v2.4','M18.65 5.35l-1.7 1.7','M21.4 12h-2.4','M18.65 18.65l-1.7-1.7','M12 21.4V19','M5.35 18.65l1.7-1.7','M2.6 12H5','M5.35 5.35l1.7 1.7'].map(function(d,k){return '<path class="tg-ray" style="--k:'+k+'" pathLength="1" d="'+d+'"/>'}).join('')
   +'<path class="tg-moon" pathLength="1" d="M20 14.2A8.2 8.2 0 0 1 9.8 4a8.2 8.2 0 1 0 10.2 10.2z"/></g></svg>';
  function mk(extra){var b=document.createElement('button');b.type='button';b.className='theme-tg'+(extra?' '+extra:'');b.innerHTML=SVG;return b}
  function mount(){
    if(document.querySelector('.theme-tg'))return;
    var i,a,w,list=document.querySelectorAll('.top>.avatar');
    for(i=0;i<list.length;i++){a=list[i];w=document.createElement('div');w.className='top-act';a.parentNode.insertBefore(w,a);w.appendChild(mk());w.appendChild(a)}
    list=document.querySelectorAll('.dhead-actions>.avatar,.dtopm>.avatar');
    for(i=0;i<list.length;i++){a=list[i];a.parentNode.insertBefore(mk(),a)}
    var l=document.querySelector('#pg-login .screen');if(l)l.appendChild(mk('tg-float'));
    else if(document.querySelector('main .hero')&&!document.querySelector('.theme-tg'))document.body.appendChild(mk('tg-float tg-page'));
    apply(h.getAttribute('data-theme'));
  }
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',mount);else mount();
  var lowMem=(navigator.deviceMemory!==undefined&&navigator.deviceMemory<=2),busy=false;
  document.addEventListener('click',function(e){
    var b=e.target.closest&&e.target.closest('.theme-tg');if(!b||busy)return;
    busy=true;setTimeout(function(){busy=false},300);
    var next=h.getAttribute('data-theme')==='dark'?'light':'dark';put(next);
    var reduce=window.matchMedia&&matchMedia('(prefers-reduced-motion:reduce)').matches;
    if(!lowMem&&!reduce&&document.startViewTransition){
      var r=b.getBoundingClientRect(),x=r.left+r.width/2,y=r.top+r.height/2,rad=Math.hypot(Math.max(x,innerWidth-x),Math.max(y,innerHeight-y));
      var t=document.startViewTransition(function(){apply(next)});
      t.ready.then(function(){h.animate({clipPath:['circle(0px at '+x+'px '+y+'px)','circle('+rad+'px at '+x+'px '+y+'px)']},{duration:520,easing:'cubic-bezier(.4,0,.2,1)',pseudoElement:'::view-transition-new(root)'})}).catch(function(){});
    }else{h.classList.add('tswitch');apply(next);setTimeout(function(){h.classList.remove('tswitch')},520)}
  });
  window.addEventListener('storage',function(e){if(e.key===K)apply(get())});
})();
