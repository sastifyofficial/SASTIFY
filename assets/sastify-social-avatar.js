/* SASTIFY shared Social profile avatar resolver — synchronous cached first paint */
(()=>{'use strict';
const API='https://eepluqdmtvsvhqxcvtll.supabase.co';
const KEY='sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM';
const fallback='data:image/svg+xml,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="80" height="80" viewBox="0 0 80 80"><rect width="80" height="80" rx="40" fill="#eaf0f8"/><circle cx="40" cy="29" r="14" fill="#9aabc1"/><path d="M12 75c3-18 13-27 28-27s25 9 28 27" fill="#9aabc1"/></svg>');
function photoFrom(o){if(!o)return'';for(const k of ['avatar_url','profile_photo_url','profile_image_url','photo_url','image_url','profile_picture','avatar','photo'])if(typeof o[k]==='string'&&o[k].trim())return o[k].trim();return'';}
function images(){return [...document.querySelectorAll('#tabAvatar,#bottomProfileAvatar,#socialProfileTabAvatar,#socialTabAvatar,[data-sastify-profile-avatar]')];}
function paint(src){images().forEach(img=>{img.alt='';img.removeAttribute('title');img.style.transition='none';if(img.getAttribute('src')!==src)img.src=src;img.classList.add('avatar-ready');img.style.visibility='visible';img.style.opacity='1';});}
function readStoredSession(){try{return JSON.parse(localStorage.getItem('sastify_session')||'null')}catch(_){return null}}
const initialSession=readStoredSession(),initialUser=initialSession?.user,initialId=initialUser?.id;
const cacheKey=initialId?'sastify_social_avatar_'+initialId:'';
let cached='';try{if(cacheKey)cached=localStorage.getItem(cacheKey)||'';}catch(_){}
const initialPhoto=photoFrom(initialUser?.user_metadata);
const firstPaint=cached||initialPhoto;
if(firstPaint)paint(firstPaint);
else images().forEach(img=>{img.src=fallback;img.classList.add('avatar-ready');img.style.visibility='visible';img.style.opacity='1';});
async function run(){
 let session=initialSession,user=initialUser;
 try{const refreshed=await window.SASTIFY_AUTH?.getSession();if(refreshed){session=refreshed;user=refreshed.user||user;}}catch(_){}
 if(!user||!session?.access_token)return;
 const key='sastify_social_avatar_'+user.id;
 let known='';try{known=localStorage.getItem(key)||'';}catch(_){}
 const metaPhoto=photoFrom(user.user_metadata);
 if(!known&&metaPhoto){paint(metaPhoto);try{localStorage.setItem(key,metaPhoto);}catch(_){}}
 try{const r=await fetch(API+'/rest/v1/profiles?select=*&id=eq.'+encodeURIComponent(user.id)+'&limit=1',{headers:{apikey:KEY,Authorization:'Bearer '+session.access_token}});if(r.ok){const rows=await r.json();const latest=photoFrom(rows?.[0])||metaPhoto;if(latest){try{localStorage.setItem(key,latest);}catch(_){}if(latest!==(known||firstPaint))paint(latest);}}}catch(_){}
}
run();
})();