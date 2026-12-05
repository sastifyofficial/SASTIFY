/* SASTIFY shared Social profile avatar resolver */
(()=>{'use strict';
const API='https://eepluqdmtvsvhqxcvtll.supabase.co';
const KEY='sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM';
const fallback='data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><rect width="80" height="80" rx="40" fill="#eaf0f8"/><circle cx="40" cy="29" r="14" fill="#9aabc1"/><path d="M12 75c3-18 13-27 28-27s25 9 28 27" fill="#9aabc1"/></svg>');
function photoFrom(o){if(!o)return'';for(const k of ['avatar_url','profile_photo_url','profile_image_url','photo_url','image_url','profile_picture','avatar','photo'])if(typeof o[k]==='string'&&o[k].trim())return o[k].trim();return'';}
async function run(){try{
const session=await window.SASTIFY_AUTH?.getSession();const user=session?.user;if(!user)return;
let photo=photoFrom(user.user_metadata);
try{const r=await fetch(API+'/rest/v1/profiles?select=*&id=eq.'+encodeURIComponent(user.id)+'&limit=1',{headers:{apikey:KEY,Authorization:'Bearer '+session.access_token}});if(r.ok){const rows=await r.json();photo=photoFrom(rows?.[0])||photo;}}catch(_){}
const src=photo||fallback;
document.querySelectorAll('#tabAvatar,#bottomProfileAvatar,#socialProfileTabAvatar,#socialTabAvatar,[data-sastify-profile-avatar]').forEach(img=>{img.classList.remove('avatar-ready');img.alt='';img.removeAttribute('title');img.onload=()=>{img.classList.add('avatar-ready');img.style.visibility='visible';img.style.opacity='1';};img.onerror=()=>{img.onerror=null;img.src=fallback;img.classList.add('avatar-ready');img.style.visibility='visible';img.style.opacity='1';};img.src=src;if(img.complete&&img.naturalWidth){img.classList.add('avatar-ready');img.style.visibility='visible';img.style.opacity='1';}});
const main=document.getElementById('avatar');if(main&&photo)main.src=photo;
}catch(_){}}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',run,{once:true});else run();
})();
