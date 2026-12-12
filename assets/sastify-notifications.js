/* SASTIFY notification bell shared by website and installed PWA. */
(() => {
  'use strict';
  if (window.__SASTIFY_NOTIFICATIONS__) return;
  window.__SASTIFY_NOTIFICATIONS__ = true;
  const API = 'https://eepluqdmtvsvhqxcvtll.supabase.co';
  const KEY = 'sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM';
  const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const icon = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M18 8a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9M10 21h4"/></svg>';
  let session = null, unread = 0, timer = null, open = false;\n  let knownNotificationIds = null;
  const css = `
  #sastify-notif-root{position:fixed;right:16px;top:14px;z-index:99990;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",sans-serif;color:#172033}
  #sastify-notif-bell{width:44px;height:44px;border:1px solid #e5eaf2;border-radius:50%;background:rgba(255,255,255,.96);box-shadow:0 5px 18px #15243b18;display:grid;place-items:center;cursor:pointer;position:relative;color:#26364b;backdrop-filter:blur(16px)}
  #sastify-notif-bell svg{width:21px;height:21px;fill:none;stroke:currentColor;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round}
  #sastify-notif-count{position:absolute;right:-3px;top:-3px;min-width:18px;height:18px;padding:0 4px;border-radius:99px;background:#0866ff;color:#fff;font-size:10px;font-weight:800;display:none;align-items:center;justify-content:center;border:2px solid #fff}
  #sastify-notif-pop{position:absolute;right:0;top:52px;width:min(360px,calc(100vw - 28px));max-height:min(70vh,560px);overflow:auto;background:#fff;border:1px solid #e7ebf2;border-radius:20px;box-shadow:0 20px 60px #14233b28;display:none}
  #sastify-notif-pop.show{display:block}
  .snp-head{padding:16px 17px 12px;display:flex;align-items:center;justify-content:space-between;border-bottom:1px solid #edf0f5}
  .snp-head b{font-size:17px;letter-spacing:-.3px}.snp-head a{font-size:12px;color:#0866ff;text-decoration:none;font-weight:700}
  .snp-row{display:flex;gap:11px;padding:13px 15px;border-bottom:1px solid #f0f2f6;text-decoration:none;color:inherit}
  .snp-row.unread{background:#f3f7ff}.snp-dot{width:9px;height:9px;border-radius:50%;background:#0866ff;flex:0 0 9px;margin-top:6px}.snp-row:not(.unread) .snp-dot{background:#d6dce6}
  .snp-copy{min-width:0;flex:1}.snp-copy b{display:block;font-size:13px;margin-bottom:4px}.snp-copy span{display:block;color:#5d6879;font-size:12px;line-height:1.4;overflow-wrap:anywhere}.snp-copy small{display:block;color:#929baa;font-size:10px;margin-top:5px}
  .snp-empty{padding:28px 16px;text-align:center;color:#788395;font-size:13px}
  @media(max-width:520px){#sastify-notif-root{right:12px;top:10px}#sastify-notif-bell{width:40px;height:40px}}
  `;
  function addUI(){
    if(document.getElementById('sastify-notif-root')) return;
    const style=document.createElement('style');style.textContent=css;document.head.appendChild(style);
    const root=document.createElement('div');root.id='sastify-notif-root';
    root.innerHTML='<button id="sastify-notif-bell" type="button" aria-label="Notifications" aria-expanded="false">'+icon+'<span id="sastify-notif-count"></span></button><section id="sastify-notif-pop" aria-label="Recent notifications"><div class="snp-head"><b>Notifications</b><a href="/notifications.html">See all</a></div><div id="sastify-notif-items"><div class="snp-empty">Loading…</div></div></section>';
    document.body.appendChild(root);
    root.querySelector('#sastify-notif-bell').addEventListener('click',()=>{open=!open;root.querySelector('#sastify-notif-pop').classList.toggle('show',open);root.querySelector('#sastify-notif-bell').setAttribute('aria-expanded',String(open));if(open)load(true);});
    document.addEventListener('click',e=>{if(!root.contains(e.target)){open=false;root.querySelector('#sastify-notif-pop').classList.remove('show');}});
  }
  async function getSession(){try{session=await window.SASTIFY_AUTH?.getSession();}catch(_){session=null;}return session;}
  async function api(path,options={}) {
    const s=session||await getSession();if(!s?.access_token)throw new Error('Login required');
    const r=await fetch(API+'/rest/v1/'+path,{...options,headers:{apikey:KEY,Authorization:'Bearer '+s.access_token,'Content-Type':'application/json',...(options.headers||{})}});
    if(!r.ok)throw new Error(await r.text());return r.status===204?null:r.json();
  }
  function timeAgo(v){const n=Math.max(0,Date.now()-new Date(v).getTime());if(n<60000)return 'এখনই';if(n<3600000)return Math.floor(n/60000)+' মিনিট আগে';if(n<86400000)return Math.floor(n/3600000)+' ঘণ্টা আগে';return new Date(v).toLocaleDateString();}
  function render(rows){
    unread=rows.filter(x=>!x.is_read).length;
    const badge=document.getElementById('sastify-notif-count');
    if(badge){badge.textContent=unread>99?'99+':String(unread);badge.style.display=unread?'flex':'none';}
    const list=document.getElementById('sastify-notif-items');if(!list)return;
    list.innerHTML=rows.length?rows.slice(0,6).map(n=>'<a class="snp-row '+(!n.is_read?'unread':'')+'" href="'+esc(n.target_url||'/')+'" data-notification-id="'+esc(n.id)+'"><i class="snp-dot"></i><div class="snp-copy"><b>'+esc(n.title)+'</b><span>'+esc(n.body)+'</span><small>'+esc(timeAgo(n.created_at))+'</small></div></a>').join(''):'<div class="snp-empty">You’re all caught up.</div>';
    list.querySelectorAll('[data-notification-id]').forEach(a=>a.addEventListener('click',async()=>{try{await api('notifications?id=eq.'+encodeURIComponent(a.dataset.notificationId),{method:'PATCH',headers:{Prefer:'return=minimal'},body:JSON.stringify({is_read:true})});}catch(_){}}));
  }
  async function load(force=false){
    if(!await getSession()){const badge=document.getElementById('sastify-notif-count');if(badge)badge.style.display='none';return;}
    try{const rows=await api('notifications?select=id,title,body,target_url,is_read,created_at&order=created_at.desc&limit=30');\n      const current=rows||[];\n      if(knownNotificationIds===null){knownNotificationIds=new Set(current.map(n=>String(n.id)));}\n      else{const fresh=current.filter(n=>!knownNotificationIds.has(String(n.id)));fresh.forEach(n=>knownNotificationIds.add(String(n.id)));if(fresh.length)window.SASTIFY_SOUNDS?.play('letter');}\n      render(current);}
    catch(e){const list=document.getElementById('sastify-notif-items');if(list&&force)list.innerHTML='<div class="snp-empty">Notifications are not connected yet.</div>'; }
  }
  function start(){if(!document.body||!document.head)return;addUI();load();timer=setInterval(()=>{if(!document.hidden)load();},30000);}
  if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
  document.addEventListener('visibilitychange',()=>{if(!document.hidden)load();});
  window.addEventListener('sastify:auth',()=>{load(true);});
  window.SASTIFY_NOTIFICATIONS={refresh:()=>load(true)};
})();