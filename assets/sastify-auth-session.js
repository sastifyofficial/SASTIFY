(function(){
'use strict';
const U='https://eepluqdmtvsvhqxcvtll.supabase.co';
const K=String.fromCharCode(115,98,95,112,117,98,108,105,115,104,97,98,108,101,95,73,121,78,84,55,111,88,56,102,106,68,48,101,106,109,88,115,87,78,57,121,65,95,48,57,104,66,70,107,98,77);
const STORAGE_KEY='sastify_session';
let refreshing=null;
function read(){try{return JSON.parse(localStorage.getItem(STORAGE_KEY)||'null')}catch(_){return null}}
function save(s){
 if(!s)return null;
 if(s.expires_in&&!s.expires_at)s.expires_at=Math.floor(Date.now()/1000)+Number(s.expires_in);
 if(s.access_token&&s.refresh_token)localStorage.setItem(STORAGE_KEY,JSON.stringify(s));
 window.dispatchEvent(new CustomEvent('sastify:auth',{detail:{session:s}}));
 return s;
}
function clear(){
 localStorage.removeItem(STORAGE_KEY);
 window.dispatchEvent(new CustomEvent('sastify:auth',{detail:{session:null,reason:'manual'}}));
}
function isUsable(s,marginMs=0){return !!(s&&s.access_token&&Number(s.expires_at||0)*1000>Date.now()+marginMs)}
async function refreshUnderLock(){
 // Re-read after acquiring the cross-tab lock: another open SASTIFY tab may
 // already have rotated the one-time refresh token.
 let s=read();
 if(!s||!s.refresh_token)return null;
 if(isUsable(s,180000))return s;
 try{
  const r=await fetch(U+'/auth/v1/token?grant_type=refresh_token',{
   method:'POST',
   headers:{apikey:K,'Content-Type':'application/json'},
   body:JSON.stringify({refresh_token:s.refresh_token})
  });
  const d=await r.json().catch(()=>({}));
  if(r.ok&&d.access_token&&d.refresh_token){const merged={...s,...d,user:d.user||s.user};merged.expires_at=Number(d.expires_at)||Math.floor(Date.now()/1000)+Number(d.expires_in||3600);return save(merged);}
  // Re-check storage in case another tab completed a refresh during the request.
  const latest=read();
  if(latest&&latest.refresh_token!==s.refresh_token&&isUsable(latest,0))return latest;
  // Only a definitive auth rejection means the refresh credential is invalid.
  // Temporary server/network/rate-limit errors must never erase a member's login.
  if(r.status===400||r.status===401){
   const msg=String(d.msg||d.message||d.error_description||'').toLowerCase();
   if(/refresh token|invalid grant|token not found|already used|expired/.test(msg)){
    if(read()?.refresh_token===s.refresh_token){
     localStorage.removeItem(STORAGE_KEY);
     window.dispatchEvent(new CustomEvent('sastify:auth',{detail:{session:null,reason:'expired'}}));
    }
    return null;
   }
  }
  return isUsable(latest,0)?latest:(isUsable(s,0)?s:null);
 }catch(_){
  const latest=read();
  return isUsable(latest,0)?latest:(isUsable(s,0)?s:null);
 }
}
async function getSession(force=false){
 const s=read();
 if(!s||!s.refresh_token)return null;
 if(!force&&isUsable(s,180000))return s;
 if(refreshing)return refreshing;
 refreshing=(async()=>{
  try{
   if(navigator.locks&&navigator.locks.request){
    return await navigator.locks.request('sastify-auth-refresh-v1',()=>refreshUnderLock());
   }
   return await refreshUnderLock();
  }finally{refreshing=null}
 })();
 return refreshing;
}
async function logout(){
 const s=read();
 try{
  if(s?.access_token)await fetch(U+'/auth/v1/logout',{method:'POST',headers:{apikey:K,Authorization:'Bearer '+s.access_token}});
 }catch(_){}
 clear();
}
window.SASTIFY_AUTH={getSession,save,clear,logout,isLoggedIn:async()=>!!(await getSession())};
getSession();
setInterval(()=>{if(!document.hidden)getSession()},60000);
window.addEventListener('focus',()=>getSession());
window.addEventListener('online',()=>getSession());
window.addEventListener('storage',e=>{if(e.key!==STORAGE_KEY)return;if(!e.newValue){window.dispatchEvent(new CustomEvent('sastify:auth',{detail:{session:null,reason:'other-tab-logout'}}));return;}getSession();});
document.addEventListener('visibilitychange',()=>{if(!document.hidden)getSession()});
})();