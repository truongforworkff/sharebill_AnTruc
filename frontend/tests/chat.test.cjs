const assert = require('node:assert/strict'), vm = require('node:vm'), fs = require('node:fs');
const {randomUUID} = require('node:crypto');
const elements = new Map();
const document = {
 body:{dataset:{},classList:{remove(){}}}, addEventListener(){},
 querySelector(selector){
  if(!elements.has(selector))elements.set(selector,{value:'',textContent:'',innerHTML:'',style:{},addEventListener(){},setAttribute(){},showModal(){},close(){},focus(){},requestSubmit(){this.onsubmit({preventDefault(){}});}});
  return elements.get(selector);
 },
};
const context = vm.createContext({assert,document,URL,crypto:{randomUUID},Money:require('../money.js'),Membership:require('../membership.js'),window:{scrollTo(){},addEventListener(){}},location:{hash:'',href:'http://localhost:4173/'},setTimeout:()=>0,clearTimeout(){}});
for(const file of ['flows.js','app.js','groups.js','chat.js','invitations.js'])vm.runInContext(fs.readFileSync(require.resolve('../'+file),'utf8'),context);
vm.runInContext(`
 const g=groups[0],actor=g.access.members[0].id,guest=g.access.members.find(m=>!m.accountId);
 const before=JSON.stringify(g.state.bills);
 assert.throws(()=>appendChatMessage(g,'unknown','Hi'),/không thuộc/);
 assert.throws(()=>appendChatMessage(g,guest.id,'Hi'),/Liên kết/);
 assert.throws(()=>appendChatMessage(g,actor,'  '),/ký tự/);
 assert.throws(()=>appendChatMessage(g,actor,'a'.repeat(2001)),/ký tự/);
 actions.chat();
 $('#chat-input').value='  <b>Đi ăn nhé</b> 😄\\nChốt 7h  ';
 $('#chat-input').oninput();
 $('#chat-form').requestSubmit();
 assert.equal(g.messages.length,1);
 assert.equal(g.messages[0].text,'<b>Đi ăn nhé</b> 😄\\nChốt 7h');
 assert.match($('#chat-messages').innerHTML,/&lt;b&gt;Đi ăn nhé&lt;\\/b&gt;/);
 assert.doesNotMatch($('#chat-messages').innerHTML,/<b>Đi ăn nhé<\\/b>/);
 assert.equal($('#chat-input').value,'');
 appendChatMessage(g,actor,g.messages[0].text,g.messages[0].id);
 assert.equal(g.messages.length,1);
 assert.throws(()=>appendChatMessage(g,actor,'Khác',g.messages[0].id),/nội dung khác/);
 assert.equal(JSON.stringify(g.state.bills),before);
 $('#chat-input').value='Nháp nhóm bạn';$('#chat-input').oninput();
 switchGroup('office');actions.chat();
 assert.equal(groups[1].messages.length,0);
 assert.doesNotMatch($('#main').innerHTML,/Nháp nhóm bạn|Chốt 7h/);
 $('#chat-input').value='Tin văn phòng';$('#chat-form').requestSubmit();
 switchGroup('friends');actions.chat();
 assert.equal(g.messages.length,1);
 assert.match($('#main').innerHTML,/Nháp nhóm bạn/);
 assert.doesNotMatch($('#main').innerHTML,/Tin văn phòng/);
 inviteGroupId=g.id;inviteToken=Membership.issue(g.access,'personal',guest.id,'private',g.access.leaderId).token;
 invitePreview('chat');
 assert.match($('#sheet-content').innerHTML,/Đi ăn nhé/);
 assert.doesNotMatch($('#sheet-content').innerHTML,/chat-form|chat-input/);
 Membership.revoke(g.access,inviteToken,g.access.leaderId);invitePreview('chat');
 assert.doesNotMatch($('#sheet-content').innerHTML,/Đi ăn nhé/);
 inviteToken=Membership.issue(g.access,'general',null,'general',g.access.leaderId).token;
 invitePreview('chat');
 assert.match($('#sheet-content').innerHTML,/Yêu cầu tham gia nhóm/);
 assert.doesNotMatch($('#sheet-content').innerHTML,/Đi ăn nhé/);
`,context);
console.log('Passed: chat sender permissions, per-group messages/drafts, plain text, retries, unchanged ledger and scoped guest reading.');
