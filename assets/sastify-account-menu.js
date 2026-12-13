(()=>{'use strict';if(document.getElementById('sastifyAccountMenu'))return;
const API='https://eepluqdmtvsvhqxcvtll.supabase.co',KEY='sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM';
const fallback='data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80"><rect width="100%" height="100%" fill="#edf2f8"/><circle cx="40" cy="29" r="14" fill="#9aabc1"/><path d="M12 75c3-18 13-27 28-27s25 9 28 27" fill="#9aabc1"/></svg>');
const path=location.pathname.toLowerCase(),from=new URLSearchParams(location.search).get('from');
const social=/social|friends|messenger|notifications|search|member|chat/.test(path)||(path.endsWith('/profile.html')&&from!=='shop');
const profileUrl='/profile.html?from='+(social?'social':'shop');
let session=null,profile={};
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const icons={
 profile:'<circle cx="12" cy="8" r="3.5"/><path d="M4.5 20c.7-3.8 3.2-5.8 7.5-5.8s6.8 2 7.5 5.8"/>',
 tick:'<path d="M12 2.8 14.3 4l2.6-.1 1.1 2.3 2.2 1.3-.5 2.6.5 2.5-2.2 1.4-1.1 2.3-2.6-.1-2.3 1.2-2.3-1.2-2.6.1-1.1-2.3-2.2-1.4.5-2.5-.5-2.6 2.2-1.3 1.1-2.3 2.6.1z"/><path d="m8.5 11.8 2.2 2.1 4.8-4.9"/>',
 switch:'<path d="M4 7h15l-3-3M20 17H5l3 3"/><path d="M16 4 19 7l-3 3M8 14l-3 3 3 3"/>',
 orders:'<rect x="5" y="3.5" width="14" height="17" rx="2"/><path d="M8.5 8h7M8.5 12h7M8.5 16h4"/>',
 heart:'<path d="M20.5 8.8c0 5-8.5 10-8.5 10s-8.5-5-8.5-10A4.6 4.6 0 0 1 12 6.2a4.6 4.6 0 0 1 8.5 2.6Z"/>',
 seller:'<path d="M3.5 9.5 5 4h14l1.5 5.5"/><path d="M4 9.5v10h16v-10M9 19.5v-6h6v6"/><path d="M3.5 9.5a2.5 2.5 0 0 0 5 0 2.5 2.5 0 0 0 5 0 2.5 2.5 0 0 0 5 0"/>',
 star:'<path d="m12 3 2.7 5.5 6.1.9-4.4 4.3 1 6.1-5.4-2.9-5.4 2.9 1-6.1-4.4-4.3 6.1-.9z"/>',
 pin:'<path d="M19 10.2c0 5-7 10.3-7 10.3S5 15.2 5 10.2a7 7 0 1 1 14 0Z"/><circle cx="12" cy="10" r="2.2"/>',
 settings:'<circle cx="12" cy="12" r="3"/><path d="m19.4 15 .1.1 1.1 1.9-1.8 1.8-1.9-1.1a7.5 7.5 0 0 1-1.5.6l-.5 2.1h-2.6l-.5-2.1a7.5 7.5 0 0 1-1.5-.6l-1.9 1.1-1.8-1.8 1.1-1.9a7.5 7.5 0 0 1-.6-1.5l-2.1-.5v-2.6l2.1-.5a7.5 7.5 0 0 1 .6-1.5L5 6.5l1.8-1.8 1.9 1.1a7.5 7.5 0 0 1 1.5-.6l.5-2.1h2.6l.5 2.1a7.5 7.5 0 0 1 1.5.6l1.9-1.1 1.8 1.8-1.1 1.9a7.5 7.5 0 0 1 .6 1.5l2.1.5v2.6l-2.1.5a7.5 7.5 0 0 1-.6 1.5Z"/>',
 bell:'<path d="M18 9a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9M10 21h4"/>',
 privacy:'<rect x="5" y="10" width="14" height="11" rx="2"/><path d="M8 10V7a4 4 0 0 1 8 0v3M12 14v3"/>',
 download:'<path d="M12 3v12m-4-4 4 4 4-4M4 17v4h16v-4"/>',
 help:'<circle cx="12" cy="12" r="9"/><path d="M9.7 9a2.4 2.4 0 1 1 4.1 1.7c-1.1 1.1-1.8 1.4-1.8 3M12 17.5v.1"/>',
 about:'<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 7.5v.1"/>',
 logout:'<path d="M10 17l5-5-5-5M15 12H3M12 3h7a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-7"/>'
};
const svg=k=>'<svg viewBox="0 0 24 24" aria-hidden="true">'+(icons[k]||icons.about)+'</svg>';
const trigger=document.createElement('button');trigger.type='button';trigger.className='account-profile-trigger';trigger.setAttribute('aria-label','Open account menu');trigger.setAttribute('aria-expanded','false');trigger.innerHTML='<img alt="" src="'+fallback+'">';
const menu=document.createElement('aside');menu.id='sastifyAccountMenu';menu.className='sastify-account-menu';menu.style.cssText='position:fixed;z-index:10000;left:auto;right:10px;width:max-content;min-width:224px;max-width:min(244px,calc(100vw - 52px));max-height:min(68vh,560px);overflow-x:hidden;overflow-y:auto;overscroll-behavior:contain;-webkit-overflow-scrolling:touch;touch-action:pan-y;background:#fff;border:1px solid #e6ebf2;border-radius:18px;padding:8px;box-shadow:0 18px 55px rgba(15,35,65,.2);box-sizing:border-box;';menu.setAttribute('aria-label','Account menu');
const sections=[
 ['SHOPPING & SELLING',[['My Orders','orders','/my-orders.html'],['Favorites','heart','/shop.html#favorites'],['Seller Center','seller','/seller-dashboard.html'],['My Reviews','star','/my-reviews.html'],['Saved Addresses','pin','/address-book.html']]],
 ['PREFERENCES & SUPPORT',[['Settings','settings','/account-settings.html'],['Notifications','bell','/notifications.html'],['Privacy & Security','privacy','/privacy-security.html'],['Download SASTIFY App','download','/#download-app'],['Help & Support','help','/help-support.html'],['About SASTIFY','about','/#about']]]
];
function name(){const u=session?.user||{},m=u.user_metadata||{};return profile.full_name||profile.name||m.full_name||m.name||u.email?.split('@')[0]||'SASTIFY Member'}
function username(){const u=session?.user||{},m=u.user_metadata||{};return profile.username||m.username||u.email?.split('@')[0]||'username'}
function avatar(){const m=session?.user?.user_metadata||{};return profile.avatar_url||profile.profile_photo_url||profile.profile_image_url||m.avatar_url||m.profile_photo_url||fallback}
function close(){menu.classList.remove('open');document.documentElement.classList.remove('sastify-account-menu-open');document.body.classList.remove('sastify-account-menu-open');trigger.setAttribute('aria-expanded','false')}
function link(label,key,url,extra=''){return '<a class="sastify-account-link '+extra+'" href="'+url+'"><span class="account-link-icon">'+svg(key)+'</span><span>'+label+'</span></a>'}
function render(){
 const n=esc(name()),un=esc(username()),photo=esc(avatar()),switchLabel=social?'Switch to Shop':'Switch to Social',switchUrl=social?'/shop.html':'/social.html';
 menu.innerHTML='<a class="sastify-account-profile" href="'+profileUrl+'"><img src="'+photo+'" alt=""><span class="sastify-account-profile-copy"><strong>'+n+'</strong><span>@'+un+'</span></span></a>'+
 '<div class="sastify-account-identity"><small>User Name</small><b>'+n+'</b><span>@'+un+'</span><a href="'+profileUrl+'">View Profile →</a></div>'+
 '<div class="sastify-account-section"><div class="sastify-account-section-label">ACCOUNT</div>'+
 link('My Profile','profile','/profile.html?from='+(social?'social':'shop'))+
 link('Get Blue Tick','tick','/verification.html')+
 link(switchLabel,'switch',switchUrl,'switch')+'</div>'+
 sections.map(s=>'<div class="sastify-account-section"><div class="sastify-account-section-label">'+s[0]+'</div>'+s[1].map(x=>link(x[0],x[1],x[2])).join('')+'</div>').join('')+
 '<div class="sastify-account-section"><button type="button" class="sastify-account-link logout" id="sastifyAccountLogout"><span class="account-link-icon">'+svg('logout')+'</span><span>Log Out</span></button></div>';
 menu.querySelectorAll('a').forEach(a=>a.addEventListener('click',close));
 menu.querySelector('#sastifyAccountLogout').addEventListener('click',async e=>{const btn=e.currentTarget;btn.disabled=true;btn.querySelector('span:last-child').textContent='Logging out…';try{await window.SASTIFY_AUTH?.logout()}finally{location.href='/login.html'}});
 trigger.querySelector('img').src=avatar();
}
const top=document.querySelector('.top-main')||document.querySelector('.topin')||document.querySelector('.topline')||document.querySelector('.top-inner')||document.querySelector('.top-actions')||document.querySelector('.top')||document.querySelector('.chat-head');
if(!top)return;
top.appendChild(trigger);document.body.appendChild(menu);
trigger.addEventListener('click',e=>{e.stopPropagation();if(menu.classList.contains('open'))return close();const rect=trigger.getBoundingClientRect(),vw=document.documentElement.clientWidth,vh=window.innerHeight;menu.style.top=Math.max(8,Math.round(rect.bottom+7))+'px';menu.style.right=Math.max(10,Math.round(vw-rect.right))+'px';menu.style.left='auto';menu.style.maxHeight=Math.max(180,Math.min(Math.round(vh*.68),vh-Math.round(rect.bottom)-24))+'px';menu.classList.add('open');document.documentElement.classList.add('sastify-account-menu-open');document.body.classList.add('sastify-account-menu-open');trigger.setAttribute('aria-expanded','true');menu.scrollTop=0});
document.addEventListener('click',e=>{if(!menu.contains(e.target)&&!trigger.contains(e.target))close()});
document.addEventListener('keydown',e=>{if(e.key==='Escape')close()});
async function load(){try{session=await window.SASTIFY_AUTH?.getSession()}catch(_){}if(!session?.user?.id){trigger.style.display='none';return}profile={...(session.user.user_metadata||{})};render();try{const r=await fetch(API+'/rest/v1/profiles?select=*&id=eq.'+encodeURIComponent(session.user.id)+'&limit=1',{headers:{apikey:KEY,Authorization:'Bearer '+session.access_token}});if(r.ok){const rows=await r.json();if(rows?.[0])profile={...profile,...rows[0]};render()}}catch(_){}}
window.addEventListener('sastify:auth',e=>{if(!e.detail?.session){trigger.style.display='none';close()}else{trigger.style.display='grid';load()}});
load();
})();