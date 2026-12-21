// Safari's keyboard changes the visual viewport without resizing the layout viewport.
(() => {
 const viewport=window.visualViewport;
 function keepInputVisible(){
  const sheet=document.querySelector('#sheet'),body=document.querySelector('#sheet-content'),input=document.activeElement;
  if(!sheet?.open||!body?.contains(input)||!input.matches('input,select,textarea'))return;
  const bounds=body.getBoundingClientRect(),field=input.getBoundingClientRect();
  if(field.bottom>bounds.bottom-12)body.scrollTop+=field.bottom-bounds.bottom+12;
  else if(field.top<bounds.top+12)body.scrollTop+=field.top-bounds.top-12;
 }
 function sync(resize=false){
  // Let pinch zoom magnify the existing layout instead of shrinking it again.
  if(viewport&&viewport.scale!==1)return;
  const style=document.documentElement.style;
  style.setProperty('--visual-height',`${viewport?.height??window.innerHeight}px`);
  style.setProperty('--visual-top',`${viewport?.offsetTop??0}px`);
  if(resize)requestAnimationFrame(keepInputVisible);
 }
 window.addEventListener('resize',()=>sync(true));
 viewport?.addEventListener('resize',()=>sync(true));
 viewport?.addEventListener('scroll',()=>sync());
 document.addEventListener('focusin',()=>requestAnimationFrame(keepInputVisible));
 sync();
})();
