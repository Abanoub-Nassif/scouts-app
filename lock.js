/* copy / zoom / screenshot guard, shared by the app and the dashboard */
(function(){
var F='input,textarea,select,[contenteditable="true"]';
function inF(t){try{return !!(t&&t.closest&&t.closest(F))}catch(e){return false}}
document.addEventListener('contextmenu',function(e){if(!inF(e.target))e.preventDefault()},{passive:false});
document.addEventListener('copy',function(e){if(!inF(e.target))e.preventDefault()});
document.addEventListener('cut',function(e){if(!inF(e.target))e.preventDefault()});
document.addEventListener('selectstart',function(e){if(!inF(e.target))e.preventDefault()});
document.addEventListener('dragstart',function(e){e.preventDefault()});
document.addEventListener('dblclick',function(e){if(!inF(e.target))e.preventDefault()},{passive:false});
document.addEventListener('gesturestart',function(e){e.preventDefault()},{passive:false});
document.addEventListener('touchmove',function(e){if(e.touches&&e.touches.length>1)e.preventDefault()},{passive:false});
function lock(){try{var de=document.documentElement;de.style.webkitUserSelect='none';de.style.userSelect='none';de.style.webkitTouchCallout='none';de.style.touchAction='pan-x pan-y';if(document.body){document.body.style.webkitUserSelect='none';document.body.style.userSelect='none';document.body.style.touchAction='pan-x pan-y'}}catch(e){}}
lock();document.addEventListener('DOMContentLoaded',lock);
function g(on){if(document.body)document.body.classList.toggle('snap-guard',on)}
document.addEventListener('visibilitychange',function(){g(document.hidden)});
window.addEventListener('blur',function(){g(true)});
window.addEventListener('focus',function(){g(false)});
window.addEventListener('pageshow',function(){g(false)});
document.addEventListener('touchstart',function(){g(false)},{passive:true});
})();
