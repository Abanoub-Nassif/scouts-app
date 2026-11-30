fetch('release.json',{cache:'no-store'}).then(r=>r.json()).then(r=>{
 const $=s=>document.querySelector(s);
 const set=(id,o)=>{const a=$(id);if(o&&/^https:\/\/github\.com\/Abanoub-Nassif\/scouts-app\/releases\//.test(o.url||'')){a.href=o.url;a.removeAttribute('aria-disabled');a.rel='noopener noreferrer'}};
 if(r.version){$('#ver').textContent='النسخة '+r.version}
 set('#b-uni',r.universal);set('#b-64',r.arm64);set('#b-32',r.armv7);
 if(r.universal&&r.universal.size)$('#m-size').textContent=r.universal.size;
 if(r.date)$('#m-date').textContent=r.date;
 if(r.universal&&/^[a-f0-9]{64}$/.test(r.universal.sha256||''))$('#m-sha').textContent=r.universal.sha256;
}).catch(()=>{});
