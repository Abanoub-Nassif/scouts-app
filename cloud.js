function D(sel,ev,fn){const e=document.querySelector(sel);if(e)e.addEventListener(ev,fn)}
/* =========================================================================
   cloud.js — the real backend for كشافة مارمينا وأبي سيفين
   Firebase Auth + Firestore, Cloudinary for media (via the storage router).
   It sits on top of the approved prototype UI: the design and every screen
   stay exactly as they were, this file replaces only the data underneath.
   ========================================================================= */

const FB = {
  apiKey: "AIzaSyDNSEom4RpU_pvW_Xw4E9qktCdtPG4PDIo",
  authDomain: "scouts-marmina.firebaseapp.com",
  projectId: "scouts-marmina",
  storageBucket: "scouts-marmina.firebasestorage.app",
  messagingSenderId: "754860431875",
  appId: "1:754860431875:web:db16620e0d143d38c20c36"
};
firebase.initializeApp(FB);
const fdb = firebase.firestore();
try { fdb.enablePersistence({ synchronizeTabs: true }).catch(() => {}); } catch (e) {}
const fauth = firebase.auth();

/* ------------------------------------------------------------------ stages
   Data-driven: the three stages, each with the boys' and girls' name.
   Content is per stage; only the label follows the member's gender.        */
let STAGES = [
  { k: 'a', m: 'أشبال', f: 'زهرات' },
  { k: 'k', m: 'كشافة', f: 'مرشدات' },
  { k: 'm', m: 'متقدم', f: 'رائدات' }
];
function stageLabel(k, g) {
  if (k === 'all') return 'كل المراحل';
  const s = STAGES.find(x => x.k === k);
  if (!s) return k || '';
  return (g === 'f' ? (s.f || s.m) : s.m);
}
function stageKey(v) {
  if (!v) return '';
  const s = STAGES.find(x => x.k === v || x.m === v || x.f === v);
  return s ? s.k : v;
}

/* --------------------------------------------------------------- storage
   Router: providers in order, first one with room wins. v1 ships Cloudinary. */
const ROUTER = {
  providers: [
    { id: 'cloudinary', cloud: 'btzuhvgh', preset: 'scouts_unsigned', quotaGB: 25 }
  ],
  pick() { return this.providers[0]; }
};
async function uploadMedia(file, kind) {
  const p = ROUTER.pick();
  const type = kind === 'image' ? 'image' : (kind === 'video' ? 'video' : 'raw');
  const url = 'https://api.cloudinary.com/v1_1/' + p.cloud + '/' + type + '/upload';
  const fd = new FormData();
  fd.append('file', file);
  fd.append('upload_preset', p.preset);
  fd.append('folder', 'scouts');
  const r = await fetch(url, { method: 'POST', body: fd });
  const j = await r.json().catch(() => ({}));
  if (!j.secure_url) throw new Error((j.error && j.error.message) || 'فشل الرفع');
  /* Cloudinary reports the clip's duration itself, but its width/height are the frame's before the
     rotation matrix is applied: a phone clip shot upright comes back 1920x1080, and a box built
     from that number turns the picture sideways. The element reports what is drawn. */
  let w = +j.width || 0, h = +j.height || 0, measured = true;
  if (type === 'video') { const s = await drawnSize(file, w, h); w = s.w; h = s.h; measured = s.measured; }
  return { provider: p.id, url: j.secure_url, pid: j.public_id, bytes: j.bytes || file.size, k: kind,
           dur: +j.duration || 0, w: w, h: h, measured: measured };
}

/* the size the viewer actually sees. A <video> element applies the clip's rotation and reports
   videoWidth/videoHeight after it. Measured: the upload response is not reliable for this (one
   rotated clip came back already drawn, 1080x1920 with rotation 270 on a 1920x1080 frame), so when
   the element cannot report, its numbers are used as they are and never swapped by hand. */
function drawnSize(file, w, h) {
  const base = { w: w, h: h, measured: false };
  return new Promise(res => {
    if (!file || typeof URL === 'undefined' || !URL.createObjectURL) return res(base);
    const el = document.createElement('video');
    let url = '', done = false;
    const fin = v => {
      if (done) return;
      done = true;
      clearTimeout(t);
      el.removeAttribute('src');
      try { el.load(); } catch (e) {}
      if (url) URL.revokeObjectURL(url);
      res(v);
    };
    const t = setTimeout(() => fin(base), 4000);
    el.preload = 'metadata';
    el.muted = true;
    el.onloadedmetadata = () => fin(el.videoWidth && el.videoHeight
      ? { w: el.videoWidth, h: el.videoHeight, measured: true } : base);
    el.onerror = () => fin(base);
    try { url = URL.createObjectURL(file); el.src = url; } catch (e) { fin(base); }
  });
}

/* seconds -> 0:04, the shape the library card and the player show */
function fmtSec(n) {
  n = Math.max(0, Math.round(+n || 0));
  return Math.floor(n / 60) + ':' + String(n % 60).padStart(2, '0');
}
/* what a video item carries from now on: the 720 copy, its poster, the duration and the real
   size, so neither the site nor the app has to guess the length from the stream */
async function videoFields(up) {
  /* the browser could not read the drawn size (an mkv/avi it cannot decode, or the timeout): store
     no size and no copy, and let itemPlayUrl build w_720 on the fly. Cloudinary takes the height
     from the clip's own shape, so nothing can come out bigger than the upload */
  if (up.measured === false) {
    /* over the limit as well: a transformation of it would be refused, so the upload itself plays */
    if ((+up.bytes || 0) > 40 * 1024 * 1024) {
      const big = { no720: 1 };
      if (up.dur) big.dur = fmtSec(up.dur);
      return big;
    }
    const u = playUrl(up.url, null);
    const p = posterFrom720(u);
    await prewarm(u);
    if (p) prewarm(p);
    const only = {};
    if (p) only.poster = p;
    if (up.dur) only.dur = fmtSec(up.dur);
    return only;
  }
  const d = v720Dims(up.w, up.h);
  /* the free plan refuses to transform a clip over 40 MB (and cannot size one we know nothing
     about): keep the upload as it is and let the player open the original rather than a 400 */
  if (!d || (+up.bytes || 0) > 40 * 1024 * 1024) {
    const plain = { w: up.w || 0, h: up.h || 0, no720: 1 };
    if (up.dur) plain.dur = fmtSec(up.dur);
    return plain;
  }
  /* stored in the shape the player will ask for: a .mov upload is cleaned to .mp4 on its way to
     the player, and a copy rendered under one key must not be asked for under another */
  const url720 = cleanUrl(playUrl(up.url, d, true));
  const poster = posterFrom720(url720);
  /* render both now, so the first viewer gets a static file with ranges */
  await prewarm(url720);
  if (poster) prewarm(poster);
  const f = { url720, w: up.w || 0, h: up.h || 0 };
  if (poster) f.poster = poster;
  if (up.dur) f.dur = fmtSec(up.dur);
  return f;
}

/* a member's cropped photo becomes the saved photo. Only the cropped square (256 px) is uploaded, so the
   original never leaves the phone; its URL is then written to the member's OWN record, photo field only
   (the rules already allow exactly that and nothing else). */
function dataUrlToBlob(u) {
  const m = /^data:(image\/(?:jpeg|png|webp));base64,([A-Za-z0-9+\/=]+)$/.exec(u || '');
  if (!m) return null;
  const bin = atob(m[2]), a = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) a[i] = bin.charCodeAt(i);
  return new Blob([a], { type: m[1] });
}
async function saveMyPhotoCloud(dataUrl) {
  if (!CUR || !CUR.uid) return '';
  const blob = dataUrlToBlob(dataUrl);
  if (!blob || blob.size > 300000) throw new Error('bad photo');
  const up = await uploadMedia(blob, 'image');
  const url = safePhoto(up.url);
  if (!url || url.indexOf('https://res.cloudinary.com/') !== 0) throw new Error('bad url');
  await fdb.collection('members').doc(CUR.uid).update({ photo: url });
  CUR.photo = url;
  return url;
}

/* ---------------------------------------------------------------- state */
let CUR = null;            // my member document (raw)
let ready = false;
/* MEMBERS and ADMINS already exist in the prototype script (same global
   scope); we only refill them, never redeclare. */
let unsub = [];

/* the prototype declared these; we replace the contents, never the binding */
function fillArray(arr, items) { arr.length = 0; items.forEach(x => arr.push(x)); }

const nameKey = n => String(n || '').trim().replace(/\s+/g, ' ');
/* the login doc id is a hash of the name, so a member can only be found by
   someone who already knows the exact name; the doc holds only an email. */
async function loginKey(name) {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(nameKey(name)));
  return [...new Uint8Array(buf)].map(b => b.toString(16).padStart(2, '0')).join('');
}
function rnd(n) { const a = new Uint32Array(n); crypto.getRandomValues(a); return a; }
function randDigits(len) { return [...rnd(len)].map(x => String(x % 10)).join(''); }
function randToken() {
  const c = 'abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  return [...rnd(24)].map(x => c[x % c.length]).join('');
}
/* The card IS the member's password. There is no server to mint custom
   tokens on the free plan, so encrypting the password under a key that the
   same document hands out was theatre: any admin could open it. Instead the
   card token document holds {e, uid, p} and is readable only by whoever
   knows the token (24 random chars). The members document never holds a
   password, and an admin can reset one but the UI never lists them.        */
const codeOf = uid => 'SC-' + String(uid).slice(-6).toUpperCase();

/* map a member document into the shape the prototype's screens expect */
function toRow(d) {
  return {
    id: esc(d.code || codeOf(d.uid)), uid: d.uid,
    n: esc(d.n || ''), s: esc(d.s || 'k'), g: d.g === 'f' ? 'f' : 'm', r: esc(d.r || 'member'), role: esc(d.r || 'member'),
    bd: esc(d.bd || ''), phone: esc(d.phone || ''), join: esc(d.join || ''),
    dad: esc(d.dad || ''), dadPh: esc(d.dadPh || ''), mom: esc(d.mom || ''), momPh: esc(d.momPh || ''),
    addr: esc(d.addr || ''), notes: esc(d.notes || ''), photo: safePhoto(d.photo),
    e: d.e || '', tok: safeTok(d.tok)
  };
}

/* -------------------------------------------------------------- splash
   Stays up until auth resolves and the first data arrives, then fades. */
let _splashDone = false, _expQ = 0, _gotQ = 0, _settled = false;
/* every readable scope answers (or fails) before the splash lifts, so the first
   thing on screen is the finished page instead of skeletons that get replaced */
function settleOne() {
  _gotQ++;
  if (_settled || !_expQ || _gotQ < _expQ) return;
  _settled = true;
  hideSplash();
}
function hideSplash() {
  if (_splashDone) return;
  _splashDone = true;
  const b = document.getElementById('boot');
  if (!b) return;
  b.classList.add('out');
  setTimeout(() => { try { b.remove(); } catch (e) {} }, 600);
}
function splashCap() { setTimeout(hideSplash, 6500); }   /* fallback only: slow or dead network */

/* ------------------------------------------------------------------ boot */
async function boot() {
  const lg = document.getElementById('boot-logo');
  if (lg && !lg.getAttribute('src')) lg.src = (location.pathname.indexOf('/dash/')>-1?'../':'')+'assets/icons/logo-emblem-768.webp';
  splashCap();
  bootWatchdog();   /* a stalled sign-in or first load shows retry instead of an endless skeleton */
  /* persistent login: a saved session opens straight into the account from the cache;
     Firebase verifies in the background and signs out / routes to login if it fails */
  try {
    const c = JSON.parse(localStorage.getItem('scouts-sess') || 'null');
    if (c && c.uid && c.m && typeof c.m.n === 'string') {
      setMe({ n: esc(c.m.n), s: esc(c.m.s || ''), i: esc(c.m.i || ''), r: esc(c.m.r || 'member'), g: c.m.g === 'f' ? 'f' : 'm', photo: safePhoto(c.m.photo || '') });
      window.__scoutsRouted = true;
      if (typeof applyHash === 'function') applyHash();
    }
  } catch (e) {}
  // stage list from config (falls back to the built-in three)
  try {
    const c = await fdb.collection('config').doc('app').get();
    if (c.exists && Array.isArray(c.data().stages) && c.data().stages.length) {
      STAGES = c.data().stages;
      STAGES.forEach(s => { SNAME[s.k] = s.m; DST[s.k] = s.m; });
      SNAME.all = 'للكل';
    }
  } catch (e) {}
  fauth.onAuthStateChanged(async user => {
    unsub.forEach(f => { try { f(); } catch (e) {} }); unsub = [];
    if (!user) {
      CUR = null; me = null; authed = false; try { localStorage.removeItem('scouts-sess'); } catch (e) {}
      fillArray(NEWS, []); fillArray(LIB, []); fillArray(MEMBERS, []); fillArray(ADMINS, []);
      renderAll(); window.__scoutsRouted = true; go('login', false); hideSplash(); return;
    }
    try {
      const snap = await fdb.collection('members').doc(user.uid).get();
      if (!snap.exists) { toast('الحساب مش متسجل كعضو',1); await fauth.signOut(); return; }
      CUR = Object.assign({ uid: user.uid }, snap.data());
      afterLogin();
      watchAll();
      bootWatchdog();
      /* the first applyHash() ran while we were still signed out, so it parked
         us on the login page: route again now that we know who this is, and
         honour the page the visitor was on (or asked for) before signing in */
      window.__scoutsRouted = true;
      let want = '';
      try { want = sessionStorage.getItem('scouts-want') || ''; } catch (e) {}
      if (want) {
        try { sessionStorage.removeItem('scouts-want'); } catch (e) {}
        if (want !== 'login' && location.hash.replace('#', '') !== want) { try { location.hash = '#' + want; } catch (e) {} }
      }
      if (typeof applyHash === 'function') applyHash();
    } catch (e) {
      toast('مشكلة في النت، جرب تاني',1);
      bootStalled();
    }
  });
}

function afterLogin() {
  const m = CUR;
  try { localStorage.removeItem('scouts-me'); } catch (e) {}
  setMe({ n: esc(m.n), s: stageLabel(m.s, m.g), i: esc(m.code || codeOf(m.uid)), r: esc(m.r || 'member'), g: m.g === 'f' ? 'f' : 'm', photo: safePhoto(m.photo) });
  try { const ph = safePhoto(m.photo) || ''; localStorage.setItem('scouts-sess', JSON.stringify({ uid: m.uid, m: { n: m.n, s: stageLabel(m.s, m.g), i: m.code || codeOf(m.uid), r: m.r || 'member', g: m.g === 'f' ? 'f' : 'm', photo: ph.length < 3000 ? ph : '' } })); } catch (e) {}
  loadMyToken();
}

/* My own card token lives only in qr/<token>, which anyone holding the token
   can read. A signed-in member may also list the card document whose uid is
   their own (one rules line), so their profile can draw the real card. */
async function loadMyToken() {
  if (!CUR || CUR.tok) return;
  try {
    const snap = await fdb.collection('qr').where('uid', '==', CUR.uid).limit(1).get();
    if (snap.empty) return;
    CUR.tok = snap.docs.map(d => d.id).sort()[0];
    const row = MEMBERS.find(x => x.uid === CUR.uid || x.id === (CUR.code || codeOf(CUR.uid)));
    if (row) row.tok = CUR.tok;
    if (typeof drawProfileQR === 'function') drawProfileQR();
  } catch (e) { /* no card, or the rules line is not published yet */ }
}

/* live data. Rules are per-document, so every query must be provably
   restricted: one equality filter per query, no orderBy (that would need a
   composite index), sorted here instead. */
/* ---------- real data readiness (no timers): the UI shows skeletons until the
   first snapshots for posts and library have actually arrived; a failed first
   load shows a retry instead of an empty list or an endless spinner. */
function bootArrived(kind) {
  if (typeof BOOT === 'undefined') return;
  if (BOOT[kind]) return;
  BOOT[kind] = true;
  if (BOOT.posts && BOOT.library && !BOOT.done) { BOOT.done = true; BOOT.fail = false; if (typeof renderAll === 'function') renderAll(); }
}
function bootFailed(kind) {
  if (typeof BOOT === 'undefined') return;
  if (BOOT[kind] || BOOT.done) return;              /* cached data already on screen */
  BOOT.fail = true;
  if (typeof renderAll === 'function') renderAll();
  hideSplash();
}
function bootStalled() {
  if (typeof BOOT === 'undefined') return;
  if (BOOT.done || BOOT.fail) return;
  BOOT.fail = true;
  if (typeof renderAll === 'function') renderAll();
  hideSplash();
}
function bootWatchdog() {
  setTimeout(() => { bootStalled(); }, 12000);   /* only fires when the first data never came */
}
function retryBoot() {
  window.__rc=(window.__rc||0)+1;
  if (typeof BOOT === 'undefined') return;
  const has = (typeof NEWS !== 'undefined' && NEWS.length) || (typeof LIB !== 'undefined' && LIB.length);
  BOOT.fail = false;
  if (has) { BOOT.posts = true; BOOT.library = true; BOOT.done = true; }   /* already-settled data stays settled */
  else { BOOT.posts = false; BOOT.library = false; BOOT.done = false; }
  if (typeof renderAll === 'function') renderAll();
  if (typeof CUR === 'undefined' || !CUR) { location.reload(); return; }   /* sign-in never completed */
  try { unsub.forEach(f => { try { f(); } catch (e) {} }); } catch (e) {}
  unsub = [];
  try { watchAll(); bootWatchdog(); } catch (e) {}
}
function watchAll() {
  const st = stageKey((CUR && CUR.s) || 'k') || 'k';
  const sup = (typeof isSup === 'function' && isSup());
  const SRC = { posts: {}, library: {} };
  const mergeAll = kind => { const m = new Map(); Object.values(SRC[kind]).forEach(rows => rows.forEach(r => m.set(r.id, r))); return [...m.values()].sort((x, y) => (y.ts || 0) - (x.ts || 0)); };
  /* one trailing paint for a burst of snapshots (the owner reads 11 scopes) */
  let paintT = null;
  const paint = () => {
    if (paintT) return;
    paintT = setTimeout(() => {
      paintT = null;
      renderAll(); if (window.renderDash) renderDash(); if (VIEW && typeof renderView === 'function') renderView();
    }, 120);
  };
  const addP = (key, rows) => { SRC.posts[key] = rows.filter(r => r._kind === 'news'); fillArray(NEWS, mergeAll('posts')); bootArrived('posts'); paint(); };
  const addL = (key, rows) => { SRC.library[key] = rows; fillArray(LIB, mergeAll('library')); bootArrived('library'); paint(); };
  const pq = (val, kind) => { let answered = false; const done = () => { if (!answered) { answered = true; settleOne(); } };
    return fdb.collection(kind).where('s', '==', val).orderBy('ts', 'desc').limit(120).onSnapshot(sn => {
    const rows = sn.docs.map(d => kind === 'library' ? libRow(d.id, d.data()) : postRow(d.id, d.data()));
    if (kind === 'library') addL(val, rows); else addP(val, rows);
    done();
  }, () => { done(); bootFailed(kind); }); };
  /* which scopes this account may read: the rules let the owner and the super
     admins read every stage, a stage admin their own stage plus admins-only,
     a member only 'all' and their own stage */
  let scopes = sup ? ['all'].concat(STAGES.map(x => x.k), ['admins'])
                   : ['all', st].concat(isAdm() ? ['admins'] : []);
  scopes = scopes.filter((v, i, a) => v && a.indexOf(v) === i);
  _expQ = scopes.length * 2; _gotQ = 0; _settled = false;   /* posts + library for every scope */
  scopes.forEach(v => { unsub.push(pq(v, 'posts')); unsub.push(pq(v, 'library')); });
  if (isAdm()) {
    /* a stage admin may only list their own stage (the rules require the filter) */
    const mq = (typeof isSup === 'function' && isSup()) ? fdb.collection('members') : fdb.collection('members').where('s', '==', (CUR && CUR.s) || 'k');
    unsub.push(mq.onSnapshot(sn => {
      const rows = sn.docs.map(d => toRow(Object.assign({ uid: d.id }, d.data())));
      fillArray(MEMBERS, rows);
      fillArray(ADMINS, rows.filter(r => r.r === 'stage' || r.r === 'super' || r.r === 'owner'));
      if(window.renderDash)if(window.renderDash)renderDash(); if(window.renderAdmins)if(window.renderAdmins)renderAdmins();
      /* the honorific (المالك / القائد) comes from the admin record, so re-render the name once the members arrive */
      if(me)setName(me.n);
      /* the dashboard header is painted from the signed-in role. On a direct load
         of dash/ that happened before the session resolved, so the owner could be
         left looking at "لوحة القائد": paint it again now that the members are in */
      if(me && typeof applyRole === 'function') applyRole();
      renderAll();
    }, () => {}));
  }
}

/* Cloudinary serves any size from the same URL: cards take a 640px copy instead of
   the original upload (two of them were 1.6 MB each) */
function thumbUrl(u, w) {
  if (!u || u.indexOf('res.cloudinary.com') < 0 || u.indexOf('/upload/') < 0) return u;
  if (u.indexOf('/video/upload/') > -1) return u;              /* video keeps its own URLs */
  if (/\/upload\/[a-z]+[_,][^\/]*\//.test(u)) return u;      /* already transformed (f_auto,q_auto,w_640/...) */
  return u.replace('/upload/', '/upload/f_auto,q_auto,w_' + w + '/');   /* lands before the version segment */
}
/* the copy the player streams. The original upload is what the phone camera produced (1080p,
   several Mbps) and that is what used to stall; a 720p h264/aac copy is ~6x smaller and
   Cloudinary still answers byte ranges on it. The app does the same in data.dart playUrl().
   Both sides of the copy are rounded to a multiple of 16: some hardware decoders pad a frame
   up to 16 and paint the pad green, which is the strip Bebo saw. c_scale with the computed
   size keeps the whole picture (c_fill would crop it). */
function v16(n) { return Math.max(16, Math.round(n / 16) * 16); }
/* the size of the 720 copy for a clip of w x h: same shape, capped at 720x1280 portrait
   and 1280x720 landscape, every side a multiple of 16 */
function v720Dims(w, h) {
  w = +w || 0; h = +h || 0;
  if (!w || !h) return null;
  const portrait = h >= w;
  const k = Math.min((portrait ? 720 : 1280) / w, (portrait ? 1280 : 720) / h, 1);
  return { w: v16(w * k), h: v16(h * k) };
}
function v720Trans(d, box) {
  /* a fresh upload was measured as it is drawn, so its box can be asked for exactly: both sides
     stay a multiple of 16, which keeps a decoder from painting a green pad. A document stored
     earlier may carry a size taken before the rotation was applied, and for those the width alone
     is asked for: Cloudinary then takes the height from the clip's own shape, so a wrong height
     cannot turn a portrait clip landscape the way c_scale,w_1280,h_720 did */
  const size = !d ? 'w_720' : (box ? 'c_scale,w_' + d.w + ',h_' + d.h : 'c_scale,w_' + d.w);
  /* Main at level 4.0: 720x1280 at 60fps is 216000 macroblocks a second, twice what Main 3.1
     allows, and a phone's decoder refuses a stream over its level while a browser plays it anyway.
     Main is the profile every decoder reads, so the level is the only thing raised */
  return size + ',q_auto:eco,vc_h264:main:4.0,ac_aac,f_mp4';
}
function playUrl(u, d, box) {
  if (!u || u.indexOf('res.cloudinary.com') < 0 || u.indexOf('/video/upload/') < 0) return u;
  /* a recording is not a clip: asking for a 720 video copy of it renames the public id and the
     file goes 404. Cloudinary keeps audio under /video/upload/, so the extension decides, and it
     is read off the path: a URL with a query still ends in the file's own name */
  if (/\.(m4a|mp3|aac|wav|ogg|oga|opus|flac)$/i.test(u.split('?')[0])) return u;
  if (/\/video\/upload\/[a-z]+[_,][^\/]*\//.test(u)) return u;   /* already transformed */
  return u.replace('/video/upload/', '/video/upload/' + v720Trans(d, box) + '/');
}
/* the 720 URL stored with the item at upload time; a video uploaded before this existed
   has no url720, so build the same URL from its own size when the doc carries w/h */
function itemDims(o) { const w = +((o && o.w) || 0), h = +((o && o.h) || 0); return (w && h) ? v720Dims(w, h) : null; }
/* a stored URL is cleaned on its way to the player: the level a phone's decoder refuses is
   replaced, and the container asked for is mp4 whatever the upload was called, so the path ends
   with .mp4. An image keeps its own extension, and so does a sound file: an .m4a sent through the
   video branch would be asked for as .m4a.mp4, which is a public id Cloudinary does not have */
function cleanUrl(u) {
  if (!u || u.indexOf('/video/upload/') < 0) return u || '';
  const out = u.replace(/vc_h264:main:3\.1/g, 'vc_h264:main:4.0');
  const q = out.indexOf('?');
  const path = q < 0 ? out : out.slice(0, q);
  const tail = q < 0 ? '' : out.slice(q);
  if (/\.(jpe?g|png|webp|gif|avif)$/i.test(path)) return out;
  if (/\.(m4a|mp3|aac|wav|ogg|oga|opus|flac)$/i.test(path)) return out;
  if (/\.(mov|m4v|3gp|webm|mkv|avi|mpg|mpeg)$/i.test(path)) return path.replace(/\.(mov|m4v|3gp|webm|mkv|avi|mpg|mpeg)$/i, '.mp4') + tail;
  if (/\.mp4$/i.test(path)) return out;
  return path + '.mp4' + tail;
}
function itemPlayUrl(o) {
  if (!o) return '';
  if (o.url720) return cleanUrl(o.url720);
  /* too big to transform: the upload itself, handed over exactly as it was stored. Rewriting it
     would ask Cloudinary for a transformation the plan refuses on a file over 40 MB */
  if (o.no720) return o.url || o.src || '';
  return cleanUrl(playUrl(o.url || o.src || '', itemDims(o)));
}
/* a frame of the 720 copy, used as the card poster */
function posterFrom720(u) {
  if (!u || u.indexOf('/video/upload/') < 0) return '';
  /* the frame has to come back as an image: the whole transformation is replaced, not
     prefixed. A 720 copy carries f_mp4, and Cloudinary follows the f_ before the file
     extension, so leaving it in answered with a ~900KB mp4 instead of a jpeg */
  return u.replace(/\/video\/upload\/(?:[a-z]+[_,][^\/]*\/)?/, '/video/upload/so_0.5,w_720,q_auto,f_jpg/')
          .replace(/\.(mp4|mov|webm|m4v|3gp)(\?.*)?$/i, '.jpg');
}
/* Cloudinary answers a transformation that does not exist yet by streaming it while it renders:
   HTTP 200, no content-length, no byte ranges. A player that gets that cannot know the
   duration, so it shows 0:00 and the audio stops. One GET after the upload renders the copy
   for good; every later request is a static file with ranges. */
async function prewarm(u) {
  if (!u) return false;
  try {
    const r = await fetch(u, { cache: 'no-store' });
    if (!r.ok) return false;
    if (r.body && r.body.getReader) { const rd = r.body.getReader(); try { await rd.read(); } catch (e) {} try { rd.cancel(); } catch (e) {} }
    else { await r.blob(); }
    return true;
  } catch (e) { return false; }
}
function postRow(id, d) {
  return {
    id, _kind: d.kind || 'news', s: esc(d.s || 'all'), adm: d.adm ? 1 : 0,
    t: esc(d.t || ''), body: esc(d.body || ''), by: esc(d.by || ''), ic: /^[a-z]{2,12}$/.test(d.ic || '') ? d.ic : 'star',
    pin: d.pin ? 1 : 0, w: ago(d.ts), ts: d.ts || 0, uid: String(d.uid || ''), ph: safeUrl(d.ph || ''),
    media: (d.media || []).map(m => ({ k: m.k === 'video' ? 'video' : 'image', src: safeUrl(m.url), thumb: thumbUrl(safeUrl(m.url), 640),
      url720: safeUrl(m.url720 || ''), poster: safeUrl(m.poster || ''), w: +m.w || 0, h: +m.h || 0, no720: +m.no720 || 0, dur: String(m.dur || '') })).filter(m => m.src)
  };
}
function libRow(id, d) {
  return {
    id, s: esc(d.s || 'all'), t: esc(d.t || ''), k: ['pdf', 'video', 'audio'].includes(d.kind) ? d.kind : 'pdf', pin: d.pin ? 1 : 0,
    col: parseInt(d.col, 10) || 0, sz: esc(d.sz || ''), dur: esc(d.dur || ''), pg: parseInt(d.pg, 10) || 0,
    url: safeUrl(d.url), poster: safeUrl(d.poster), url720: safeUrl(d.url720 || ''), w: +d.w || 0, h: +d.h || 0, no720: +d.no720 || 0, by: esc(d.by || ''), ts: +d.ts || 0,
    coverURL: (typeof coverCacheGet === 'function' ? coverCacheGet(id) : '') || undefined,
    pid: String(d.pid || ''), provider: String(d.provider || ''), uid: String(d.uid || '')
  };
}
function ago(ts) {
  if (!ts) return 'دلوقتي';
  const s = Math.max(1, Math.floor((Date.now() - ts) / 1000));
  if (s < 60) return 'دلوقتي';
  if (s < 3600) return 'منذ ' + Math.floor(s / 60) + ' دقيقة';
  if (s < 86400) return 'منذ ' + Math.floor(s / 3600) + ' ساعة';
  if (s < 172800) return 'أمس';
  if (s < 2592000) return 'منذ ' + Math.floor(s / 86400) + ' يوم';
  return new Date(ts).toLocaleDateString('ar-EG');
}

/* ------------------------------------------------------------ identities */
function dispName(m) {
  if (!m) return '';
  const a = admOf(m);
  if (a) return ttl(a) + a.n;
  const mem = MEMBERS.find(x => x.n === m.n || (m.i && x.id === m.i));
  if (mem && mem.r === 'stage') return lw(mem.g) + ' ' + mem.n;
  return m.n || '';
}
function admOf(m) {
  if (!m) return null;
  return ADMINS.find(a => (m.i && a.id === m.i) || (m.n && a.n === m.n)) || null;
}
function phOf(m) {
  const a = m && admOf(m);
  return (m && (m.photo || (a && a.photo))) || '';
}

/* ------------------------------------------------------------------ login */
function loginErrorText(code) {
  if (code === 'auth/wrong-password' || code === 'auth/invalid-credential' || code === 'auth/invalid-login-credentials') return 'كلمة السر غلط';
  if (code === 'auth/user-not-found') return 'الاسم ده مش موجود';
  if (code === 'auth/too-many-requests') return 'محاولات كتير، استنى شوية وجرب';
  if (code === 'auth/network-request-failed') return 'النت واقع، جرب تاني';
  return 'مش قادر أدخلك، جرب تاني';
}
async function cloudLogin() {
  const n = $('#login-name').value.trim(), p = $('#login-pass').value.trim();
  if (!n || !p) { toast('اكتب الاسم وكلمة السر',1); return; }
  try {
    const l = await fdb.collection('logins').doc(await loginKey(n)).get();
    if (!l.exists) { toast('الاسم ده مش موجود، كلم الأدمن',1); return; }
    await fauth.signInWithEmailAndPassword(l.data().e, p);
    toast('تم الدخول بنجاح');
  } catch (e) {
    toast(loginErrorText(e && e.code),1);
  }
}

/* QR: the card carries a token; the token document holds the credentials. */
async function cloudLoginToken(token) {
  try {
    const q = await fdb.collection('qr').doc(String(token).trim()).get();
    if (!q.exists) { msg('الكارت ده مش متسجل', 1); return false; }
    const d = q.data();
    const pass = d.p;
    if (!pass) { msg('الكارت ده مش شغال، كلم الأدمن', 1); return false; }
    await fauth.signInWithEmailAndPassword(d.e, pass);
    return true;
  } catch (e) {
    msg('الكارت ده مش شغال، كلم الأدمن', 1);
    return false;
  }
}

/* the prototype calls accept(text) with whatever the scanner read.
   randToken() makes 24-char cards; a few cards printed earlier by
   tools/owner-card.py carry 26, so both lengths are read. */
function cardToken(text) {
  /* a card token is 24 characters. A few cards were minted at 26 before the
     tools agreed on one length, so both lengths are read; 25 and 27 are not
     tokens. */
  const m = String(text || '').match(/[?&#]q=([A-Za-z0-9]{24}(?:[A-Za-z0-9]{2})?)(?![A-Za-z0-9])/);
  return m ? m[1] : (String(text || '').match(/^[A-Za-z0-9]{24}(?:[A-Za-z0-9]{2})?$/) ? String(text).trim() : null);
}
accept = function (text) {
  /* an identification card carries no credential: it says whose card it is */
  const id = typeof dec === 'function' ? dec(text) : null;
  if (id && id.r && id.r !== 'member') { msg('الكارت ده للتعريف بس — الدخول بالاسم والباسورد', 1); return false; }
  /* every card with a token is a login card, admins included: the token document
     holds the credentials, so scanning it signs in as whoever it belongs to */
  const tok = cardToken(text);
  if (!tok) { msg('الكود ده مش كارت', 1); return false; }
  msg('بندخلك…');
  cloudLoginToken(tok).then(ok => {
    if (!ok) return;
    $('#scanner').classList.add('done');
    toast('تم الدخول');
    stopScan(true);
    setTimeout(() => { $('#scanner').classList.remove('done'); if (cur() === 'qr') go('home'); }, 600);
  });
  return true;
};

/* ----------------------------------------------------------------- logout */
document.addEventListener('click', e => {
  if (e.target.closest('#logout-btn')) {
    e.preventDefault(); e.stopPropagation();
    fauth.signOut().then(async () => {
      toast('تم تسجيل الخروج');
      /* wipe the account data cached on this device (session, local Firestore cache); the app shell stays cached */
      try { Object.keys(localStorage).filter(k => k.indexOf('scouts-') === 0 || k.indexOf('firestore_') === 0 || k.indexOf('firebase:') === 0).forEach(k => localStorage.removeItem(k)); } catch (e) {}
      try { await fdb.terminate(); await fdb.clearPersistence(); } catch (e) {}
      setTimeout(() => { try { location.hash = '#login'; location.reload(); } catch (e) {} }, 700);
    });
  }
}, true);

/* ------------------------------------------------------------- publishing */
sendPost = async function () {
  const t = document.querySelector('#post-title').value.trim();
  if (!t) { toast('اكتب العنوان الأول',1); document.querySelector('#post-title').focus(); return; }
  if (postType === 'audio' && !postObj) { toast('سجّل صوت أو ارفع ملف الأول',1); return; }
  const btn = document.querySelector('#post-send'); const old = btn.textContent;
  btn.disabled = true; btn.textContent = 'بيرفع…';
  try {
    const stage = document.querySelector('#post-stage').value || (me && stageKey(me.s)) || 'k';
    /* the rules decide what is allowed: a stage admin can publish to their own
       stage or to admins only, so never send 'all' from a non-super account */
    let scope = postAud === 'stage' ? stage : (postAud === 'admins' ? 'admins' : 'all');
    if (!(typeof isSup === 'function' ? isSup() : false)) { if (scope === 'all') scope = (CUR && CUR.s) || 'k'; if (scope === 'admins') scope = 'admins'; }
    const base = {
      s: scope, adm: postAud === 'admins' ? 1 : 0, pin: document.querySelector('#post-pin').checked ? 1 : 0,
      by: unesc((me && me.n) || ''), byCode: unesc((me && me.i) || ''), ts: Date.now(),
      uid: fauth.currentUser ? fauth.currentUser.uid : ''
    };
    /* the author's saved photo travels with the post, so members who cannot read member records still see it */
    if (me && /^https:\/\/res\.cloudinary\.com\/btzuhvgh\/[A-Za-z0-9_\-\/.%~]+$/.test(me.photo || '')) base.ph = me.photo;
    if (postType === 'news') {
      const media = [];
      for (const m of postMedia) {
        if (!m.f) continue;
        const up = await uploadMedia(m.f, m.k === 'video' ? 'video' : 'image');
        const item = { k: m.k, url: up.url, pid: up.pid, provider: up.provider };
        if (m.k === 'video') Object.assign(item, await videoFields(up));
        media.push(item);
      }
      await fdb.collection('posts').add(Object.assign({}, base, {
        kind: 'news', t, body: document.querySelector('#post-desc').value.trim(), ic: 'star', media
      }));
      postMedia = []; renderPostMedia();
      closeM('modal-post'); if(window.setPanel)setPanel('posts'); toast('اتنشر ✓');
    } else {
      const kind = postType === 'audio' ? 'audio' : (postType === 'video' ? 'video' : 'pdf');
      let media = { url: '', pid: '', provider: '', bytes: 0 };
      if (postObj) media = await uploadMedia(postObj, kind === 'video' ? 'video' : 'raw');
      const extra = (kind === 'video' && media.url) ? await videoFields(media) : {};
      await fdb.collection('library').add(Object.assign({}, base, {
        kind, t, url: media.url, pid: media.pid, provider: media.provider,
        sz: postObj ? fsz(postObj.size) : '', dur: (kind === 'audio' && typeof recDur !== 'undefined' && recDur) ? fmt(recDur) : (extra.dur || ''),
        pg: 0, col: Math.floor(Math.random() * 4)
      }, extra));
      postObj = null; postFile = null;
      closeM('modal-post'); if(window.setPanel)setPanel('library'); toast('اتنشر ✓');
    }
  } catch (e) {
    toast('الرفع فشل: ' + (e && e.message ? e.message : 'جرب تاني'), 1);
  } finally {
    btn.disabled = false; btn.textContent = old;
  }
};

/* keep the picked files, the prototype only kept names */
D('#post-media','change', e => {
  [...e.target.files].forEach(f => {
    const k = f.type.indexOf('video/') === 0 ? 'video' : (f.type.indexOf('image/') === 0 ? 'image' : null);
    if (!k) return;
    postMedia.push({ k, f, name: f.name, url: k === 'image' ? URL.createObjectURL(f) : '' });
  });
  e.target.value = ''; renderPostMedia();
});
D('#post-file','change', e => {
  const f = e.target.files[0]; if (!f) return;
  postObj = f; postFile = f;
  document.querySelector('#post-file-name').textContent = f.name + ' · ' + fsz(f.size);
  if (!document.querySelector('#post-title').value.trim()) document.querySelector('#post-title').value = f.name.replace(/\.[^.]+$/, '');
});

/* --------------------------------------------------------------- members */
async function nextCode() {
  /* a stage admin cannot list other stages: 5-digit codes cannot clash with the SC-1001.. series */
  if (CUR && !['super', 'owner'].includes(CUR.r)) return 'SC-' + Math.floor(10000 + Math.random() * 89999);
  try {
    const s = await fdb.collection('members').orderBy('codeNum', 'desc').limit(1).get();
    const last = s.empty ? 1000 : (s.docs[0].data().codeNum || 1000);
    return 'SC-' + ((isNaN(last) ? 1000 : last) + 1);
  } catch (e) { return 'SC-' + Math.floor(1000 + Math.random() * 8999); }
}

saveMember = async function () {
  const n = document.querySelector('#mf-name').value.trim();
  if (!n) { toast('اكتب اسم العضو',1); document.querySelector('#mf-name').focus(); return; }
  const dph = document.querySelector('#mf-dadph').value.trim(), mph = document.querySelector('#mf-momph').value.trim();
  if (!editId && !dph && !mph) { toast('لازم رقم واحد على الأقل من أولياء الأمور',1); document.querySelector('#mf-dadph').focus(); return; }
  const st = stageKey(document.querySelector('#mf-stage').value) || 'k';
  if (!isSup() && st !== stageKey(me.s)) { toast('تقدر تضيف في مرحلتك بس',1); return; }
  const bdv = document.querySelector('#mf-bd').value;
  if (bdv) {
    const age = ageFromBirth(bdv);
    if (age === null || age < 5 || age > 25) { toast('تاريخ الميلاد مش منطقي لعضو في الكشافة', true); return; }
  }
  const data = {
    n, key: nameKey(n), s: st, g: segGet('mf-g') || 'm',
    bd: document.querySelector('#mf-bd').value, phone: document.querySelector('#mf-phone').value.trim(), join: document.querySelector('#mf-join').value,
    dad: document.querySelector('#mf-dad').value.trim(), dadPh: dph, mom: document.querySelector('#mf-mom').value.trim(), momPh: mph,
    addr: document.querySelector('#mf-addr').value.trim(), notes: document.querySelector('#mf-notes').value.trim()
  };
  const btn = document.querySelector('#mf-save'); if(btn.disabled)return; const oldLabel=btn.textContent;btn.disabled = true;btn.textContent='بيتحفظ…';
  try {
    if (editId) {
      const row = MEMBERS.find(x => x.id === editId || x.uid === editId);
      if (!row) throw new Error('العضو مش موجود');
      /* the form only offers the three stages: keep a stage it cannot show
         (كل المراحل) instead of silently demoting the owner to كشافة */
      if (row.s === 'all' || !stageKey(document.querySelector('#mf-stage').value)) data.s = row.s || data.s;
      const oldName=row.n;
      /* the new name may belong to someone else: check before anything is
         written, so a refused rename changes nothing */
      if (oldName && data.n && unesc(oldName) !== data.n) {
        const taken = await fdb.collection('logins').doc(await loginKey(data.n)).get();
        if (taken.exists && (taken.data() || {}).uid !== row.uid) { toast('في عضو بنفس الاسم، زوّد اسم الأب', 1); return; }
      }
      await fdb.collection('members').doc(row.uid).update(data);
      Object.assign(row, data);renderDash();closeM('modal-form');
      if (oldName && data.n && unesc(oldName) !== data.n) {
        await fdb.collection('logins').doc(await loginKey(data.n)).set({ e: row.e || '', uid: row.uid });
        await fdb.collection('logins').doc(await loginKey(unesc(oldName))).delete().catch(() => {});
      }
      toast('اتحفظ ✓');
    } else {
      const dup = await fdb.collection('logins').doc(await loginKey(n)).get();
      if (dup.exists) { toast('في عضو بنفس الاسم، زوّد اسم الأب'); return; }
      const pass = (document.querySelector('#mf-pass') && document.querySelector('#mf-pass').value.trim()) || randDigits(12);
      if (pass.length < 10) { toast('كلمة السر لازم ١٠ حروف أو أرقام على الأقل', true); return; }
      const email = 'm' + Date.now().toString(36) + Math.floor(Math.random() * 1000) + '@scouts.local';
      const loginId = await loginKey(n);
      const second = firebase.initializeApp(FB, 'creator' + Date.now());
      const cred = await second.auth().createUserWithEmailAndPassword(email, pass);
      const uid = cred.user.uid;
      await second.auth().signOut();
      try { await second.delete(); } catch (e) {}
      const code = await nextCode();
      const tok = randToken();
      /* A member is three documents: members, logins and qr. They cannot go in one
         Firestore batch, and the rules only allow a stage admin's logins and qr
         documents once the member document exists, so the member document is
         written first for everyone. A page closed in the middle then leaves a
         member row with no card, which the admin can delete, rather than a
         reserved name with nothing to show for it. Whatever landed is undone on
         a failure, and a password is only ever shown for a member that was fully
         created. */
      const mdoc = Object.assign({}, data, {
        e: email, code, codeNum: parseInt(code.replace(/\D/g, ''), 10) || 0,
        r: 'member', photo: '', ts: Date.now(), createdBy: fauth.currentUser.uid, tok
      });
      const wrote = { member: false, login: false, card: false };
      try {
        await fdb.collection('members').doc(uid).set(mdoc);
        wrote.member = true;
        await fdb.collection('logins').doc(loginId).set({ e: email, uid });
        wrote.login = true;
        await fdb.collection('qr').doc(tok).set({ e: email, uid, p: pass });
        wrote.card = true;
      } catch (err) {
        const left = [];
        if (wrote.card) await fdb.collection('qr').doc(tok).delete().catch(() => left.push('الكارت'));
        if (wrote.login) await fdb.collection('logins').doc(loginId).delete().catch(() => left.push('اسم الدخول'));
        if (wrote.member) await fdb.collection('members').doc(uid).delete().catch(() => left.push('ملف العضو'));
        /* the auth account exists before the documents: queue it for cleanup. If
           that write fails the account is left with no trace, so say so. */
        let queued = true;
        await fdb.collection('deletions').add({ kind: 'auth', uid, by: fauth.currentUser.uid, ts: Date.now(), tries: 0, done: false }).catch(() => { queued = false; });
        if (!queued) { left.push('حسابه في Firebase'); console.warn('deletions: create auth ' + uid); }
        if (left.length) toast('فضل ' + left.join(' و ') + ' ومنفعش يتمسح. كلم الأدمن الكبير يشيله', 1);
        else toast('مقدرناش نضيف العضو، ومفيش أي حاجة اتسجلت. جرب تاني', 1);
        return;
      }
      toast('العضو اتضاف ✓ · كلمة السر ' + pass);
    }
    if(document.querySelector('#modal-form').classList.contains('show'))closeM('modal-form'); if(window.setPanel)setPanel('members');
  } catch (e) {
    const m = e && e.code === 'auth/email-already-in-use' ? 'الإيميل مستخدم' : (e && e.message ? e.message : 'حصلت مشكلة');
    toast(m,1);
  } finally { btn.disabled = false;btn.textContent=oldLabel; }
};

/* ---------------------------------------------------------------- admins
   The dashboard form creates and edits an admin the same way the app does:
   an auth account on a throwaway app (so the owner stays signed in), then the
   members, logins and qr documents, with whatever landed undone if a write
   fails. A new password is shown once, in the success message, and is never
   written to the member document. */
async function photoUrlOf(u) {
  if (!u) return '';
  if (String(u).indexOf('data:') !== 0) return safePhoto(u) || '';
  const blob = dataUrlToBlob(u);
  if (!blob || blob.size > 300000) return '';
  try { const up = await uploadMedia(blob, 'image'); return safePhoto(up.url) || ''; }
  catch (e) { return ''; }
}

saveAdmin = async function (admEdit, admPhoto) {
  const q = s => document.querySelector(s);
  const n = q('#adm-name').value.trim();
  if (!n) { toast('اكتب اسم الأدمن', 1); q('#adm-name').focus(); return; }
  if (ADMINS.some(a => a.n === n && a !== admEdit)) { toast('الاسم ده موجود', 1); return; }
  const phone = q('#adm-phone').value.trim();
  if (!phone) { toast('اكتب رقم الأدمن', 1); q('#adm-phone').focus(); return; }
  const g = segGet('adm-g');
  if (!g) { toast('اختار اللقب: قائد ولا شفتان', 1); return; }
  const roleSel = q('#adm-role').value === 'super' ? 'super' : 'stage';
  const stage = stageKey(q('#adm-stage').value) || 'k';
  const btn = q('#adm-save');
  if (btn && btn.disabled) return;
  const oldLabel = btn ? btn.textContent : '';
  if (btn) { btn.disabled = true; btn.textContent = 'بيتحفظ…'; }
  try {
    const photo = await photoUrlOf(admPhoto || '');
    const data = {
      n, key: nameKey(n), g: g === 'f' ? 'f' : 'm', bd: q('#adm-bd').value,
      phone, dadPh: q('#adm-dadph').value.trim()
    };
    if (photo) data.photo = photo;
    if (admEdit) {
      /* an edit is a real update on the member document, not a change in memory */
      const uid = admEdit.uid;
      if (!uid) throw new Error('الأدمن ده مش متسجل على السيرفر');
      const isOwner = admEdit.r === 'owner';
      if (!isOwner) { data.r = roleSel; data.s = roleSel === 'super' ? 'all' : stage; }
      /* the new name may belong to a member: check the login collection before
         the member document is touched */
      if (admEdit.n && unesc(admEdit.n) !== n) {
        const taken = await fdb.collection('logins').doc(await loginKey(n)).get();
        if (taken.exists && (taken.data() || {}).uid !== uid) throw new Error('في عضو بنفس الاسم، زوّد اسم الأب');
      }
      await fdb.collection('members').doc(uid).update(data);
      const oldName = admEdit.n;
      Object.assign(admEdit, {
        n: esc(n), key: nameKey(n), g: data.g, bd: esc(data.bd), phone: esc(phone),
        dadPh: esc(data.dadPh), photo: photo || admEdit.photo || ''
      });
      if (!isOwner) { admEdit.r = data.r; admEdit.role = data.r; admEdit.s = data.s; }
      if (oldName && oldName !== esc(n)) {
        await fdb.collection('logins').doc(await loginKey(n)).set({ e: admEdit.e || '', uid });
        await fdb.collection('logins').doc(await loginKey(unesc(oldName))).delete().catch(() => {});
      }
      closeM('modal-adm'); renderAdmins(); renderDash(); setPanel('admins');
      toast('اتحفظ ✓');
    } else {
      const loginId = await loginKey(n);
      const dup = await fdb.collection('logins').doc(loginId).get();
      if (dup.exists) { toast('في أدمن بنفس الاسم، زوّد اسم العيلة', 1); return; }
      const pass = randDigits(12);
      const email = 'a' + Date.now().toString(36) + Math.floor(Math.random() * 1000) + '@scouts.local';
      const second = firebase.initializeApp(FB, 'creator' + Date.now());
      let uid = '';
      try {
        const cred = await second.auth().createUserWithEmailAndPassword(email, pass);
        uid = cred.user.uid;
        await second.auth().signOut();
      } finally { try { await second.delete(); } catch (e) {} }
      const code = await nextCode();
      const tok = randToken();
      /* an admin gets the same three documents as a member: the member document
         with a card token, the login name, and the card itself. The card is how a
         lost card is replaced for someone else: any admin of the stage can open a
         colleague's card and use it. The member document first, so a page closed
         in the middle leaves a row the owner can delete. */
      const mdoc = Object.assign({}, data, {
        s: roleSel === 'super' ? 'all' : stage, r: roleSel, join: '',
        dad: '', mom: '', momPh: '', addr: '', notes: '',
        e: email, code, codeNum: parseInt(code.replace(/\D/g, ''), 10) || 0,
        photo: photo || '', ts: Date.now(), createdBy: fauth.currentUser.uid, tok
      });
      const wrote = { member: false, login: false, card: false };
      try {
        await fdb.collection('members').doc(uid).set(mdoc);
        wrote.member = true;
        await fdb.collection('logins').doc(loginId).set({ e: email, uid });
        wrote.login = true;
        await fdb.collection('qr').doc(tok).set({ e: email, uid, p: pass });
        wrote.card = true;
      } catch (err) {
        const left = [];
        if (wrote.card) await fdb.collection('qr').doc(tok).delete().catch(() => left.push('كارت الأدمن'));
        if (wrote.login) await fdb.collection('logins').doc(loginId).delete().catch(() => left.push('اسم الدخول'));
        if (wrote.member) await fdb.collection('members').doc(uid).delete().catch(() => left.push('ملف الأدمن'));
        /* the auth account exists before the documents: queue it for cleanup. If
           that write fails the account is left with no trace, so say so. */
        let queued = true;
        await fdb.collection('deletions').add({ kind: 'auth', uid, by: fauth.currentUser.uid, ts: Date.now(), tries: 0, done: false }).catch(() => { queued = false; });
        if (!queued) { left.push('حسابه في Firebase'); console.warn('deletions: create auth ' + uid); }
        if (left.length) toast('فضل ' + left.join(' و ') + ' ومنفعش يتمسح. كلم الأدمن الكبير يشيله', 1);
        else toast('مقدرناش نضيف الأدمن، ومفيش أي حاجة اتسجلت. جرب تاني', 1);
        return;
      }
      closeM('modal-adm'); renderAdmins(); renderDash(); setPanel('admins');
      toast('تم إضافة الأدمن ✓ · كلمة السر ' + pass);
    }
  } catch (e) {
    toast((e && e.message) || 'حصلت مشكلة', 1);
  } finally { if (btn) { btn.disabled = false; btn.textContent = oldLabel; } }
};

/* Deleting a member removes four things: the card, the login, the member
   document and (queued) the auth account. The card and login rules check that
   the member document still exists, so they are removed first. Everything is
   read before the first delete, so a delete that fails half way can be put
   back exactly as it was. */
async function deleteMember(row) {
  const uid = row && row.uid;
  if (!uid) throw new Error('العضو ده مش متسجل على السيرفر');
  const msnap = await fdb.collection('members').doc(uid).get();
  const mdata = msnap && msnap.exists ? msnap.data() : null;
  const tok = (mdata && mdata.tok) || row.tok || '';
  /* the login document is keyed by the name on the member document, not by the
     name the list row happens to show */
  const name = (mdata && mdata.n) || (row.n ? unesc(row.n) : '');
  const lk = name ? await loginKey(name) : '';
  let ldata = null, qdata = null;
  /* every document is read before the first delete: if a read fails the delete
     could not be undone, so it does not start */
  try {
    if (lk) { const s = await fdb.collection('logins').doc(lk).get(); if (s && s.exists) ldata = s.data(); }
    if (tok) { const s = await fdb.collection('qr').doc(tok).get(); if (s && s.exists) qdata = s.data(); }
  } catch (err) {
    throw new Error('مقدرناش نقرا مستندات العضو، فمفيش أي حاجة اتمسحت');
  }
  /* a full copy goes into trash before anything is deleted: a delete that
     cannot be undone is not something a stage admin should have. If this
     write fails nothing is deleted. */
  try {
    await fdb.collection('trash').add({
      kind: 'member', uid, n: row.n || '', stage: (mdata && mdata.s) || row.s || '',
      by: fauth.currentUser.uid, ts: Date.now(),
      /* the card copy never holds the password: the copy stays for 30 days and
         a password does not belong in a second place. A restore mints a new one. */
      members: mdata || {}, logins: ldata || {},
      qr: qdata ? { e: qdata.e || '', uid: qdata.uid || '' } : {},
      loginId: lk || '', qrId: tok || ''
    });
  } catch (err) {
    throw new Error('مقدرناش نحفظ نسخة قبل المسح، فمفيش أي حاجة اتمسحت');
  }
  const undo = [];
  /* a member can carry two card tokens: the one on the document and the one the
     row was read with. Both die with the member. */
  const cards = [];
  for (const t of [tok, row.tok || ''].filter((v, i, a) => v && a.indexOf(v) === i)) {
    if (t === tok) cards.push([t, qdata]);
    else {
      /* a read that fails here would leave a card behind with no copy to put
         back: no delete */
      const s = await fdb.collection('qr').doc(t).get().catch(() => { throw new Error('مقدرناش نقرا كارت العضو، فمفيش أي حاجة اتمسحت'); });
      cards.push([t, s && s.exists ? s.data() : null]);
    }
  }
  try {
    for (const [t, data] of cards) { await fdb.collection('qr').doc(t).delete(); undo.push(['qr', t, data]); }
    if (lk) { await fdb.collection('logins').doc(lk).delete(); undo.push(['logins', lk, ldata]); }
    await fdb.collection('members').doc(uid).delete(); undo.push(['members', uid, mdata]);
  } catch (err) {
    let stuck = 0;
    for (const [c, d, data] of undo.reverse()) {
      if (!data) continue;
      await fdb.collection(c).doc(d).set(data).catch(() => { stuck++; });
    }
    throw new Error(stuck ? 'مقدرش يمسح، وفضل ' + stuck + ' مستند مش رجع. كلم الأدمن الكبير' : 'مقدرش يمسح، ورجعنا كل حاجة زي ما كانت');
  }
  /* the auth account cannot be deleted from here: it goes on the queue. If that
     write fails the delete still stands, but the message says what is left. */
  const left = [];
  try { await fdb.collection('deletions').add({ kind: 'auth', uid, by: fauth.currentUser.uid, ts: Date.now(), tries: 0, done: false }); }
  catch (e) { left.push('حسابه في Firebase'); console.warn('deletions: auth ' + uid, e); }
  /* any other card document that still points at this member is swept by uid */
  try { await fdb.collection('deletions').add({ kind: 'qr-sweep', uid, by: fauth.currentUser.uid, ts: Date.now(), tries: 0, done: false }); }
  catch (e) { left.push('كارت تاني'); console.warn('deletions: qr-sweep ' + uid, e); }
  /* the photo is a file in Cloudinary that nothing removes with the member:
     queue it like any other file the sweeper has to delete. A failure here
     does not undo the delete, it is only reported. */
  let photoLeft = false;
  const photo = (mdata && mdata.photo) || row.photo || '';
  const pm = /^https:\/\/res\.cloudinary\.com\/[^/]+\/(?:image|video)\/upload\/(?:v\d+\/)?(.+)$/.exec(photo || '');
  if (pm) {
    try {
      await fdb.collection('deletions').add({ provider: 'cloudinary', pid: pm[1], url: photo, uid, stage: (mdata && mdata.s) || row.s || '', by: fauth.currentUser.uid, ts: Date.now(), tries: 0, done: false });
    } catch (e) { photoLeft = true; console.warn('deletions: photo ' + uid, e); }
  }
  const mi = MEMBERS.indexOf(row); if (mi >= 0) MEMBERS.splice(mi, 1);
  const ai = ADMINS.indexOf(row); if (ai >= 0) ADMINS.splice(ai, 1);
  if (window.renderAdmins) renderAdmins();
  return { photoLeft, left };
}

/* delete (the prototype's confirm button) */
document.addEventListener('click', async e => {
  const b = e.target.closest('#del-ok');
  if (!b || !delT) return;
  try {
    const kind = delT.kind, id = delT.id;
    if (kind === 'mem' || kind === 'adm') {
      const row = MEMBERS.find(x => x.id === id || x.uid === id);
      if (!row) return;
      try {
        const res = await deleteMember(row);
        const bits = [];
        if (res && res.left && res.left.length) bits.push(res.left.join(' و ') + ' لسه محتاج تنضيف');
        if (res && res.photoLeft) bits.push('صورته لسه في التخزين');
        if (bits.length) { toast('اتمسح ✓ · ' + bits.join(' · '), 1); return; }
      }
      catch (er) { toast((er && er.message) || 'مقدرش يمسح، جرب تاني', 1); return; }
    } else if (kind === 'news') {
      const row = NEWS.find(x => x.id === id);
      await fdb.collection('posts').doc(id).delete();
      (row && row.media || []).forEach(m => queueDelete(m));
    } else {
      const row = LIB.find(x => x.id === id);
      await fdb.collection('library').doc(id).delete();
      if (row && row.pid) queueDelete({ provider: row.provider, pid: row.pid });
    }
    toast('اتمسح ✓');
  } catch (err) { toast('مقدرش يمسح، جرب تاني',1); }
}, true);

function queueDelete(m) {
  if (!m || !m.pid) return;
  fdb.collection('deletions').add({
    provider: m.provider || 'cloudinary', pid: m.pid, url: m.url || '',
    by: fauth.currentUser ? fauth.currentUser.uid : '', stage: (CUR && CUR.s) || '', ts: Date.now(), tries: 0, done: false
  }).catch(() => {});
}

/* pin / unpin from the dashboard */
document.addEventListener('click', async e => {
  const b = e.target.closest('[data-pin]');
  if (!b) return;
  const [kind, id] = b.dataset.pin.split(':');
  const col = kind === 'lib' ? 'library' : 'posts';
  const arr = kind === 'lib' ? LIB : NEWS;
  const row = arr.find(x => x.id === id);
  if (!row) return;
  try {
    const nv = row.pin ? 0 : 1;
    await fdb.collection(col).doc(id).update({ pin: nv });
    toast(nv ? 'اتثبّت في الرئيسية ✓' : 'اتشال من الرئيسية');
  } catch (err) { toast('مقدرش، جرب تاني',1); }
}, true);

/* the item page needs the real URL for pdf/video/audio */
const _renderView = renderView;
renderView = function () {
  if (VIEW && VIEW.url) { VIEW.blob = null; }
  _renderView();
  if (VIEW && VIEW.url) {
    const v = $('#v-el');
    /* the player takes the 720 copy like every other player: the original is what stalled */
    if (v && !v.src) {
      const u = itemPlayUrl(VIEW);
      /* a URL that was rewritten on its way here (a different level, a different container) is a
         copy Cloudinary has not rendered yet: it streams with no content-length and no byte
         ranges, and the player then reports 0:00. One request renders it for good, so it runs
         beside the player and the element is pointed at it again if the length never arrives
         (the app does the same in video_page.dart) */
      /* only a URL that is not the one stored needs it: a copy rendered at upload time is already
         a static file with ranges, and warming it again is a request the CDN does not need */
      if (!VIEW.url720 || u !== VIEW.url720) prewarm(u);
      v.src = u;
      setTimeout(() => { if (v && v.src === u && !(v.duration > 0)) v.src = u; }, 2500);
    }
  }
};

/* keep the stage chips honest for a member */
const _fillStageSel = fillStageSel;
fillStageSel = function (sel, withAll, cur) {
  const o = STAGES.map(s => [s.k, s.m]);
  if (withAll) o.push(['all', 'للكل']);
  if (isSup()) { sel.innerHTML = o.map(([k, t]) => `<option value="${k}">${t}</option>`).join(''); sel.disabled = false; sel.value = cur && o.some(x => x[0] === cur) ? cur : 'all'; }
  else { sel.innerHTML = `<option value="${stageKey(me.s)}">${stageLabel(stageKey(me.s), me.g)}</option>`; sel.disabled = true; sel.value = stageKey(me.s); }
};

/* jsQR is 130KB; load it only when someone opens the scanner */
const _startScan = startScan;
startScan = function () {
  if (window.jsQR) return _startScan();
  msg('بنجهز الكاميرا…');
  const sc = document.createElement('script');
  sc.src = 'qr-lib.js';
  sc.onload = () => _startScan();
  sc.onerror = () => msg('مش قادر أجيب قارئ الكارت', 1);
  document.head.appendChild(sc);
};

/* --------------------------------------------------------------- startup */
boot();


/* ------------------------------------------------------- the card QR code
   Encodes a link the app can open: <site>#q=<token>. The token document
   holds the credentials, so a card can be re-issued without touching the
   password, and the QR itself never prints a password.                    */
enc = function (m) {
  const row = MEMBERS.find(x => x.id === m.i || x.n === m.n) ||
              (CUR && (CUR.code === m.i || CUR.n === m.n) ? toRow(CUR) : null);
  const tok = (row && row.tok) || (CUR && (CUR.code === m.i || CUR.n === m.n) ? CUR.tok : '');
  const r = (row && row.r) || (m && m.r) || '';
  /* the owner's card never carries a credential: nobody, not even a super admin,
     takes the owner's account. It says who he is and nothing more. */
  if (r !== 'owner' && tok) return site() + '#q=' + tok;
  if (r === 'owner' || r === 'stage' || r === 'super') {
    const id = { n: unesc((row && row.n) || (m && m.n) || ''), c: (row && row.id) || (m && m.i) || '', r: r };
    return 'SCOUTS1.' + btoa(unescape(encodeURIComponent(JSON.stringify(id))));
  }
  return '';
};
qrSVG = function (m) {
  const data = enc(m);
  if (!data) return '<div class="meta" style="padding:26px 8px;text-align:center;line-height:1.7">الكارت مش جاهز<br><small>مفيش توكن للعضو ده لسه</small></div>';
  const q = qrcode(0, 'M');
  q.addData(data);
  q.make();
  const n = q.getModuleCount();
  let r = '';
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (q.isDark(y, x)) r += `<rect x="${x + 2}" y="${y + 2}" width="1" height="1" fill="#14274a"/>`;
  const z = n + 4;
  return `<svg width="200" height="200" viewBox="0 0 ${z} ${z}" shape-rendering="crispEdges"><rect width="${z}" height="${z}" fill="#fff"/>${r}</svg>`;
};

/* open a scanned link: #q=<token> logs the member straight in.
   Wait for the first auth state first: signing in during the first paint
   raced the auth listener and left the visitor on the login page. */
function qrLinkLogin() {
  const m = (location.hash || '').match(/[#&?]q=([A-Za-z0-9_-]{6,})/);
  if (!m) return;
  const start = async () => {
    for (let i = 0; i < 2; i++) {
      const ok = await cloudLoginToken(m[1]);
      if (ok) {
        try { history.replaceState({ d: 0 }, '', site()); } catch (e) {}
        toast('تم الدخول');
        return;
      }
      if (i < 1) await new Promise(r => setTimeout(r, 1400));
    }
    toast('الكارت مش شغال، جرب تاني',1);
  };
  let started = false;
  const once = () => { if (started) return; started = true; setTimeout(start, 1200); };
  try { fauth.onAuthStateChanged(() => once()); } catch (e) {}
  setTimeout(once, 2500);
}
qrLinkLogin();

/* ------------------------------------------------------- reissue card
   Rotates one member's password and card token. The old QR stops working at once
   (its stored password no longer matches). Super/owner only (rules: qr create + members.tok). */
async function reissueOne(row) {
  if (!row || !row.uid) throw new Error('مفيش كارت للعضو ده');
  const q = row.tok ? await fdb.collection('qr').doc(row.tok).get() : null;
  const d = (q && q.exists) ? q.data() : null;
  if (!d || !d.p) {
    /* no card document, or one whose password is empty: that card can never log
       in, and nothing the dashboard can write would make it work, because a
       browser cannot set another account's password without knowing the old
       one. Drop the dead token so the profile stops showing it and say who can
       fix it. */
    if (row.tok) {
      await fdb.collection('members').doc(row.uid).update({ tok: null }).catch(() => {});
      row.tok = '';
      try { if (typeof renderAll === 'function') renderAll(); } catch (e) {}
    }
    throw new Error('الكارت ده مش شغال، واتشال من البروفايل. كلم الأدمن الكبير يعمل كارت جديد');
  }
  const np = randDigits(12), nt = randToken();
  /* order: the password changes first, then the new card is written, then the
     member points at it. If the page closes between those steps, the old card
     document still holds the old password and stops signing in; the failure
     paths below write the new password into the old card wherever the rules
     allow it, so the member is not left without a working card. */
  const app = firebase.initializeApp(FB, 'rot' + Date.now() + Math.floor(Math.random() * 1e6));
  try {
    try {
      const c = await app.auth().signInWithEmailAndPassword(d.e, d.p);
      await c.user.updatePassword(np);
    } catch (e) {
      /* the server may have applied the change even though the answer was lost:
         if the new password works, keep going */
      let applied = false;
      try { await app.auth().signInWithEmailAndPassword(d.e, np); applied = true; } catch (e2) {}
      if (!applied) throw e;
    }
    try {
      await fdb.collection('qr').doc(nt).set({ e: d.e, uid: d.uid, p: np });
    } catch (e) {
      /* the password already changed, so the card the member holds would stop
         working: write the new password into it before reporting the failure */
      await fdb.collection('qr').doc(row.tok).set({ e: d.e, uid: d.uid, p: np }).catch(() => {});
      throw e;
    }
    try { await fdb.collection('members').doc(row.uid).update({ tok: nt }); }
    catch (e) {
      /* the password already changed and the member still points at the old
         card: write the new password into it so the member is not locked out,
         then drop the card that was never linked */
      await fdb.collection('qr').doc(row.tok).set({ e: d.e, uid: d.uid, p: np }).catch(() => {});
      await fdb.collection('qr').doc(nt).delete().catch(() => {});
      throw e;
    }
  } finally { try { await app.auth().signOut(); } catch (e) {} try { await app.delete(); } catch (e) {} }
  if (row.tok && row.tok !== nt) await fdb.collection('qr').doc(row.tok).delete().catch(() => {});
  row.tok = nt;
  return nt;
}
document.addEventListener('click', async e => {
  const b = e.target.closest('#md-reissue, #mem-revoke-all');
  if (!b || !CUR || !['super', 'owner'].includes(CUR.r)) return;
  e.preventDefault();
  if (b.id === 'md-reissue') {
    const m = typeof mdCur !== 'undefined' ? mdCur : null;
    if (!m) return;
    if (!confirm('تعيد إصدار كارت ' + unesc(m.n) + '؟ الكارت القديم هيبطل ويتعمل كارت وكلمة سر جداد.')) return;
    b.disabled = true;
    try { await reissueOne(m); toast('اتعمل كارت جديد ✓ نزّل الكارت تاني'); if (window.openMember) openMember(m.id); }
    catch (er) { toast((er && er.message) || 'مقدرتش أعيد الإصدار', 1); }
    b.disabled = false;
  } else {
    if (CUR.r !== 'owner') { toast('المالك بس', 1); return; }
    if (!confirm('تبطّل كل الكروت القديمة؟ كل الأعضاء هيحتاجوا كارت جديد.')) return;
    if (!confirm('متأكد؟ العملية دي مينفعش ترجع فيها.')) return;
    b.disabled = true; let ok = 0, bad = 0;
    const rows = MEMBERS.filter(r => r.tok && r.uid && r.uid !== CUR.uid);
    let streak = 0, stopped = false;
    for (const r of rows) {
      try { await reissueOne(r); ok++; streak = 0; } catch (er) { bad++; streak++; }
      b.textContent = 'بنبدّل... ' + (ok + bad) + '/' + rows.length;
      if (streak >= 5) { stopped = true; break; }
      await new Promise(f => setTimeout(f, (ok + bad) % 15 === 0 ? 4000 : 500));
    }
    b.disabled = false; b.textContent = 'إبطال كل الكروت';
    toast(stopped ? 'وقفت بعد ' + ok + ' كارت، السيرفر بطّأ العملية. استنى دقيقتين وشغّلها تاني، الإعادة آمنة' : 'اتبدّل ' + ok + ' كارت' + (bad ? ' · فشل ' + bad + '، شغّلها تاني للباقي (آمنة)' : ''), stopped || bad ? 1 : 0);
  }
}, true);
