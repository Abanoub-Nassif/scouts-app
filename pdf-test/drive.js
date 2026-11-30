/* adds a full-screen button to the stock viewer toolbar. Real Fullscreen API when the browser allows it
   (Android Chrome does), otherwise the viewer frame fills the whole window with CSS. */
(function () {
  var d = document, fe = window.frameElement, cssOn = false;
  var IN = '<svg viewBox="0 0 24 24"><path d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5"/></svg>ملء الشاشة';
  var OUT = '<svg viewBox="0 0 24 24"><path d="M9 4v5H4M15 4v5h5M9 20v-5H4M15 20v-5h5"/></svg>إغلاق';
  function isFull() { return !!(d.fullscreenElement || d.webkitFullscreenElement) || cssOn; }
  function label() { b.innerHTML = isFull() ? OUT : IN; b.setAttribute('aria-label', isFull() ? 'إغلاق ملء الشاشة' : 'ملء الشاشة'); b.title = b.getAttribute('aria-label'); }
  function cssMode(on) {
    cssOn = on;
    try { if (fe) { fe.style.cssText = on ? 'position:fixed;inset:0;width:100vw;height:100vh;z-index:2147483000;background:#fff;border:0' : ''; } } catch (e) {}
    try { var p = window.parent.document.body; p.style.overflow = on ? 'hidden' : ''; } catch (e) {}
    label();
  }
  function toggle() {
    if (cssOn) return cssMode(false);
    if (d.fullscreenElement || d.webkitFullscreenElement) { (d.exitFullscreen || d.webkitExitFullscreen).call(d); return; }
    var el = d.documentElement, rq = el.requestFullscreen || el.webkitRequestFullscreen;
    if (rq && (d.fullscreenEnabled || d.webkitFullscreenEnabled)) {
      var r; try { r = rq.call(el); } catch (e) { return cssMode(true); }
      if (r && r.catch) r.catch(function () { cssMode(true); });
    } else cssMode(true);
  }
  var b = d.createElement('button'); b.id = 'fsBtn'; b.type = 'button'; b.onclick = toggle;
  var host = d.getElementById('toolbarViewerLeft') || d.getElementById('toolbarViewer');
  host.appendChild(b); label();
  d.addEventListener('fullscreenchange', label); d.addEventListener('webkitfullscreenchange', label);
})();
