// Pointer focus keeps the caret; keyboard navigation keeps a visible focus ring.
document.addEventListener('pointerdown',()=>{
 document.documentElement.dataset.focus='pointer';
},true);
document.addEventListener('keydown',event=>{
 if(!event.altKey&&!event.ctrlKey&&!event.metaKey&&
    (event.key==='Tab'||event.key.startsWith('Arrow'))){
  delete document.documentElement.dataset.focus;
 }
},true);
