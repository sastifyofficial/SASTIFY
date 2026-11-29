(function(){
const U='https://eepluqdmtvsvhqxcvtll.supabase.co',K=String.fromCharCode(115,98,95,112,117,98,108,105,115,104,97,98,108,101,95,73,121,78,84,55,111,88,56,102,106,68,48,101,106,109,88,115,87,78,57,121,65,95,48,57,104,66,70,107,98,77);
let refreshing=null;
function read(){try{return JSON.parse(localStorage.getItem('sastify_session')||'null')}catch{return null}}
function save(s){if(s&&s.expires_in&&!s.expires_at)s.expires_at=Math.floor(Date.now()/1000)+Number(s.expires_in);localStorage.setItem('sastify_session',JSON.stringify(s));return s}
async function getSession(force=false){
 let s=read();if(!s||!s.refresh_token)return null;
 if(!s.expires_at&&s.expires_in)s.expires_at=Math.floor(Date.now()/1000)+Number(s.expires_in);
 const exp=Number(s.expires_at||0),needs=force||!s.access_token||!exp||exp*1000<Date.now()+120000;
 if(!needs)return s;if(refreshing)return refreshing;
 refreshing=(async()=>{
  try{
   const r=await fetch(U+'/auth/v1/token?grant_type=refresh_token',{method:'POST',headers:{apikey:K,'Content-Type':'application/json'},body:JSON.stringify({refresh_token:s.refresh_token})});
   const d=await r.json().catch(()=>({}));
   if(!r.ok){if(r.status>=500)return s;throw Error(d.msg||d.message||'Session expired');}
   return save({...s,...d,user:d.user||s.user});
  }catch(e){if(e instanceof TypeError)return s;return null}
  finally{refreshing=null}
 })();
 return refreshing;
}
window.SASTIFY_AUTH={getSession,save,clear(){localStorage.removeItem('sastify_session')}};
getSession();
setInterval(()=>{if(!document.hidden)getSession()},60000);
window.addEventListener('focus',()=>getSession());
window.addEventListener('storage',e=>{if(e.key==='sastify_session')getSession()});
})();