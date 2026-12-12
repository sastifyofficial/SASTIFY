/* Shared owner-configured notification sounds. */
(()=>{'use strict';
 if(window.SASTIFY_SOUNDS)return;
 const API='https://eepluqdmtvsvhqxcvtll.supabase.co';
 const KEY='sb_publishable_IyNT7oX8fjD0ejmXsWN9yA_09hBFkbM';
 const urls={letter:'',chess:''},players={};
 let loaded=false,unlocked=false;
 async function load(){
  if(loaded)return;loaded=true;
  try{const r=await fetch(API+'/rest/v1/sastify_sound_settings?select=key,public_url',{headers:{apikey:KEY}});
   if(!r.ok)throw Error('Sound settings unavailable');
   (await r.json()).forEach(x=>{if(x.key==='letter'||x.key==='chess')urls[x.key]=x.public_url||''});
  }catch(e){loaded=false;console.warn('SASTIFY sound settings could not load',e)}
 }
 function unlock(){unlocked=true;load()}
 ['pointerdown','touchstart','keydown'].forEach(evt=>document.addEventListener(evt,unlock,{once:true,passive:true}));
 async function play(key){
  await load();if(!urls[key]||!unlocked)return false;
  try{let audio=players[key];if(!audio){audio=new Audio();audio.preload='auto';players[key]=audio}
   audio.pause();audio.src=urls[key];audio.currentTime=0;await audio.play();return true;
  }catch(e){console.info('SASTIFY sound playback was blocked',e);return false}
 }
 window.SASTIFY_SOUNDS={play,refresh:async()=>{loaded=false;await load()},isUnlocked:()=>unlocked};
 load();
})();