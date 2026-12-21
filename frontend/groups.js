// shortcut: nhóm và tư cách thành viên là dữ liệu mẫu trong phiên; cần backend kiểm tra membership khi dùng thật.
let activeGroupId='friends';
function captureGroup(){return {fundEnabled,names,bills,payments,deposits,refunded,pendingContributions,fundEvents,policy,proposal,period,closedPeriods,feedback,notifications,notificationEnabled,invitation,policyHistory,feedbackSequence};}
function sampleGroup(memberNames,amount=0,payer=0,title='',cash=0,useFund=false,ids=memberNames.map((_,i)=>i)){return {fundEnabled:useFund,names:memberNames,bills:amount?[{id:1,title,amount,payer,ids,source:'personal',date:'Hôm nay',icon:'food'}]:[],payments:[],deposits:cash,refunded:0,pendingContributions:[],fundEvents:[],policy:{version:1,frequency:'weekly',netting:true},proposal:null,period:{number:1,start:'2026-11-02',frequency:'weekly',opening:memberNames.map(()=>0),openingFund:{cash,owed:0,available:cash}},closedPeriods:[],feedback:[],notifications:[],notificationEnabled:true,invitation:{status:'active',attendance:false},policyHistory:[],feedbackSequence:0};}
const groups=[
 {id:'friends',creatorId:'friends:member:0',name:groupName,kind:'Nhóm bạn',memberIds:['me','binh','an','chi','dung','ha','linh','huy'],state:captureGroup()},
 {id:'office',creatorId:'office:member:0',name:'Ăn trưa văn phòng',kind:'Đồng nghiệp',memberIds:['me','nam','mai','huy','lan','phuc'],state:sampleGroup(['Bạn','Nam','Mai','Huy','Lan','Phúc'],600000,0,'Cơm trưa thứ Sáu',0,false)},
 {id:'travel',creatorId:'travel:member:0',name:'Hội mê Đà Lạt',kind:'Du lịch',memberIds:['me','binh','an','chi','dung','ha','linh','huy','vy','tuan'],state:sampleGroup(['Bạn','Bình','An','Chi','Dũng','Hà','Linh','Huy','Vy','Tuấn'],900000,0,'Bữa tối Đà Lạt',6000000,true,[0,1,2,3,4,5,6,7,8])}
];
// Một Huy có cùng ID trong ba nhóm; số thứ tự và tên hiển thị không phải định danh tài khoản.
groups[1].state.bills.push({id:2,title:'Nước chiều thứ Sáu',amount:300000,ids:[0,1,2,3,4,5],payer:0,source:'personal',date:'Hôm nay',icon:'coffee'});
groups[2].state.bills.push({id:2,title:'Ăn sáng Đà Lạt',amount:630000,ids:[0,2,3,4,5,6,7,8,9],payer:0,source:'personal',date:'Hôm nay',icon:'food'});
function defaultPayer(){const g=groups.find(g=>g.id===activeGroupId);return Math.max(0,g.access?.members.findIndex(m=>m.id===g.creatorId)??0);}
function allContacts(){groups.find(g=>g.id===activeGroupId).state=captureGroup();return Money.contactDebts(groups,'me');}
function contactTotals(owe,receive){return `<div class="summary"><div class="stat"><span class="label">Bạn nợ</span><strong class="orange">${fmt(owe)}</strong></div><div class="stat"><span class="label">Nợ bạn</span><strong>${fmt(receive)}</strong></div></div>`;}
function contactAmounts(owe,receive){return `<span class="member-amounts" aria-label="Bạn cần trả ${fmt(owe)}, cần thu ${fmt(receive)}">${owe?`<b class="payable">${balanceMoney(-owe)}</b>`:''}${receive?`<b class="receivable">${balanceMoney(receive)}</b>`:''}${!owe&&!receive?'<b class="zero-balance">0Đ</b>':''}</span>`;}
function contactsPage(){
 const contacts=allContacts(),owed=contacts.reduce((s,c)=>s+c.owe,0),receive=contacts.reduce((s,c)=>s+c.receive,0);
 return `<div class="page-title"><h2>Với từng người</h2></div>${contactTotals(owed,receive)}${contacts.filter(c=>c.owe||c.receive).map(c=>`<button class="contact-card" data-action="contact-detail" data-id="${c.id}"><span class="contact-heading"><span class="avatar">${esc(c.name[0])}</span><span><strong>${esc(c.name)}</strong><small>${c.groups.length} nhóm chung</small></span>${contactAmounts(c.owe,c.receive)}<span class="contact-arrow" aria-hidden="true">›</span></span></button>`).join('')||'<div class="empty">Bạn không còn công nợ với ai.</div>'}`;
}
function contactDetail(id){
 const c=allContacts().find(c=>c.id===id);if(!c)return;
 const net=c.receive-c.owe;
 show(`<h2 class="sheet-title">Bạn & ${esc(c.name)}</h2><p class="sheet-sub">Công nợ trên ${c.groups.length} nhóm chung</p>${contactTotals(c.owe,c.receive)}<div class="net-contact"><small>Chênh lệch tổng hợp</small><strong>${net>0?c.name+' nợ bạn':net<0?'Bạn nợ '+c.name:'Hai chiều bằng nhau'}${net?' '+fmt(Math.abs(net)):''}</strong><p>Tham khảo · Chưa tất toán.</p></div><h3 class="section-heading">Chi tiết theo nhóm</h3>${c.groups.map(g=>`<button class="group-option" data-action="contact-group" data-id="${g.id}"><span class="group-option-top"><strong>${esc(g.name)}</strong>${contactAmounts(g.owe,g.receive)}<span aria-hidden="true">›</span></span></button>`).join('')}<div class="note">Thanh toán trong từng nhóm.</div>`);
}
function groupsPage(){
 groups.find(g=>g.id===activeGroupId).state=captureGroup();
 return `<div class="page-title groups-title"><h2>Nhóm của bạn</h2></div>${groups.map(g=>{const s=g.state,t=Money.personalDebts(s.bills,s.payments,s.names.length,0);return `<button class="group-option" data-action="switch-group" data-id="${g.id}"><span class="group-option-top"><span class="group-avatar">${esc(g.name[0])}</span><strong>${esc(g.name)}</strong><span aria-hidden="true">→</span></span><small>${s.names.length} thành viên</small><span class="group-money"><span>Tổng nợ <b class="orange">${fmt(t.owe)}</b></span><span>Tổng cần thu <b>${fmt(t.receive)}</b></span></span></button>`;}).join('')}`;
}
function createGroup(groupLabel,people,useFund=false){
 const label=groupLabel.trim(),memberNames=people.split('\n').map(n=>n.trim()).filter(Boolean);
 if(!label||label.length>80)throw Error('Nhập tên nhóm từ 1 đến 80 ký tự.');
 if(memberNames.length<2)throw Error('Cần ít nhất hai thành viên.');
 if(memberNames.some(n=>n.length>60))throw Error('Tên thành viên tối đa 60 ký tự.');
 const id='group-'+crypto.randomUUID();
 const members=memberNames.map((name,i)=>({id:id+':member:'+i,name,accountId:i===0?'me':null}));
 const state=sampleGroup(memberNames,0,0,'',0,useFund);
 state.period.start=new Date().toISOString().slice(0,10);
 const g={id,creatorId:members[0].id,name:label,kind:'Nhóm của bạn',messages:[],memberIds:members.map(m=>m.accountId||'guest:'+m.id),state,access:{groupId:id,leaderId:members[0].id,members,links:[],requests:[],audit:[]}};
 groups.push(g);
 switchGroup(id);
 return g;
}
function createGroupForm(){
 show(`<h2 class="sheet-title">Tạo nhóm</h2><form id="create-group-form"><label class="field">Tên nhóm<input name="groupName" required maxlength="80" placeholder="Ví dụ: Hội ăn trưa" autocomplete="off"></label><label class="field">Thành viên — mỗi dòng một người<textarea name="people" rows="5" required>Bạn\nHuy\nBình</textarea></label><p class="sub">Dòng đầu tiên là bạn.</p><label class="fund-choice"><input name="useFund" type="checkbox"><span><strong>Dùng quỹ chung</strong></span></label><p class="error" id="group-error" role="alert"></p></form>`,'<button class="secondary" type="button" data-action="close">Để sau</button><button class="primary" type="submit" form="create-group-form">Tạo nhóm</button>');
 $('#create-group-form').onsubmit=e=>{
  e.preventDefault();
  try{createGroup(e.target.elements.namedItem('groupName').value,e.target.elements.namedItem('people').value,e.target.elements.namedItem('useFund').checked===true);toast('Đã tạo nhóm.');}
  catch(error){$('#group-error').textContent=error.message;$('#group-error').scrollIntoView?.({block:'nearest'});}
 };
}
function switchGroup(id){
 const next=groups.find(g=>g.id===id);if(!next)return;
 groups.find(g=>g.id===activeGroupId).state=captureGroup();
 ({fundEnabled,names,bills,payments,deposits,refunded,pendingContributions,fundEvents,policy,proposal,period,closedPeriods,feedback,notifications,notificationEnabled,invitation,policyHistory,feedbackSequence}=next.state);
 activeGroupId=id;groupName=next.name;all=names.map((_,i)=>i);draft=null;receiptUrl=null;
 $('.group-picker strong').textContent=groupName;
 $('.group-picker small').textContent=names.length+' thành viên';
 close();go('home');
}
Object.assign(actions,{contacts:()=>go('contacts'),'contact-detail':b=>contactDetail(b.dataset.id),'contact-group':b=>{switchGroup(b.dataset.id);},groups:()=>go('groups'),'create-group':createGroupForm,'switch-group':b=>switchGroup(b.dataset.id)});

render();
