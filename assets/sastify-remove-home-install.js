(function(){
'use strict';
const exact=/^\s*add\s+sastify\s+to\s+home\s+screen\s*$/i;
const generic=/^\s*add\s+to\s+home\s+screen\s*$/i;
function removeInstallPrompts(){
 const nodes=document.querySelectorAll('body *');
 for(const el of nodes){
  if(el.children.length>0)continue;
  const label=(el.textContent||'').replace(/[\s\u00a0]+/g,' ').trim();
  if(exact.test(label)||generic.test(label)){
   const target=el.closest('[role="dialog"],[role="alert"],.install-banner,.install-prompt,.home-screen-prompt,.pwa-install,.app-install-prompt')||el;
   target.remove();
  }
 }
 document.querySelectorAll('[id*="install" i],[class*="install" i],[data-install-prompt]').forEach(el=>{
  const text=(el.textContent||'').replace(/[\s\u00a0]+/g,' ').trim();
  if(/add\s+(sastify\s+)?to\s+home\s+screen/i.test(text))el.remove();
 });
}
function start(){
 removeInstallPrompts();
 const observer=new MutationObserver(removeInstallPrompts);
 observer.observe(document.body,{childList:true,subtree:true});
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
})();