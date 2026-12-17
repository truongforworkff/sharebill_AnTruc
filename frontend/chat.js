// shortcut: chat lives in this tab; authenticated server storage is needed for delivery across devices.
const chatDrafts = new Map();
for (const g of groups) g.messages ??= [];
function chatDraft(g){
 if(!chatDrafts.has(g.id))chatDrafts.set(g.id,{text:'',actor:g.access.members.find(m=>m.accountId==='me').id});
 return chatDrafts.get(g.id);
}
function appendChatMessage(g,actor,text,id=crypto.randomUUID()){
 const member=g.access.members.find(m=>m.id===actor);
 if(!member)throw Error('Bạn không thuộc nhóm này.');
 if(!member.accountId)throw Error('Liên kết tài khoản để gửi tin nhắn.');
 const body=text.trim();
 if(!body||body.length>2000)throw Error('Tin nhắn cần từ 1 đến 2.000 ký tự.');
 if(!id)throw Error('Thiếu mã tin nhắn.');
 const existing=g.messages.find(m=>m.id===id);
 if(existing){if(existing.senderId!==actor||existing.text!==body)throw Error('Mã tin nhắn đã được dùng cho nội dung khác.');return existing;}
 const message={id,senderId:actor,text:body,createdAt:new Date().toISOString()};
 g.messages.push(message);return message;
}
function chatMessages(g,actor){
 return (g.messages||[]).map(m=>{
  const mine=m.senderId===actor,name=g.access.members.find(x=>x.id===m.senderId)?.name||'Thành viên';
  const stamp=new Intl.DateTimeFormat('vi-VN',{day:'2-digit',month:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(m.createdAt));
  return `<article class="chat-message ${mine?'mine':''}"><strong>${mine&&name!=='Bạn'?'Bạn · ':''}${esc(name)}</strong><p>${esc(m.text)}</p><small>${stamp}${mine?' · Đã lưu trong phiên':''}</small></article>`;
 }).join('')||`<div class="chat-empty">${icon('users')}<h2>Hẹn kèo đầu tiên nhé!</h2><p>Rủ đi ăn, chốt giờ hẹn, chuyện gì của nhóm cũng có chỗ ở đây.</p></div>`;
}
function chatPage(){
 const g=groups.find(g=>g.id===activeGroupId),d=chatDraft(g),canSend=!!g.access.members.find(m=>m.id===d.actor)?.accountId;
 return `<section class="chat-screen"><div class="chat-header"><button data-action="home" aria-label="Về nhóm">‹</button><div><h2>${esc(g.name)}</h2><small>${g.access.members.length} thành viên · Chat nhóm</small></div></div><div class="chat-demo"><span>Bản mẫu · Chỉ lưu trong phiên</span><label>Thử vai<select id="chat-actor" aria-label="Đổi vai chat thử nghiệm">${g.access.members.map(m=>`<option value="${esc(m.id)}" ${m.id===d.actor?'selected':''}>${esc(m.name)}</option>`).join('')}</select></label></div><div class="chat-messages" id="chat-messages" role="log" aria-label="Tin nhắn nhóm" aria-live="polite">${chatMessages(g,d.actor)}</div><form id="chat-form" class="chat-composer"><p class="error" id="chat-error" role="alert">${canSend?'':'Liên kết tài khoản để gửi tin nhắn.'}</p><div><textarea id="chat-input" aria-label="Tin nhắn" placeholder="Nhắn cả nhóm…" rows="1" maxlength="2000" ${canSend?'':'disabled'}>${esc(d.text)}</textarea><button id="chat-send" type="submit" aria-label="Gửi tin nhắn" ${canSend&&d.text.trim()?'':'disabled'}>${icon('arrow')}</button></div></form></section>`;
}
function mountChat(){
 const g=groups.find(g=>g.id===activeGroupId),d=chatDraft(g),input=$('#chat-input'),send=$('#chat-send'),list=$('#chat-messages'),form=$('#chat-form');
 list.scrollTop=list.scrollHeight;
 input.oninput=()=>{d.text=input.value;send.disabled=!input.value.trim();};
 input.onkeydown=e=>{if(e.key==='Enter'&&!e.shiftKey&&!e.isComposing){e.preventDefault();form.requestSubmit();}};
 $('#chat-actor').onchange=e=>{d.actor=e.target.value;render();};
 form.onsubmit=e=>{
  e.preventDefault();
  try{appendChatMessage(g,d.actor,input.value);d.text='';input.value='';send.disabled=true;$('#chat-error').textContent='';list.innerHTML=chatMessages(g,d.actor);list.scrollTop=list.scrollHeight;input.focus();}
  catch(error){$('#chat-error').textContent=error.message;}
 };
}
Object.assign(actions,{chat:()=>go('chat')});
