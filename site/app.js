'use strict';
const $=(selector,root=document)=>root.querySelector(selector), $$=(selector,root=document)=>[...root.querySelectorAll(selector)];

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

// Liquid Glass. The page is complete without it: elements marked data-glass have a frosted CSS look of their own.
// glass.js draws the real thing over that, once the page has loaded and the browser has time, and only where it runs well.
// ?glass=off and ?glass=on decide by hand.
{
 const root=document.documentElement,asked=new URLSearchParams(location.search).get('glass');
 const quiet=['(prefers-reduced-motion: reduce)','(prefers-reduced-transparency: reduce)','(forced-colors: active)'].map(query=>matchMedia(query));
 const refusal=()=>{
  if(asked==='off'||quiet.some(query=>query.matches))return asked==='off'?'asked':'preference';
  if(asked==='on')return '';
  if(navigator.connection?.saveData||(navigator.hardwareConcurrency||8)<4||(navigator.deviceMemory||8)<4)return 'device';
  const gl=document.createElement('canvas').getContext('webgl2',{failIfMajorPerformanceCaveat:true});
  if(!gl)return 'webgl';
  const name=String(gl.getParameter(gl.getExtension('WEBGL_debug_renderer_info')?.UNMASKED_RENDERER_WEBGL??gl.RENDERER));
  gl.getExtension('WEBGL_lose_context')?.loseContext();
  return /swiftshader|llvmpipe|software|basic render/i.test(name)?'software':'';
 };
 const settle=why=>{root.dataset.look=why?'css':'webgl';root.dataset.lookWhy=why;if(why)window.QuotaClockGlass?.clear();};
 const glaze=()=>{
  const why=refusal();
  if(why)return settle(why);
  if(window.QuotaClockGlass)return settle(QuotaClockGlass.start()?'':'webgl');
  const script=document.createElement('script');
  script.src=(root.dataset.root||'')+$('[data-glass-script]').dataset.glassScript;
  script.onload=()=>settle(QuotaClockGlass.start()?'':'webgl');script.onerror=()=>settle('load');
  document.head.append(script);
 };
 quiet.forEach(query=>query.addEventListener('change',glaze));
 // Glass that costs the page its smooth scrolling goes again: twelve slow frames in thirty.
 let frames=0,slow=0,last=0,moved=0,watching=false;
 const watch=at=>{
  if(at-moved>160||root.dataset.look!=='webgl'){last=0;watching=false;return;}
  if(last){frames++;if(at-last>34)slow++;if(frames===30){if(slow>=12)settle('slow');frames=slow=0;}}
  last=at;requestAnimationFrame(watch);
 };
 if(!asked)addEventListener('quotaclock-slow',()=>{if(root.dataset.look==='webgl')settle('slow');});
 if(!asked)addEventListener('scroll',()=>{moved=performance.now();if(!watching&&root.dataset.look==='webgl'){watching=true;requestAnimationFrame(watch);}},{passive:true});
 if($('[data-glass-script]')){
  const later=()=>(window.requestIdleCallback??(run=>setTimeout(run,200)))(glaze,{timeout:1500});
  if(document.readyState==='complete')later();else addEventListener('load',later,{once:true});
 }
}
