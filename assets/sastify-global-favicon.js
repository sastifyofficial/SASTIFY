(function(){
'use strict';
const ICON='/sastify-home-icon?v=uploaded-logo-4';
function setIcon(){
 ['icon','shortcut icon','apple-touch-icon'].forEach(rel=>{
  let link=document.querySelector('link[rel="'+rel+'"]');
  if(!link){link=document.createElement('link');link.rel=rel;document.head.appendChild(link)}
  link.href=ICON;
 });
 const manifest=document.querySelector('link[rel="manifest"]');
 if(manifest)manifest.href='/manifest.webmanifest?v=uploaded-logo-4';
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',setIcon,{once:true});
else setIcon();
})();