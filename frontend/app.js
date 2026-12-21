const $ = s => document.querySelector(s);
const esc = s => String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const fmt = n => new Intl.NumberFormat('vi-VN').format(n) + ' ₫';
const balanceMoney = n => new Intl.NumberFormat('vi-VN').format(n).replace('-', '−') + 'vnd';
let names = ['Bạn','Bình','An','Chi','Dũng','Hà','Linh','Huy'];
let groupName = 'Hội mình đi đâu?';
const colors = ['#dde8cd','#eddfcd','#dbe8ed','#eaddea','#e7e6ce','#eedccc','#dfe3ee','#e5dfd5'];
const paths = {home:'M3 10 12 3l9 7v10H15v-6H9v6H3Z',wallet:'M3 6h16v14H3V6Zm0 0V4h14v2m-2 6h6v5h-6Zm2 2h1',debt:'M4 7h15m-4-4 4 4-4 4M20 17H5m4-4-4 4 4 4',history:'M4 5v5h5M4 10a8 8 0 1 1 1 8m7-12v6l4 2',plus:'M12 5v14M5 12h14',food:'M5 3v7m3-7v7M3 3v5a3 3 0 0 0 6 0V3M6 11v10M18 21V3c-4 3-4 8 0 9',trip:'M3 7h18v13H3ZM8 7V4h8v3M7 7v13m10-13v13',arrow:'M5 12h14m-6-6 6 6-6 6',check:'m5 12 4 4L19 6',photo:'M4 4h16v16H4Zm0 11 5-5 5 6 3-3 3 3M16 8h.01',upload:'M12 16V3m-5 5 5-5 5 5M4 15v6h16v-6',users:'M16 21v-3a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v3m17 0v-3a4 4 0 0 0-3-4M13 3a4 4 0 0 1 0 8M12 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0',coffee:'M4 8h12v7a5 5 0 0 1-10 0V8m10 1h2a3 3 0 0 1 0 6h-2M7 3v2m4-2v2M3 21h16'};
const icon = n => `<svg aria-hidden="true" viewBox="0 0 24 24"><path d="${paths[n]||paths.wallet}"/></svg>`;
const avatar = i => `<span class="avatar" style="background:${colors[i%colors.length]}">${esc(names[i].slice(0,1))}</span>`;
let all = names.map((_,i)=>i);
let bills = [
 {id:1,title:'Lẩu tối thứ Bảy',amount:1400000,ids:[0,1,2,3,4,5,6],payer:0,source:'personal',date:'Hôm qua · 19:30',icon:'food'},
 {id:2,title:'Bữa sáng Chủ nhật',amount:1050000,ids:[0,2,3,4,5,6,7],payer:0,source:'personal',date:'Hôm nay · 08:00',icon:'food'}
];
let fundEnabled=true;
let payments=[], deposits=4000000, refunded=0, page='groups', pendingContributions=[], fundEvents=[];
let draft=null, receiptUrl=null, toastTimer;
// shortcut: dữ liệu chỉ nằm trong phiên xem thử; thêm lưu trữ và phân quyền khi triển khai ứng dụng thật.
const balances = () => Money.balances(bills,payments,names.length);
const fund = () => {const cash=deposits-bills.filter(b=>b.source==='fund').reduce((a,b)=>a+b.amount,0)-refunded; const owed=bills.filter(b=>b.source==='advance').reduce((a,b)=>a+b.amount,0)-refunded;return {cash,owed,available:cash-owed};};
function toast(message){$('#toast').textContent=message;$('#toast').style.display='block';clearTimeout(toastTimer);toastTimer=setTimeout(()=>$('#toast').style.display='none',3200);}
function show(html,footer=''){
 $('#sheet-content').innerHTML=html;
 $('#sheet-actions').innerHTML=footer;$('#sheet-actions').hidden=!footer;
 $('#sheet').setAttribute('data-form',String(Boolean(footer)));
 const heading=$('#sheet-content h2');
 if(heading){heading.id='sheet-heading';heading.tabIndex=-1;$('#sheet').setAttribute('aria-labelledby','sheet-heading');}
 if(!$('#sheet').open)$('#sheet').showModal();
 if(heading)heading.focus({preventScroll:true});
 $('#sheet-content').scrollTop=0;
}
function close(){ $('#sheet').close();document.body.classList.remove('guest-mode'); }
function go(next){page=next==='fund'&&!fundEnabled?'home':next;render();window.scrollTo({top:0,behavior:'smooth'});}
function fundCard(){const f=fund();return `<section class="fund-card"><div class="fund-heading"><div class="card-label">Quỹ khả dụng</div><button class="text-btn" data-action="contribute">+ Nộp quỹ</button></div><div class="money">${fmt(f.available).replace(' ₫',' <span>₫</span>')}</div>${f.owed?`<p class="sub">Cần hoàn ứng ${fmt(f.owed)}</p>`:''}</section>`;}
function billRow(b){return `<button class="transaction" data-action="bill" data-id="${b.id}"><span class="icon-tile">${icon(b.icon)}</span><span><strong>${esc(b.title)}</strong><small>${b.ids.length} người · ${b.source==='fund'?'Chi quỹ':esc(names[b.payer])+' trả trước'}${b.source==='advance'?' · '+(b.refunded?'Đã hoàn ứng':'Chờ hoàn ứng'):''}</small></span><span class="right"><strong>${fmt(b.amount)}</strong></span></button>`;}
function pendingRows(){return payments.filter(p=>p.status==='pending').map((p,i)=>`<div class="pending-card"><h3>Chờ ${esc(names[p.to])} xác nhận ${fmt(p.amount)}</h3><p>Khoản chuyển của ${esc(names[p.from])} chưa được trừ công nợ.</p><button class="secondary" data-action="verify-payment" data-id="${payments.indexOf(p)}">Xem xác nhận</button></div>`).join('');}
function memberBalances(readonly=false,viewer=0){
 const totals=Money.personalDebts(bills,payments,names.length,viewer);
 return `<section class="member-balances" aria-label="Tiền cộng dồn từng người">${names.map((name,i)=>{
  const own=i===viewer;
  const owed=totals.owed.filter(t=>own||t.to===i),receivable=totals.receivable.filter(t=>own||t.from===i);
  const owe=owed.reduce((sum,t)=>sum+t.amount,0),receive=receivable.reduce((sum,t)=>sum+t.amount,0);
  const description=own?'Bạn':name;
  const summary=description+(owe?', bạn cần trả '+fmt(owe)+(own?'':' cho '+name):'')+(receive?', '+(own?'bạn cần thu':name+' cần trả bạn')+' '+fmt(receive):'')+(!owe&&!receive?', 0 đồng':'');
  return `<details class="member-balance"><summary aria-label="${esc(summary)}"><span class="member-balance-name">${avatar(i)}<strong>${esc(name)}</strong></span><span class="member-amounts${own?' own':''}">${owe?`<span class="payable">${own?'<small class="balance-label">Cần trả</small>':''}<b>${balanceMoney(-owe)}</b></span>`:''}${receive?`<span class="receivable">${own?'<small class="balance-label">Cần thu</small>':''}<b>${balanceMoney(receive)}</b></span>`:''}${!owe&&!receive?'<b class="zero-balance">0Đ</b>':''}</span><span class="balance-chevron" aria-hidden="true">›</span></summary><div class="member-balance-detail">${owed.map(x=>`<div class="row"><span>Trả cho ${esc(names[x.to])}</span><strong class="payable">${balanceMoney(-x.amount)}</strong></div>`).join('')}${receivable.map(x=>`<div class="row"><span>Thu từ ${esc(names[x.from])}</span><strong class="receivable">${balanceMoney(x.amount)}</strong></div>`).join('')}${!owe&&!receive?`<p class="sub">${own?'Không còn khoản phải trả hay cần thu.':'Không còn công nợ với bạn.'}</p>`:''}${!readonly&&own?'<button class="text-btn" data-action="debts">Thanh toán của bạn →</button>':''}</div></details>`;
 }).join('')}</section>`;
}
function home(){return `${memberBalances()}${fundEnabled?fundCard():''}${pendingRows()}${periodBanner()}<div class="heading"><h3>Khoản chi gần đây</h3><button class="text-btn" data-action="activity">Xem tất cả →</button></div>${bills.slice(0,3).map(billRow).join('')}<div class="home-end"><div class="people-strip">${all.slice(0,4).map(avatar).join('')}<small>${names.length>4?'+'+(names.length-4)+' người bạn':names.length+' thành viên'}</small></div><button class="text-btn" data-action="members">Cả nhóm →</button></div>`;}

function fundEventRows(){return fundEvents.map(e=>`<div class="transaction"><span class="icon-tile">${icon('wallet')}</span><span><strong>${esc(e.title)}</strong><small>Đã xác nhận · Vừa xong</small></span><strong class="right">${e.amount>0?'+':'−'} ${fmt(Math.abs(e.amount))}</strong></div>`).join('');}
function fundPage(){const f=fund();return `<div class="page-title"><h2>Quỹ chung</h2></div><div style="height:14px"></div>${fundCard()}<div class="detail-list"><div class="row"><span>Tiền đang có trong quỹ</span><strong>${fmt(f.cash)}</strong></div><div class="row"><span>Cần hoàn tiền ứng</span><strong class="orange">${f.owed?"− ":""}${fmt(f.owed)}</strong></div></div><div class="note">${icon('users')} Dùng quỹ khi đủ <strong>${names.length} thành viên</strong>.</div>${bills.filter(b=>b.source==='advance'&&!b.refunded).map(b=>`<div class="pending-card"><h3>Hoàn tiền ứng cho ${esc(names[b.payer])}</h3><p>${esc(b.title)} · ${fmt(b.amount)}. Quỹ cần hoàn khoản này cho người ứng. Chỉ hoàn khi quỹ thực có đủ tiền.</p><button class="secondary" data-action="refund" data-id="${b.id}">Xem khoản cần hoàn</button></div>`).join('')}${pendingContributions.map((p,i)=>`<div class="pending-card"><h3>Bạn nộp ${fmt(p.amount)} · Chờ xác nhận</h3><p>Quỹ sẽ tăng sau khi thủ quỹ xác nhận nhận tiền.</p><button class="secondary" data-action="verify-contribution" data-id="${i}">Xem xác nhận</button></div>`).join('')}<div class="heading"><h3>Thu chi</h3></div>${fundEventRows()}${bills.filter(b=>b.source!=='personal').map(billRow).join('')}`;}
function debtPeople(rows,owing){return `<h3 class="spaced">${owing?'Bạn đang nợ ai':'Ai đang nợ bạn'}</h3>${rows.map(t=>`<div class="transaction">${avatar(owing?t.to:t.from)}<span><strong>${esc(names[owing?t.to:t.from])}</strong></span><strong class="right ${owing?'orange':''}">${fmt(t.amount)}</strong></div>`).join('')||`<div class="empty">${owing?'Bạn không nợ ai.':'Không ai đang nợ bạn.'}</div>`}`;}
function debtPage(){const ts=currentTransfers(), totals=Money.personalDebts(bills,payments,names.length,0);return `<h2 class="sheet-title">Thanh toán của bạn</h2><p class="sheet-sub">${esc(groupName)}</p><div class="summary"><div class="stat"><span class="label">Tổng nợ</span><strong class="orange">${fmt(totals.owe)}</strong></div><div class="stat"><span class="label">Tổng cần thu</span><strong>${fmt(totals.receive)}</strong></div></div>${debtPeople(totals.owed,true)}${debtPeople(totals.receivable,false)}<button class="secondary" data-action="explain">Vì sao có số tiền này? →</button>${pendingRows()}<p class="section-eyebrow">${policy.netting?'ĐỀ XUẤT SAU BÙ TRỪ':'THANH TOÁN THEO NGƯỜI NHẬN GỐC'}</p>${ts.filter(t=>t.from===0||t.to===0).map(t=>`<button class="transaction" data-action="transfer" data-to="${t.to}" data-from="${t.from}" data-amount="${t.amount}">${avatar(t.from===0?t.to:t.from)}<span><strong>${t.from===0?'Bạn → '+esc(names[t.to]):esc(names[t.from])+' → Bạn'}</strong><small>${t.from===0?'Cần trả':'Cần thu'}</small></span><span class="right"><strong>${fmt(t.amount)}</strong></span></button>`).join('')||'<div class="empty">Mọi khoản của bạn đã cân bằng ✨</div>'}<div class="note">${policy.netting?'Đề xuất bù trừ toàn nhóm có thể khác hai tổng trên. ':''}Chuyển tiền chỉ được trừ sau khi người nhận xác nhận.</div>`;}

function activity(){return `<div class="page-title"><h2>Hoạt động</h2></div>${openFeedback().length?`<button class="period-banner" data-action="open-blockers"><span><strong>${openFeedback().length} phản hồi cần xử lý</strong><small>Xem trước khi chốt kỳ</small></span><span>→</span></button>`:''}${pendingRows()}${fundEventRows()}${payments.filter(p=>p.status==='confirmed').map(p=>`<div class="transaction"><span class="icon-tile">${icon('check')}</span><span><strong>${esc(names[p.from])} đã trả ${esc(names[p.to])}</strong><small>Đã xác nhận · Vừa xong</small></span><strong class="right">${fmt(p.amount)}</strong></div>`).join('')}${bills.map(billRow).join('')}`;}
function render(){
 const inGroup=!['groups','contacts','chat'].includes(page);
 $('#nav').hidden=page==='chat';
 document.body.dataset.view=page;
 document.querySelector('.group-picker').hidden=!inGroup;
 const tabs=[['chat','Chat'],['home','Tổng quan'],...(fundEnabled?[['fund','Quỹ']]:[]),['activity','Hoạt động']];
 const localTabs=inGroup?`<div class="group-tabs" role="group" aria-label="Nội dung nhóm">${tabs.map(([id,label])=>`<button data-action="${id}" aria-pressed="${page===id}" class="${page===id?'selected':''}">${label}</button>`).join('')}</div><button class="primary group-add-bill" data-action="add">${icon('plus')} Thêm bill</button>`:'';
 $('#main').innerHTML=localTabs+({chat:()=>chatPage(),groups:()=>groupsPage(),home,fund:fundPage,activity,contacts:()=>contactsPage()}[page])();
 $('#nav').innerHTML=`<button data-action="groups" class="${page==='groups'?'active':''}" ${page==='groups'?'aria-current="page"':''}><span class="nav-icon">${icon('users')}</span>Nhóm</button><button data-action="create-group" class="create-group"><span class="nav-icon">${icon('plus')}</span>Tạo nhóm</button><button data-action="contacts" class="${page==='contacts'?'active':''}" ${page==='contacts'?'aria-current="page"':''}><span class="nav-icon">${icon('debt')}</span>Với từng người</button>`;
 if(page==='chat')mountChat();
}
function members(){show(`<h2 class="sheet-title">${esc(groupName)}</h2><p class="sheet-sub">${names.length} người bạn · Cùng ăn, cùng chơi, cùng rõ</p><div class="action-row"><button class="secondary" data-action="rules">Quy ước nhóm</button><button class="primary" data-action="invite">Mời qua link</button></div>${names.map((n,i)=>`<div class="transaction">${avatar(i)}<span><strong>${n}</strong><small>${i===2?'Thủ quỹ':i===1?'Trưởng nhóm':'Thành viên'}</small></span><span class="right badge">Đang tham gia</span></div>`).join('')}<div class="note">Tên và vai trò là dữ liệu minh họa cho bản thiết kế.</div>`);}
function addBill(data=null){
 const payer=data?.payer??defaultPayer();
 draft=null;
 if(receiptUrl&&!data){URL.revokeObjectURL(receiptUrl);receiptUrl=null;}
 show(`<h2 class="sheet-title">Thêm bill</h2><p class="sheet-sub">${esc(groupName)}</p><form id="bill-form">
 <div class="bill-amount"><span>VND</span><input class="amount" name="amount" type="number" inputmode="numeric" aria-label="Tổng tiền bill (VND)" min="1" max="100000000" step="1" placeholder="0" required></div>
 <div class="bill-basics">
 <input name="title" aria-label="Tên khoản chi" placeholder="Ăn gì, chơi ở đâu?" maxlength="70" required>
 </div>
 <div class="bill-photo-row"><label class="upload"><span class="photo-symbol" aria-hidden="true">${icon('photo')}${icon('plus')}</span><span id="receipt-label">${receiptUrl?'Đổi ảnh':'Thêm ảnh'}</span><input id="receipt" type="file" accept="image/*" aria-label="Chọn ảnh hóa đơn"></label><button type="button" id="remove-receipt" aria-label="Bỏ ảnh hóa đơn" ${receiptUrl?'':'hidden'}>×</button></div>
 <div id="receipt-preview" ${receiptUrl?'':'hidden'}>${receiptUrl?`<img src="${receiptUrl}" alt="Ảnh hóa đơn đã chọn">`:''}</div>
 <div class="bill-split-mode" role="radiogroup" aria-label="Cách chia"><label><input type="radio" name="splitMode" value="equal" checked><span>Chia đều</span></label><label><input type="radio" name="splitMode" value="manual"><span>Tự nhập</span></label></div>
 <div class="heading"><h3>Chia cho</h3><button type="button" class="text-btn" data-action="select-all">Tất cả</button></div>
 <div class="member-grid">${names.map((n,i)=>`<label class="member-choice"><input type="checkbox" name="member" value="${i}" aria-label="${esc(n)}" ${i<5?'checked':''}><span>${esc(n)}</span></label>`).join('')}</div>
 <div id="manual-shares" hidden>${names.map((n,i)=>`<label class="manual-share-row" id="share-row-${i}"><span>${esc(n)}</span><input data-share-id="${i}" name="share-${i}" aria-label="Phần tiền ${esc(n)} (người ${i+1})" type="number" inputmode="numeric" min="0" max="100000000" step="1" placeholder="0" required disabled><small>₫</small></label>`).join('')}</div>
 <div id="split-hint" class="split-preview" aria-live="polite"></div>
 <div class="bill-payment"><label class="field" id="source-field"><span>Nguồn tiền</span><select name="source"><option value="personal">Cá nhân trả trước</option></select></label>
 <label class="field" id="payer-field"><span>Người trả</span><select name="payer">${names.map((n,i)=>`<option value="${i}"${i===payer?' selected':''}>${esc(n)}</option>`).join('')}</select></label></div>
 <p id="fund-hint" class="note"></p><p id="bill-error" class="error" role="alert"></p>
 </form>`,'<button class="primary" type="submit" form="bill-form">Tiếp tục</button>');
 $('#receipt').addEventListener('change',()=>{
  const file=$('#receipt').files[0];
  if(!file)return;
  if(!file.type.startsWith('image/')||file.size>10*1024*1024){$('#receipt').value='';$('#bill-error').textContent='Chọn ảnh hóa đơn dưới 10 MB.';return;}
  if(receiptUrl)URL.revokeObjectURL(receiptUrl);
  receiptUrl=URL.createObjectURL(file);
  renderReceiptPreview();
 });
 $('#remove-receipt').onclick=()=>{
  if(receiptUrl)URL.revokeObjectURL(receiptUrl);
  receiptUrl=null;$('#receipt').value='';renderReceiptPreview();
 };
 const form=$('#bill-form');
 form.addEventListener('input',e=>{if(e.target.id!=='receipt')updateSplit();});form.addEventListener('change',e=>{if(e.target.id!=='receipt')updateSplit();});form.addEventListener('submit',reviewBill);
 if(data){
  form.elements.namedItem('title').value=data.title;form.amount.value=data.amount;
  form.querySelectorAll('[name=member]').forEach(b=>b.checked=data.ids.includes(+b.value));form.payer.value=data.payer;
  form.splitMode.value=data.shares?'manual':'equal';
  (data.shares||[]).forEach(s=>form.elements.namedItem('share-'+s.id).value=s.amount);
 }
 updateSplit();if(data){form.source.value=data.source;updateSplit();}
}
function renderReceiptPreview(){
 $('#receipt-preview').hidden=!receiptUrl;
 $('#receipt-preview').innerHTML=receiptUrl?`<img src="${receiptUrl}" alt="Ảnh hóa đơn đã chọn">`:'';
 $('#receipt-label').textContent=receiptUrl?'Đổi ảnh':'Thêm ảnh';
 $('#remove-receipt').hidden=!receiptUrl;
 $('#bill-error').textContent='';
}
function formShares(form,ids){
 return form.splitMode.value==='manual'?[...form.querySelectorAll('[data-share-id]')].filter(input=>ids.includes(+input.dataset.shareId)).map(input=>({id:+input.dataset.shareId,amount:input.value.trim()===''?NaN:Number(input.value)})):null;
}
function updateSplit(){
 const f=$('#bill-form'),ids=[...f.querySelectorAll('[name=member]:checked')].map(x=>+x.value),amount=Number(f.amount.value),full=fundEnabled&&ids.length===names.length,manual=f.splitMode.value==='manual';
 const old=f.source.value,opts=full?'<option value="fund">Chi trực tiếp từ quỹ</option><option value="advance">Cá nhân ứng cho quỹ</option>':'<option value="personal">Cá nhân trả trước</option>';
 if(f.source.dataset.full!==String(full)){f.source.innerHTML=opts;f.source.dataset.full=String(full);f.source.value=full?'fund':'personal';}else f.source.value=old;
 $('#source-field').hidden=!full;
 $('#payer-field').classList.toggle('hidden',f.source.value==='fund');
 $('#manual-shares').hidden=!manual;
 f.querySelectorAll('[data-share-id]').forEach(input=>{const selected=ids.includes(+input.dataset.shareId);input.disabled=!manual||!selected;$('#share-row-'+input.dataset.shareId).hidden=!selected;});
 if(manual){
  const rows=formShares(f,ids),entered=rows.reduce((sum,s)=>sum+(Number.isFinite(s.amount)?s.amount:0),0),difference=amount-entered;
  $('#split-hint').innerHTML=`<span>Đã nhập <strong>${fmt(entered)}</strong> / ${fmt(amount)}</span><strong>${difference>0?'Còn thiếu '+fmt(difference):difference<0?'Vượt '+fmt(-difference):'Khớp tổng bill'}</strong>`;
 }else{
  $('#split-hint').innerHTML=`<span>${ids.length} người</span><strong>${ids.length&&amount>0?fmt(Math.floor(amount/ids.length)):'—'} <small>/ người</small></strong>`;
 }
 $('#fund-hint').hidden=!full;
 $('#fund-hint').textContent=full?(f.source.value==='advance'?'Quỹ hoàn cho người trả trước; không ghi nợ cá nhân.':'Không ghi nợ cá nhân · Quỹ khả dụng '+fmt(fund().available)+'.'):`Người nhận: ${names[+f.payer.value]}.`;
 $('#bill-error').textContent='';
}
function reviewBill(e){
 e.preventDefault();const f=e.target,ids=[...f.querySelectorAll('[name=member]:checked')].map(x=>+x.value),amount=Number(f.amount.value);
 try{
  const shares=formShares(f,ids),parts=Money.split(amount,ids,shares);
  if(f.source.value!=='personal'&&(!fundEnabled||ids.length!==names.length))throw Error('Khoản này phải chia tiền cá nhân.');
  if(!f.elements.namedItem('title').value.trim())throw Error('Bạn hãy đặt tên khoản chi.');
  if(amount>100000000)throw Error('Bản mẫu hỗ trợ khoản chi tối đa 100 triệu đồng.');
  if(f.source.value==='fund'&&amount>fund().available)throw Error('Quỹ khả dụng chưa đủ. Hãy nộp thêm quỹ trước khi ghi nhận khoản này.');
  const file=$('#receipt').files[0];
  if(file&&(!file.type.startsWith('image/')||file.size>10*1024*1024))throw Error('Chọn ảnh hóa đơn dưới 10 MB.');
  if(file&&!receiptUrl)receiptUrl=URL.createObjectURL(file);
  draft={id:Date.now(),title:f.elements.namedItem('title').value.trim(),amount,ids,shares,payer:+f.payer.value,source:f.source.value,period:period.number,date:'Kỳ '+period.number+' · Vừa xong',icon:'food',receipt:receiptUrl};
  show(`<h2 class="sheet-title">Kiểm tra phần chia</h2><p class="sheet-sub">${esc(draft.title)} · ${ids.length} người · ${shares?'Nhập tiền từng người':'Chia đều'}</p><div class="hero-number"><small>Tổng hóa đơn</small><div class="money">${fmt(amount)}</div></div><div class="note">${draft.source==='fund'?'Chi từ quỹ chung. Không tạo công nợ cá nhân.':draft.source==='advance'?esc(names[draft.payer])+' ứng trước. Quỹ ghi nhận khoản cần hoàn; tiền quỹ chưa bị trừ.':esc(names[draft.payer])+' trả trước. Các phần dưới đây được cộng vào số dư nhóm.'}</div><div class="detail-list">${parts.map(s=>`<div class="row"><span>${esc(names[s.id])}</span><strong>${fmt(s.amount)}</strong></div>`).join('')}</div>${!shares&&amount%ids.length?'<p class="sub">Phần lẻ 1 ₫ được chia lần lượt theo thứ tự thành viên.</p>':''}${receiptUrl?`<img class="receipt-image" src="${receiptUrl}" alt="Ảnh hóa đơn đã chọn">`:''}`,'<button class="secondary" data-action="edit-draft">Sửa lại</button><button class="primary" data-action="save-bill">Thêm bill</button>');
 }catch(err){$('#bill-error').textContent=err.message;$('#bill-error').scrollIntoView?.({block:'nearest'});}
}

function billDetail(id){const b=bills.find(b=>b.id===id);show(`<h2 class="sheet-title">${esc(b.title)}</h2><p class="sheet-sub">${b.date} · ${b.ids.length} thành viên tham gia · ${b.shares?'Nhập tiền từng người':'Chia đều'}</p><div class="hero-number"><small>Tổng hóa đơn</small><div class="money">${fmt(b.amount)}</div></div><div class="note">${b.source==='fund'?'Đã chi từ quỹ chung':b.source==='advance'?names[b.payer]+' ứng trước cho quỹ':names[b.payer]+' trả trước'}</div><div class="detail-list">${Money.split(b.amount,b.ids,b.shares).map(s=>`<div class="row"><span>${esc(names[s.id])}</span><strong>${fmt(s.amount)}</strong></div>`).join('')}</div>${b.receipt?`<img class="receipt-image" src="${b.receipt}" alt="Hóa đơn của khoản chi">`:'<div class="receipt-placeholder">Bill minh họa · Chưa có ảnh đính kèm</div>'}${feedbackPanel(b.id)}`);}
function contribute(){if(!fundEnabled)return;show(`<h2 class="sheet-title">Nộp quỹ</h2><form id="contribute-form"><label class="field">Số tiền nộp quỹ (₫)<input name="amount" class="amount" type="number" inputmode="numeric" min="1" max="100000000" step="1" value="500000" required></label><div class="bank-card"><div class="bank-logo">TÀI KHOẢN MINH HỌA</div><strong>DEMO • QUỸ NHÓM</strong><small>Thủ quỹ: ${esc(names[2])} · Chưa liên kết ngân hàng</small></div><div class="note">Chưa chuyển tiền thật. Quỹ tăng khi thủ quỹ xác nhận.</div></form>`,'<button class="primary" type="submit" form="contribute-form">Gửi yêu cầu nộp quỹ</button>');$('#contribute-form').onsubmit=e=>{e.preventDefault();const amount=Number(e.target.amount.value);if(!Number.isSafeInteger(amount)||amount<=0||amount>100000000)return;pendingContributions.push({amount});close();go('fund');toast('Đã tạo yêu cầu mẫu, chờ thủ quỹ xác nhận.');};}
function transfer(from,to,amount){if(from!==0){show(`<h2 class="sheet-title">Khoản bạn được nhận</h2><p class="sheet-sub">${esc(names[from])} → Bạn</p><div class="money">${fmt(amount)}</div><div class="note">Người trả gửi xác nhận sau khi chuyển tiền. Bạn kiểm tra tài khoản trước khi xác nhận đã nhận.</div>`);return;}const pending=payments.some(p=>p.from===from&&p.to===to&&p.status==='pending');show(`<h2 class="sheet-title">Thanh toán cho ${esc(names[to])}</h2><form id="payment-form"><label class="field">Số tiền thanh toán (₫)<input class="amount" name="amount" type="number" inputmode="numeric" min="1" max="${amount}" step="1" value="${amount}" required></label><p class="sub">Tối đa ${fmt(amount)}</p><div class="bank-card"><div class="bank-logo">THÔNG TIN NHẬN TIỀN</div><strong>${names[to].toUpperCase()} · DEMO</strong><small>Chưa liên kết tài khoản ngân hàng</small><div class="row"><span>Nội dung</span><strong>CHUNG TRA ${names[to].toUpperCase()}</strong></div><button type="button" class="secondary" data-action="copy" data-copy="CHUNG TRA ${names[to].toUpperCase()}">Sao chép nội dung</button></div><label class="upload">${icon('photo')}<span>Thêm ảnh chuyển khoản</span><input name="proof" type="file" accept="image/*" aria-label="Ảnh chuyển khoản"></label><div class="note">Không chuyển tiền thật. Công nợ giảm khi người nhận xác nhận.</div><p class="error" id="payment-error"></p></form>`,`<button class="primary" type="submit" form="payment-form" ${pending?'disabled':''}>${pending?'Đang chờ xác nhận':'Báo đã chuyển tiền'}</button>`);$('#payment-form').proof.onchange=e=>{e.target.parentElement.querySelector('span').textContent=e.target.files[0]?.name||'Thêm ảnh chuyển khoản';};$('#payment-form').onsubmit=e=>{e.preventDefault();const n=Number(e.target.amount.value), file=e.target.proof.files[0];if(!Number.isSafeInteger(n)||n<=0||n>amount)return;if(file&&(!file.type.startsWith('image/')||file.size>10*1024*1024)){$('#payment-error').textContent='Chọn ảnh dưới 10 MB.';return;}payments.push({from,to,amount:n,status:'pending',proof:file?URL.createObjectURL(file):null});close();go('home');toast('Đã gửi yêu cầu mẫu. Công nợ chưa thay đổi.');};}
function verifyPayment(i){const p=payments[i];show(`<h2 class="sheet-title">Xác nhận nhận tiền</h2><p class="sheet-sub">Xem thử vai trò của ${esc(names[p.to])}</p><div class="money">${fmt(p.amount)}</div><div class="detail-list"><div class="row"><span>Người gửi</span><strong>${esc(names[p.from])}</strong></div><div class="row"><span>Người nhận</span><strong>${esc(names[p.to])}</strong></div></div>${p.proof?`<img class="receipt-image" src="${p.proof}" alt="Minh chứng chuyển khoản">`:'<div class="receipt-placeholder">Chưa có ảnh minh chứng</div>'}<div class="note">Chỉ xác nhận khi đã kiểm tra tiền vào tài khoản. Trong bản mẫu, thao tác này mô phỏng bước người nhận duyệt.</div><button class="primary" data-action="approve-payment" data-id="${i}">Mô phỏng: đã nhận đủ tiền</button><button class="secondary" style="margin-top:10px" data-action="reject-payment" data-id="${i}">Mô phỏng: chưa nhận được</button>`);}
function verifyContribution(i){show(`<h2 class="sheet-title">Xác nhận nộp quỹ</h2><p class="sheet-sub">Xem thử vai trò thủ quỹ An</p><div class="money">${fmt(pendingContributions[i].amount)}</div><div class="note">Xác nhận sau khi tiền vào tài khoản quỹ. Thao tác thử sẽ tăng số dư quỹ trong phiên này.</div><button class="primary" data-action="approve-contribution" data-id="${i}">Mô phỏng: quỹ đã nhận tiền</button>`);}
const actions={home:()=>go('home'),fund:()=>go('fund'),debts:()=>show(debtPage()),activity:()=>go('activity'),members,add:()=>addBill(),'edit-draft':()=>addBill(draft),contribute,bill:b=>billDetail(+b.dataset.id),'select-all':()=>{const boxes=[...$('#bill-form').querySelectorAll('[name=member]')];const checked=boxes.every(b=>b.checked);boxes.forEach(b=>b.checked=!checked);updateSplit();},'save-bill':()=>{if(!draft)return;bills.unshift(draft);draft=null;receiptUrl=null;close();render();toast('Đã thêm bill và cập nhật phần chia.');},transfer:b=>transfer(+b.dataset.from,+b.dataset.to,+b.dataset.amount),'verify-payment':b=>verifyPayment(+b.dataset.id),'approve-payment':b=>{const p=payments[+b.dataset.id];if(p.status!=='pending')return;const live=currentTransfers().find(t=>t.from===p.from&&t.to===p.to);if(!live||p.amount>live.amount){toast('Số dư đã thay đổi. Hãy từ chối và lập yêu cầu mới.');return;}p.status='confirmed';p.confirmedPeriod=period.number;close();render();toast('Đã xác nhận mẫu. Công nợ được cập nhật.');},'reject-payment':b=>{payments[+b.dataset.id].status='rejected';close();render();toast('Đã từ chối yêu cầu mẫu. Công nợ giữ nguyên.');},'verify-contribution':b=>verifyContribution(+b.dataset.id),'approve-contribution':b=>{const i=+b.dataset.id;deposits+=pendingContributions[i].amount;fundEvents.unshift({title:'Bạn đã nộp quỹ',amount:pendingContributions[i].amount});pendingContributions.splice(i,1);close();render();toast('Quỹ đã được cập nhật trong bản mẫu.');},refund:button=>{const b=bills.find(b=>b.id===+button.dataset.id);show(`<h2 class="sheet-title">Hoàn tiền ứng</h2><p class="sheet-sub">Quỹ → ${esc(names[b.payer])} · ${esc(b.title)}</p><div class="money">${fmt(b.amount)}</div><div class="note">Thao tác mẫu mô phỏng người ứng đã nhận tiền hoàn từ quỹ. Tiền trong quỹ và khoản cần hoàn giảm tương ứng.</div><button class="primary" data-action="approve-refund" data-id="${b.id}">Mô phỏng: đã nhận tiền hoàn</button>`);},'approve-refund':button=>{const b=bills.find(b=>b.id===+button.dataset.id);if(!b.refunded){if(b.amount>fund().cash){toast('Tiền quỹ thực có chưa đủ để hoàn khoản ứng này.');return;}refunded+=b.amount;b.refunded=true;fundEvents.unshift({title:'Quỹ hoàn ứng cho '+names[b.payer],amount:-b.amount});}close();render();toast('Đã ghi nhận hoàn ứng trong bản mẫu.');},copy:async b=>{try{await navigator.clipboard.writeText(b.dataset.copy);toast('Đã sao chép nội dung.');}catch{toast('Bạn có thể chọn và sao chép nội dung trên thẻ.');}},profile:()=>show(`<h2 class="sheet-title">Chào bạn 👋</h2><p class="sheet-sub">Bạn đang khám phá Chung — bản thiết kế Share Bill.</p><div class="note">Một tài khoản tham gia nhiều nhóm. Bạn đang xem ${esc(groupName)} với ${names.length} thành viên. Mọi thao tác chỉ diễn ra trong phiên xem thử; không gửi ảnh lên máy chủ, không chuyển tiền thật. Tải lại trang sẽ đặt lại bản mẫu.</div><button class="primary" data-action="close">Tiếp tục khám phá</button>`),close};
Object.assign(actions,flowActions);
document.addEventListener('click',e=>{const b=e.target.closest('[data-action]');if(b&&actions[b.dataset.action])actions[b.dataset.action](b);if(e.target.closest('.brand')){e.preventDefault();go('groups');}});
$('.close').onclick=close;
$('#sheet').addEventListener('click',e=>{if(e.target===$('#sheet')){const r=e.target.getBoundingClientRect();if(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom)close();}});
// groups.js renders once group data is initialized.

$('#sheet').addEventListener('close',()=>document.body.classList.remove('guest-mode'));
