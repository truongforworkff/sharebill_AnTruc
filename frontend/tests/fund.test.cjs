const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const elements = new Map();
const document = {
  body: { dataset: {}, classList: { remove() {} } },
  addEventListener() {},
  querySelectorAll: () => [],
  querySelector(selector) {
    if (!elements.has(selector)) elements.set(selector, {
      files: [], textContent: '', style: {}, listeners: {}, addEventListener(type, listener) { this.listeners[type]=listener; },
      setAttribute() {}, showModal() {}, close() {}, focus() {},
    });
    return elements.get(selector);
  },
};
const context = vm.createContext({
  assert, document, elements, URL: { createObjectURL: () => 'blob:test-photo', revokeObjectURL() {} }, Money: require('../money.js'),
  setTimeout: () => 0, clearTimeout() {},
});
for (const file of ['flows.js', 'app.js', 'groups.js']) {
  vm.runInContext(fs.readFileSync(require.resolve('../' + file), 'utf8'), context);
}
vm.runInContext(`
  bills=[]; deposits=0; refunded=0;
  let customInputs=[],selectedIds=names.map((_,i)=>i);
  const form={
    querySelectorAll: selector => selector==='[data-share-id]'?customInputs:selectedIds.map(i=>({value:String(i)})),
    splitMode:{value:'equal'},
    elements:{namedItem:()=>({value:'Cả nhóm ăn tối'})},
    amount:{value:'300000'}, source:{value:'advance'}, payer:{value:'1'},
  };
  const submit=()=>reviewBill({preventDefault(){}, target:form});
  submit();
  assert.equal(draft.amount,300000);
  actions['save-bill']();
  assert.equal(fund().cash,0);
  assert.equal(fund().owed,300000);
  assert.equal(fund().available,-300000);
  assert.ok(balances().every(amount=>amount===0));
  const refundButton={dataset:{id:String(bills[0].id)}};
  actions['approve-refund'](refundButton);
  assert.equal(refunded,0);
  assert.equal(bills[0].refunded,undefined);
  form.source.value='fund'; submit();
  assert.equal(draft,null);
  assert.match(document.querySelector('#bill-error').textContent,/Quỹ khả dụng/);
  deposits=300000;
  actions['approve-refund'](refundButton);
  assert.equal(fund().cash,0);
  assert.equal(fund().owed,0);
  actions['approve-refund'](refundButton);
  assert.equal(refunded,300000);
  fundEnabled=false;draft=null;bills=[];payments=[];deposits=0;refunded=0;
  form.source={value:'',dataset:{}};
  elements.set('#bill-form',form);
  elements.set('#payer-field',{classList:{toggle(){}}});
  updateSplit();
  assert.equal(form.source.value,'personal');
  assert.equal($('#source-field').hidden,true);
  assert.doesNotMatch(form.source.innerHTML,/value="fund"|value="advance"/);
  submit();
  assert.equal(draft.source,'personal');
  actions['save-bill']();
  assert.equal(fund().owed,0);
  assert.equal(Money.personalDebts(bills,payments,names.length,0).owe,37500);
  form.source.value='advance';submit();
  assert.equal(draft,null);
  assert.match($('#bill-error').textContent,/chia tiền cá nhân/);

  bills=[];draft=null;selectedIds=[0,1,2];form.amount.value='135000';form.source.value='personal';form.payer.value='0';form.splitMode.value='manual';
  customInputs=[30000,45000,60000].map((n,i)=>({dataset:{shareId:String(i)},value:String(n)}));
  submit();
  assert.equal(draft.shares[1].amount,45000);
  actions['save-bill']();
  assert.equal(Money.personalDebts(bills,payments,names.length,1).owe,45000);
  billDetail(bills[0].id);
  assert.match($('#sheet-content').innerHTML,/Nhập tiền từng người/);
  assert.match($('#sheet-content').innerHTML,/60.000 ₫/);
  customInputs[2].value='50000';submit();
  assert.equal(draft,null);
  assert.equal(bills.length,1);
  assert.match($('#bill-error').textContent,/Tổng phần chia/);
  selectedIds=[0,1];form.amount.value='75000';submit();
  assert.equal(draft.shares.length,2);
  assert.equal(draft.shares[1].amount,45000);
  form.splitMode.value='equal';draft=null;submit();
  assert.equal(draft.shares,null);
  const active=groups.find(g=>g.id===activeGroupId);
  active.access={members:names.map((name,i)=>({id:active.id+':member:'+i,name}))};
  active.creatorId=active.access.members[1].id;
  form.addEventListener=()=>{};
  assert.equal(defaultPayer(),1);
  addBill();
  assert.match($('#sheet-actions').innerHTML,/form="bill-form"/);
  assert.equal($('#sheet-actions').hidden,false);
  assert.ok($('#sheet-content').innerHTML.includes('<option value="1" selected>Bình</option>'));
  form.payer.value='2';submit();
  assert.equal(draft.payer,2);
  const receipt=$('#receipt');
  receipt.files=[{type:'image/png',size:100}];
  receipt.listeners.change();
  assert.equal(receiptUrl,'blob:test-photo');
  assert.equal($('#receipt-preview').hidden,false);
  assert.equal($('#receipt-label').textContent,'Đổi ảnh');
  submit();
  assert.equal(draft.receipt,'blob:test-photo');
  addBill(draft);
  assert.match($('#sheet-content').innerHTML,/src="blob:test-photo"/);
  receipt.files=[{type:'text/plain',size:100}];
  receipt.listeners.change();
  assert.equal(receiptUrl,'blob:test-photo');
  assert.match($('#bill-error').textContent,/Chọn ảnh/);
  $('#remove-receipt').onclick();
  assert.equal(receiptUrl,null);
  assert.equal(receipt.value,'');
  assert.equal($('#receipt-preview').hidden,true);
  assert.equal($('#remove-receipt').hidden,true);
  show('<h2>Thông tin</h2>');
  assert.equal($('#sheet-actions').hidden,true);
  assert.equal($('#sheet-actions').innerHTML,'');



`, context);
console.log('Passed: personal advances with empty fund, direct cash guard, refund cash guard and duplicate protection.');
