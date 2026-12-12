const C='scouts-v106';
const A=['./','index.html','manifest.webmanifest','cloud.js','app.js','assets/app.css','assets/sheets.css','assets/dark.css','assets/theme.js','qrcode-lib.js','lock.js','dash/','dash/index.html','dash.css','dash.js','vendor/pdfjs/build/pdf.js','vendor/pdfjs/build/pdf.worker.js','vendor/pdfjs/web/viewer.html','vendor/pdfjs/web/viewer.css','vendor/pdfjs/web/viewer.js','vendor/pdfjs/web/locale/locale.properties','vendor/pdfjs/web/locale/ar/viewer.properties','vendor/pdfjs/web/images/loading-icon.gif','vendor/pdfjs/web/images/loading.svg','vendor/pdfjs/web/images/toolbarButton-pageUp.svg','vendor/pdfjs/web/images/toolbarButton-pageDown.svg','vendor/pdfjs/web/images/toolbarButton-zoomIn.svg','vendor/pdfjs/web/images/toolbarButton-zoomOut.svg','vendor/pdfjs/web/images/toolbarButton-download.svg','vendor/pdfjs/web/images/toolbarButton-print.svg','vendor/pdfjs/web/images/toolbarButton-menuArrow.svg','vendor/pdfjs/web/images/toolbarButton-secondaryToolbarToggle.svg','ui.js','assets/icons/logo-tile-256.webp','assets/icons/logo-emblem-512.webp','assets/icons/logo-emblem-768.webp','assets/icons/icon-192.png','assets/icons/icon-512.png','assets/icons/apple-touch-180.png'];
self.addEventListener('install',e=>{
  e.waitUntil(caches.open(C).then(c=>Promise.all(A.map(u=>c.add(u).catch(()=>console.warn('precache miss',u))))).then(()=>self.skipWaiting()));
});
self.addEventListener('activate',e=>{
  e.waitUntil(
    caches.keys()
      .then(k=>Promise.all(k.filter(x=>x!==C).map(x=>caches.delete(x))))
      .then(()=>self.clients.claim())
      .then(()=>self.clients.matchAll({type:'window'}).then(cs=>cs.forEach(c=>c.postMessage({type:'SW_ACTIVE',version:C}))))
      .catch(()=>{})
  );
});
self.addEventListener('message',e=>{if(e.data&&e.data.type==='SKIP_WAITING')self.skipWaiting();});
self.addEventListener('fetch',e=>{
  const req=e.request;
  if(req.method!=='GET')return;
  const url=new URL(req.url);
  if(url.origin!==location.origin)return;
  if(url.searchParams.has('__ping'))return; /* reachability is network-only, never cached */
  if(req.mode==='navigate'){
    e.respondWith(
      fetch(req.url,{cache:'no-store',credentials:'same-origin'})
        .then(r=>{
          if(r.redirected)return Response.redirect(r.url,307);
          if(r&&r.ok){const c=r.clone();const k=url.pathname.replace(/\/$/,'/index.html');caches.open(C).then(x=>x.put(new Request(url.origin+k),c)).catch(()=>{});}
          return r;
        })
        .catch(()=>{const k=url.pathname.replace(/\/$/,'/index.html');return caches.match(url.origin+k,{ignoreSearch:true}).then(r=>r||caches.match(url.pathname.indexOf('/dash')>-1?'dash/index.html':'index.html',{ignoreSearch:true})).then(r=>r||Response.error())})
    );
    return;
  }
  e.respondWith(
    fetch(req)
      .then(r=>{if(r&&r.ok){const c=r.clone();caches.open(C).then(x=>x.put(req,c)).catch(()=>{});}return r;})
      .catch(()=>caches.match(req,{ignoreSearch:true}).then(r=>r||Promise.reject(new Error('offline'))))
  );
});
