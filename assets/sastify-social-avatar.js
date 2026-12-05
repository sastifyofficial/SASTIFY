/* SASTIFY shared Social profile avatar resolver — stable cached first paint */
(()=>{'use strict';
const API='https://eepluqdmtvsvhqxcvtll.supabase.co';
const KEY='sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM';
const fallback='data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><rect width="80" height="80" rx="40" fill="#eaf0f8"/><circle cx="40" cy="29" r="14" fill="#9aabc1"/><path d="M12 75c3-18 13-27 28-27s25 9 28 27" fill="#9aabc1"/></svg>');
function photoFrom(o){if(!o)return'';for(const k of ['avatar_url','profile_photo_url','profile_image_url','photo_url','image_url','profile_picture','avatar','photo'])if(typeof o[k]==='string'&&o[k].trim())return o[k].trim();return'';}
function images(){return [...document.querySelectorAll('#tabAvatar,#bottomProfileAvatar,#socialProfileTabAvatar,#socialTabAvatar,[data-sastify-profile-avatar]')];}
function paint(src){images().forEach(img=>{img.alt='';img.removeAttribute('title');img.style.transition='none';if(img.getAttribute('src')!==src)img.src=src;img.classList.add('avatar-ready');img.style.visibility='visible';img.style.opacity='1';});}
async function run(){const imgs=images();if(!imgs.length)return;let user=null,session=null;try{session=await window.SASTIFY_AUTH?.getSession();user=session?.user;}catch(_){}if(!user)return;
const cacheKey='sastify_social_avatar_'+user.id;let cached='';try{cached=localStorage.getItem(cacheKey)||'';}catch(_){}
if(cached)paint(cached);else imgs.forEach(img=>{img.style.visibility='hidden';img.style.opacity='0';img.classList.remove('avatar-ready');});
let photo=photoFrom(user.user_metadata);
try{const r=await fetch(API+'/rest/v1/profiles?select=*&id=eq.'+encodeURIComponent(user.id)+'&limit=1',{headers:{apikey:KEY,Authorization:'Bearer '+session.access_token}});if(r.ok){const rows=await r.json();photo=photoFrom(rows?.[0])||photo;}}catch(_){}
const src=photo||fallback;if(src!==cached){paint(src);try{if(photo)localStorage.setItem(cacheKey,photo);else localStorage.removeItem(cacheKey);}catch(_){}}
const main=document.getElementById('avatar');if(main&&photo&&main.getAttribute('src')!==photo)main.src=photo;
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',run,{once:true});else run();
})();