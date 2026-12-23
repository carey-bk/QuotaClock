'use strict';
const $=(selector,root=document)=>root.querySelector(selector), $$=(selector,root=document)=>[...root.querySelectorAll(selector)];
const reducedMotion=matchMedia('(prefers-reduced-motion: reduce)');

// Navigation
const header=$('.site-header'),navToggle=$('.nav-toggle'),navigation=$('#navigation');
function setNavigation(open){
 navigation?.classList.toggle('open',open);
 navToggle?.setAttribute('aria-expanded',String(open));
 navToggle?.setAttribute('aria-label',open?'Close navigation':'Open navigation');
}
navToggle?.addEventListener('click',()=>setNavigation(navToggle.getAttribute('aria-expanded')!=='true'));
navigation?.addEventListener('click',event=>{if(event.target.closest('a'))setNavigation(false);});
document.addEventListener('click',event=>{if(header&&!header.contains(event.target))setNavigation(false);});
document.addEventListener('keydown',event=>{if(event.key==='Escape'&&navToggle?.getAttribute('aria-expanded')==='true'){setNavigation(false);navToggle.focus();}});
const markHeader=()=>header?.classList.toggle('scrolled',scrollY>8);
addEventListener('scroll',markHeader,{passive:true});markHeader();

// Dialogs
$$('[data-release-info]').forEach(button=>button.addEventListener('click',()=>$('#release-dialog')?.showModal()));
$$('.dialog-close,.dialog-done').forEach(button=>button.addEventListener('click',()=>button.closest('dialog').close()));
$$('dialog').forEach(dialog=>dialog.addEventListener('click',event=>{if(event.target===dialog)dialog.close();}));

// Downloads stay plain links. On a Mac the installation guide follows the click; elsewhere the link is shared instead.
const downloadDialog=$('#download-dialog'),macDialog=$('#mac-dialog');
const isMac=/mac/i.test(navigator.userAgentData?.platform||navigator.platform||'')&&navigator.maxTouchPoints<=1;
const shareButton=macDialog&&$('[data-share-link]',macDialog),shareStatus=macDialog&&$('.dialog-status',macDialog);
if(macDialog&&!isMac){
 $$('.button.accent[data-download]').forEach(link=>link.textContent='Get it for your Mac');
 if(navigator.share)shareButton.textContent='Share link';
}
$$('[data-download]').forEach(link=>link.addEventListener('click',event=>{
 if(!isMac&&macDialog){event.preventDefault();shareStatus.textContent='';macDialog.showModal();return;}
 if(downloadDialog)setTimeout(()=>downloadDialog.showModal(),250);
}));
shareButton?.addEventListener('click',async()=>{
 const url=location.href.split('#')[0];
 try{
  if(navigator.share){await navigator.share({title:document.title,url});return;}
  await navigator.clipboard.writeText(url);shareStatus.textContent='Link copied. Open it on your Mac to download.';
 }catch(error){if(error?.name!=='AbortError')shareStatus.textContent=url;}
});
macDialog&&$('[data-download-anyway]',macDialog)?.addEventListener('click',()=>macDialog.close());

// Light and dark window
const heroStage=$('.hero-stage');
$$('[data-set-appearance]').forEach(button=>button.addEventListener('click',async()=>{
 const appearance=button.dataset.setAppearance,next=$(`.window.is-${appearance}`,heroStage);
 $$('[data-set-appearance]').forEach(other=>other.setAttribute('aria-pressed',String(other===button)));
 next.loading='eager';
 try{await next.decode();}catch{}
 if(button.getAttribute('aria-pressed')!=='true')return;
 heroStage.dataset.appearance=appearance;
 $$('.window',heroStage).forEach(image=>image.hidden=image!==next);
}));

// Tabs of the source pages
const tabs=$$('[role=tab]');
function selectTab(tab){
 for(const other of tabs){const chosen=other===tab;other.setAttribute('aria-selected',String(chosen));other.tabIndex=chosen?0:-1;$('#'+other.getAttribute('aria-controls')).hidden=!chosen;}
}
tabs.forEach((tab,index)=>{
 tab.addEventListener('click',()=>selectTab(tab));
 tab.addEventListener('keydown',event=>{
  const next={ArrowRight:tabs[(index+1)%tabs.length],ArrowLeft:tabs.at(index-1),Home:tabs[0],End:tabs.at(-1)}[event.key];
  if(next){event.preventDefault();selectTab(next);next.focus();}
 });
});

// Hotspots sit on the pictures: [left, top, width, height] in the 1040 pixels of a scene.
function placeOn(node,[x,y,width,height],sceneHeight){
 Object.assign(node.style,{left:`${x/10.4}%`,top:`${y/sceneHeight*100}%`,width:`${width/10.4}%`,height:`${height/sceneHeight*100}%`});
}
// Menu panel: each row opens a real picture of the panel with that row open.
const menuScene=$('[data-menu-scene]');
const wideRow=top=>[170,top,700,92],openRow=top=>[170,top,700,335];
const menuLayouts=[
 [wideRow(557),wideRow(649),wideRow(740),wideRow(831)],
 [openRow(563),wideRow(980),wideRow(1072),wideRow(1164)],
 [wideRow(557),openRow(655),wideRow(1072),wideRow(1164)],
 [wideRow(557),wideRow(649),openRow(748),wideRow(1160)],
 [wideRow(557),wideRow(649),wideRow(740),openRow(840)]
];
if(menuScene){
 const picture=$('img',menuScene),rows=$$('[data-menu-row]',menuScene),frames=new Map();
 let open=0;
 const place=()=>rows.forEach((row,index)=>placeOn(row,menuLayouts[open][index],1424));
 function frame(number){
  if(!frames.has(number)){
   const image=new Image(1040,1424);
   image.src=picture.src.replace('menu-rest','menu-open-'+number);image.alt='';image.setAttribute('aria-hidden','true');
   menuScene.insertBefore(image,$('.hotspots',menuScene));frames.set(number,image);
  }
  return frames.get(number);
 }
 rows.forEach((row,index)=>{
  row.addEventListener('pointerenter',()=>frame(index+1));
  row.addEventListener('click',async()=>{
   open=open===index+1?0:index+1;const wanted=open;
   rows.forEach((other,place)=>other.setAttribute('aria-expanded',String(place+1===open)));
   if(wanted)try{await frame(wanted).decode();}catch{}
   if(open!==wanted)return;
   for(const [number,image] of frames)image.classList.toggle('is-shown',number===open);
   place();
  });
 });
 place();
}

// Switching accounts: real pictures of the panel, with a pointer that shows the way once.
const switchScene=$('[data-switch-scene]');
if(switchScene){
 const replay=$('[data-switch-replay]'),status=$('[data-switch-status]'),pointer=$('.pointer',switchScene);
 const buttons=Object.fromEntries($$('[data-switch]',switchScene).map(button=>[button.dataset.switch,button]));
 // The two buttons are as wide as their words.
 const words=document.documentElement.lang==='en'?{cancel:[568,634,128,64],confirm:[716,634,128,64]}:{cancel:[630,634,98,64],confirm:[746,634,98,64]};
 const areas={ask:[172,588,696,92],icon:[184,612,48,46],...words};
 for(const [name,button] of Object.entries(buttons))placeOn(button,areas[name],1096);
 const messages={rest:'Codex Alpha has 6% left. Codex Beta is full.',asked:'Switch to Codex Beta? This restarts Codex and interrupts running tasks.',busy:'Codex restarts with the other account.',done:'Codex Beta is signed in, with 100% left.'};
 let run=0;
 const pause=time=>new Promise(resolve=>setTimeout(resolve,time));
 function show(state){
  switchScene.dataset.state=state;
  buttons.ask.hidden=!['rest','pointed'].includes(state);buttons.cancel.hidden=buttons.confirm.hidden=state!=='asked';
  const step=state==='pointed'?'rest':state;
  $$('[data-step]').forEach(node=>node.dataset.step===step?node.setAttribute('aria-current','step'):node.removeAttribute('aria-current'));
  if(messages[state]&&!switchScene.classList.contains('is-playing'))status.textContent=messages[state];
  replay.textContent=state==='done'?'Play it again':'Play it';
 }
 function point(name,away=[0,0]){
  const [x,y,w,h]=areas[name],scale=switchScene.clientWidth/1040;
  pointer.style.transform=`translate(${(x+w*.55+away[0])*scale}px,${(y+h*.5+away[1])*scale}px)`;
 }
 async function finish(mine){
  show('busy');await pause(reducedMotion.matches?600:1900);
  if(run===mine)show('done');
 }
 async function play(){
  const mine=++run,wait=async time=>{await pause(time);return run!==mine;};
  show('rest');
  if(!reducedMotion.matches){point('icon',[330,170]);switchScene.classList.add('is-playing');}
  if(await wait(700))return;point('icon');
  if(await wait(500))return;show('pointed');
  if(await wait(1100))return;show('asked');
  if(await wait(500))return;point('confirm');
  if(await wait(1500))return;
  switchScene.classList.remove('is-playing');await finish(mine);
 }
 const take=()=>{run++;switchScene.classList.remove('is-playing');return run;};
 buttons.ask.addEventListener('pointerenter',event=>{if(event.pointerType==='mouse'&&!switchScene.classList.contains('is-playing')&&switchScene.dataset.state==='rest')show('pointed');});
 buttons.ask.addEventListener('pointerleave',()=>{if(!switchScene.classList.contains('is-playing')&&switchScene.dataset.state==='pointed')show('rest');});
 buttons.ask.addEventListener('focus',()=>{if(buttons.ask.matches(':focus-visible')&&switchScene.dataset.state==='rest')show('pointed');});
 buttons.ask.addEventListener('click',()=>{const byKey=buttons.ask.matches(':focus-visible');take();show('asked');if(byKey)buttons.confirm.focus({preventScroll:true});});
 buttons.cancel.addEventListener('click',()=>{const byKey=buttons.cancel.matches(':focus-visible');take();show('rest');if(byKey)buttons.ask.focus({preventScroll:true});});
 buttons.confirm.addEventListener('click',()=>{const byKey=buttons.confirm.matches(':focus-visible');finish(take());if(byKey)replay.focus({preventScroll:true});});
 replay.addEventListener('click',play);
 show('rest');
 // It plays by itself once, unless less motion is wanted or the visitor was faster.
 const observer=new IntersectionObserver(entries=>{
  if(!entries.some(entry=>entry.isIntersecting))return;
  observer.disconnect();if(!run&&!reducedMotion.matches)play();
 },{threshold:.6});
 observer.observe(switchScene);
}

// GitHub stars are an extra: without them nothing is missing.
const source=$('[data-repository]'),stars=$('[data-stars]');
if(source?.dataset.repository&&stars){
 const observer=new IntersectionObserver(async entries=>{
  if(!entries.some(entry=>entry.isIntersecting))return;
  observer.disconnect();
  try{
   const response=await fetch(`https://api.github.com/repos/${source.dataset.repository}`,{signal:AbortSignal.timeout(5000),credentials:'omit',referrerPolicy:'no-referrer'});
   const count=response.ok?(await response.json()).stargazers_count:0;
   if(count>=10){stars.textContent=`★ ${count.toLocaleString()}`;stars.hidden=false;}
  }catch{}
 },{rootMargin:'300px'});
 observer.observe(source);
}
