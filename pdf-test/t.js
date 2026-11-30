
var REMOTE=new URL('sample.pdf',location.href).href;   /* same host as this page, so every tab works on Pages and Vercel */
var LOCAL=new URL('sample.pdf',location.href).href;
var V=[
['A','أ) iframe عادي بلينك الملف','iframe',REMOTE,'المتصفح هو اللي يقرر. على كروم أندرويد غالباً بيحمّل الملف أو بيطلع زرار فتح بدل العرض.'],
['A2','أ٢) object/embed','object',REMOTE,'نفس فكرة (أ) بس بوسم تاني. على أندرويد كروم غالباً مش بيعرض.'],
['B','ب) عارض درايف ١ (gview)','iframe','https://docs.google.com/gview?embedded=1&url='+encodeURIComponent(REMOTE),'عارض درايف/جوجل. محتاج نت، ولينك الملف يكون عام، وجوجل هي اللي بتجيب الملف وتعرضه (يعني الملف بيعدّي على سيرفرات جوجل). مرات بيطلع فاضي أول مرة، جرّب تحديث.'],
['C','ج) عارض درايف ٢ (viewerng)','iframe','https://drive.google.com/viewerng/viewer?embedded=true&url='+encodeURIComponent(REMOTE),'نفس عارض درايف بصيغة تانية. نفس الشروط: نت + لينك عام + جوجل بتجيب الملف. ممكن جوجل توقفه في أي وقت.'],
['E','هـ) قارئ خفيف (pdf.js ٣.١١ legacy)','iframe','light.html','قارئ مكتوب مخصوص للموبايل الضعيف: بيرسم الصفحة اللي قدامك والتي قبلها وبعدها بس، وبيحدّد حجم الرسم، والتكبير بإصبعين، والخلفية رمادي زي درايف، والملف بيتحفظ في كاش المتصفح بعد أول فتح (ده مش معناه إن الصفحة نفسها بتشتغل من غير نت في التجربة دي، لإن الصفحة محتاجة نت). محتاج تحميل حوالي ١.٥ ميجا أول مرة.'],
['D','د) عارض pdf.js اللي معانا','iframe','../vendor/pdfjs/web/viewer.html?file='+encodeURIComponent(LOCAL)+'&locale=ar#zoom=page-width&pagemode=none','شغال جوه الموقع، من غير جوجل. أول فتح بيحمّل حوالي ٢ ميجا.']
];
var tabs=document.getElementById('tabs'),box=document.getElementById('box'),note=document.getElementById('note'),st=document.getElementById('st');
function show(i){var v=V[i],t0=Date.now();[].forEach.call(tabs.children,function(b,j){b.className=j===i?'on':''});note.textContent=v[4];st.textContent='بيحمّل…';box.innerHTML='';
 var el=document.createElement(v[2]);
 if(v[2]==='object'){el.data=v[3];el.type='application/pdf';el.innerHTML='<p style="padding:16px">المتصفح مش بيعرض PDF هنا. <a href="'+v[3]+'">افتح الملف</a></p>'}else{el.src=v[3];if(v[2]==='iframe'){el.setAttribute('allowfullscreen','');el.setAttribute('allow','fullscreen');}el.title=v[1];}
 el.onload=function(){if(v[0]==='D'){try{var d=el.contentDocument;var l=d.createElement('link');l.rel='stylesheet';l.href=new URL('drive.css',location.href).href;d.head.appendChild(l);var sc=d.createElement('script');sc.src=new URL('drive.js',location.href).href;d.body.appendChild(sc)}catch(e){}}st.textContent='اتحمّل بعد '+((Date.now()-t0)/1000).toFixed(1)+' ث (ده معناه إن الصفحة خلصت تحميل، مش إنها اتعرضت صح، شوف بعينك)'};
 box.appendChild(el)}
V.forEach(function(v,i){var b=document.createElement('button');b.textContent=v[1];b.onclick=function(){show(i)};tabs.appendChild(b)});
show(0);
