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
