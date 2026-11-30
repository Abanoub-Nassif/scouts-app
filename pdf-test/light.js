/* light reader: pdf.js 3.11.174 legacy, only the visible page +-1 is drawn, canvas pixels and DPR capped,
   pinch scales with CSS and redraws on release, the file is kept in the Cache API for offline */
(function () {
  var FILE = (location.search.match(/[?&]f=([^&]+)/) || [])[1];
  FILE = FILE ? decodeURIComponent(FILE) : 'sample.pdf';
  if (!/^[A-Za-z0-9_.\-]+\.pdf$/.test(FILE)) FILE = 'sample.pdf';   /* same folder only */
  var MAXPIX = 1.6e6, MAXDPR = 1.5, KEEP = 1;
  var sc = document.getElementById('sc'), pg = document.getElementById('pg'), msg = document.getElementById('msg'), pn = document.getElementById('pn');
  var doc = null, n = 0, ratio = 1.414, zoom = 1, tok = 0, obs = null, cur = 1, drawn = {}, busy = {};
  pdfjsLib.GlobalWorkerOptions.workerSrc = 'lib/pdf.worker.legacy.js';
  function fail(t) { msg.hidden = false; msg.textContent = t || 'الملف مش متاح دلوقتي.'; }
  function width() { return Math.max(200, Math.round((sc.clientWidth - 16) * zoom)); }
  function getBuf() {
    var key = new Request(new URL(FILE, location.href).href);
    return (self.caches ? caches.open('pdftest-v1') : Promise.reject()).then(function (c) {
      return c.match(key).then(function (r) {
        if (r) return r.arrayBuffer();
        return fetch(key).then(function (rr) { if (!rr.ok) throw 0; c.put(key, rr.clone()).catch(function () {}); return rr.arrayBuffer(); });
      });
    }).catch(function () { return fetch(FILE).then(function (r) { if (!r.ok) throw 0; return r.arrayBuffer(); }); });
  }
  function layout() {
    var w = width(), h = Math.round(w * ratio);
    pg.style.width = w + 'px';
    if (pg.children.length !== n) { pg.innerHTML = ''; for (var i = 1; i <= n; i++) { var d = document.createElement('div'); d.className = 'p'; d.dataset.p = i; pg.appendChild(d); } }
    [].forEach.call(pg.children, function (d) { d.style.width = w + 'px'; d.style.height = h + 'px'; d.innerHTML = ''; });
    drawn = {}; busy = {};
    watch();
  }
  function watch() {
    if (obs) obs.disconnect();
    obs = new IntersectionObserver(function () { update(); }, { root: sc, rootMargin: '0px', threshold: [0, 1] });
    [].forEach.call(pg.children, function (d) { obs.observe(d); });
    update();
  }
  function update() {
    if (!n) return;
    var mid = sc.scrollTop + sc.clientHeight / 2, best = 1, bd = 1e9;
    [].forEach.call(pg.children, function (d) { var c = d.offsetTop - 42 + d.offsetHeight / 2 + 0; var dd = Math.abs(c - mid + 42); if (dd < bd) { bd = dd; best = +d.dataset.p; } });
    cur = best; pn.textContent = cur + ' من ' + n;
    for (var i = 1; i <= n; i++) { if (Math.abs(i - cur) <= KEEP) draw(i); else free(i); }
  }
  function free(i) { if (!drawn[i]) return; var d = pg.children[i - 1]; if (d) d.innerHTML = ''; delete drawn[i]; }
  function draw(i) {
    if (drawn[i] || busy[i] || !doc) return; busy[i] = true; var t = tok;
    doc.getPage(i).then(function (page) {
      if (t !== tok) return;
      var v1 = page.getViewport({ scale: 1 }), cssW = width();
      var dpr = Math.min(window.devicePixelRatio || 1, MAXDPR), s = cssW / v1.width * dpr;
      var px = v1.width * s * v1.height * s; if (px > MAXPIX) s *= Math.sqrt(MAXPIX / px);
      var vp = page.getViewport({ scale: s }), c = document.createElement('canvas');
      c.width = Math.floor(vp.width); c.height = Math.floor(vp.height);
      return page.render({ canvasContext: c.getContext('2d', { alpha: false }), viewport: vp }).promise.then(function () {
        if (t !== tok) return; if (Math.abs(i - cur) > KEEP) return; var d = pg.children[i - 1]; if (!d) return; d.innerHTML = ''; d.appendChild(c); drawn[i] = 1;
      });
    }).catch(function () {}).then(function () { delete busy[i]; });
  }
  sc.addEventListener('scroll', function () { update(); }, { passive: true });
  /* pinch: CSS scale while the fingers move, one redraw on release */
  var d0 = 0, z0 = 1, k = 1;
  function dist(t) { var x = t[0].clientX - t[1].clientX, y = t[0].clientY - t[1].clientY; return Math.sqrt(x * x + y * y); }
  sc.addEventListener('touchstart', function (e) { if (e.touches.length === 2) { d0 = dist(e.touches); z0 = zoom; k = 1; } }, { passive: true });
  sc.addEventListener('touchmove', function (e) {
    if (!d0 || e.touches.length !== 2) return; e.preventDefault();
    k = Math.max(1, Math.min(4, z0 * dist(e.touches) / d0)) / z0;
    var r = sc.getBoundingClientRect();
    pg.style.transformOrigin = ((e.touches[0].clientX + e.touches[1].clientX) / 2 - r.left + sc.scrollLeft) + 'px ' + ((e.touches[0].clientY + e.touches[1].clientY) / 2 - r.top + sc.scrollTop) + 'px';
    pg.style.transform = 'scale(' + k + ')';
  }, { passive: false });
  function end(e) { if (!d0 || (e.touches && e.touches.length > 1)) return; var z = z0 * k; d0 = 0; pg.style.transform = ''; pg.style.transformOrigin = ''; setZoom(z); }
  sc.addEventListener('touchend', end); sc.addEventListener('touchcancel', end);
  function setZoom(z) {
    z = Math.max(1, Math.min(4, z)); if (Math.abs(z - zoom) < 0.02) return;
    var frac = sc.scrollHeight ? sc.scrollTop / sc.scrollHeight : 0; zoom = z; tok++; layout(); sc.scrollTop = frac * sc.scrollHeight; update();
  }
  document.getElementById('in').onclick = function () { setZoom(zoom * 1.4); };
  document.getElementById('out').onclick = function () { setZoom(zoom / 1.4); };
  getBuf().then(function (buf) {
    var copy = buf.slice(0);   /* getDocument detaches the buffer it is given */
    return pdfjsLib.getDocument({ data: copy, disableFontFace: false, isEvalSupported: false }).promise;
  }).then(function (d) {
    doc = d; n = d.numPages; return d.getPage(1);
  }).then(function (p1) {
    var v = p1.getViewport({ scale: 1 }); ratio = v.height / v.width; msg.hidden = true; layout();
  }).catch(function () { fail(); });
  window.__light = function () { return { n: n, zoom: zoom, cur: cur, drawn: Object.keys(drawn).length, canvases: document.querySelectorAll('.p canvas').length, cw: (document.querySelector('.p canvas') || {}).width || 0 }; };
})();
