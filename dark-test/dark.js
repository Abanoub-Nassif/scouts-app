(function(){
  var K='scouts-theme-test',h=document.documentElement,b=document.getElementById('tg'),tc=document.getElementById('tc');
  var q=location.search;
  if(/[?&]blur=0/.test(q))h.classList.add('noblur');
  var bm=q.match(/[?&]bl=(\d+)/);if(bm)h.style.setProperty('--bl',bm[1]+'px');
  function get(){try{return localStorage.getItem(K)==='dark'?'dark':'light'}catch(e){return 'light'}}
  function put(t){try{localStorage.setItem(K,t)}catch(e){}}
  function apply(t){
    h.setAttribute('data-theme',t);
    if(tc)tc.setAttribute('content',t==='dark'?'#07060f':'#fffaf0');
    if(b){b.setAttribute('aria-pressed',t==='dark'?'true':'false');b.setAttribute('aria-label',t==='dark'?'تفعيل الوضع الفاتح':'تفعيل الوضع الداكن')}
  }
  /* no transition on first paint: set theme before the toggle is ever used */
  apply(get());
  var lowMem=(navigator.deviceMemory!==undefined&&navigator.deviceMemory<=2)||/[?&]vt=0/.test(q);
  var busy=false;
  function flip(){
    var next=h.getAttribute('data-theme')==='dark'?'light':'dark';
    put(next);
    var reduce=window.matchMedia&&matchMedia('(prefers-reduced-motion:reduce)').matches;
    if(!lowMem&&!reduce&&document.startViewTransition&&b){
      var r=b.getBoundingClientRect(),x=r.left+r.width/2,y=r.top+r.height/2;
      var rad=Math.hypot(Math.max(x,innerWidth-x),Math.max(y,innerHeight-y));
      var t=document.startViewTransition(function(){apply(next)});
      t.ready.then(function(){
        h.animate({clipPath:['circle(0px at '+x+'px '+y+'px)','circle('+rad+'px at '+x+'px '+y+'px)']},{duration:520,easing:'cubic-bezier(.4,0,.2,1)',pseudoElement:'::view-transition-new(root)'});
      }).catch(function(){});
    }else{
      h.classList.add('tswitch');apply(next);
      setTimeout(function(){h.classList.remove('tswitch')},520);
    }
  }
  if(b)b.addEventListener('click',function(){if(busy)return;busy=true;flip();setTimeout(function(){busy=false},300)});
})();
