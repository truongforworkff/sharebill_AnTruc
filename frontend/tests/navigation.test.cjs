const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const { randomUUID } = require('node:crypto');
const elements = new Map();
const document = {
  body: { dataset: {}, classList: { remove() {} } },
  addEventListener() {},
  querySelector(selector) {
    if (!elements.has(selector)) elements.set(selector, {
      textContent: '', innerHTML: '', style: {}, addEventListener() {},
      setAttribute() {}, showModal() {}, close() {}, focus() {},
    });
    return elements.get(selector);
  },
};
const context = vm.createContext({
  assert, document, crypto: { randomUUID }, Money: require('../money.js'),
  window: { scrollTo() {} }, setTimeout: () => 0, clearTimeout() {},
});
for (const file of ['flows.js', 'app.js', 'groups.js']) {
  vm.runInContext(fs.readFileSync(require.resolve('../' + file), 'utf8'), context);
}
vm.runInContext(`
  assert.equal(page,'groups');
  for(const [amount,expected] of [[0,'0Đ'],[200000,'200k'],[2100000,'2,1tr'],[1360000,'1,36tr'],[1001000,'1,001tr'],[200001,'200.001 ₫'],[1000001,'1.000.001 ₫'],[500,'500 ₫']])assert.equal(compactMoney(amount),expected);
  assert.ok(home().includes('Cần thu 2,1tr'));
  assert.ok(home().includes('<b>−200k</b>'));
  const guestRows=memberBalances(true,1);
  assert.ok(guestRows.includes('Cần trả 200k'));
  assert.ok(guestRows.includes('<b>+2,1tr</b>'));
  assert.ok(!guestRows.includes('Cần thu 2,1tr'));

  for(const g of groups){
    const st=g.state, rows=Money.directTransfers(st.bills,st.payments,st.names.length);
    assert.equal(rows.length,st.names.length-1);
    assert.ok(rows.every(t=>t.to===0&&t.from!==0&&t.amount>0));
    assert.equal(Money.personalDebts(st.bills,st.payments,st.names.length,0).owe,0);
  }
  assert.deepEqual(groups.map(g=>Money.personalDebts(g.state.bills,g.state.payments,g.state.names.length,0).receive),[2100000,750000,1360000]);
  assert.match($('#main').innerHTML,/Nhóm của bạn/);
  assert.doesNotMatch($('#main').innerHTML,/fund-card|group-tabs/);
  assert.equal($('.group-picker').hidden,true);
  const nav=$('#nav').innerHTML;
  assert.ok(nav.indexOf('data-action="groups"')<nav.indexOf('data-action="create-group"'));
  assert.ok(nav.indexOf('data-action="create-group"')<nav.indexOf('data-action="contacts"'));
  actions['create-group']();
  close();
  assert.equal(groups.length,3);
  actions['create-group']();
  const submit=(name,people)=>$('#create-group-form').onsubmit({preventDefault(){},target:{elements:{namedItem:key=>({value:key==='groupName'?name:people})}}});
  submit('','Bạn\\nHuy');
  assert.equal(groups.length,3);
  assert.match($('#group-error').textContent,/tên nhóm/);
  submit('Nhóm mới','Bạn');
  assert.equal(groups.length,3);
  submit('Nhóm mới','Bạn\\nHuy\\nHuy');
  assert.equal(groups.length,4);
  const created=groups[3];
  assert.equal(page,'home');
  assert.equal(groupName,'Nhóm mới');
  assert.equal(bills.length,0);
  assert.equal(fund().cash,0);
  assert.equal(fundEnabled,false);
  assert.doesNotMatch($('#main').innerHTML,/fund-card|data-action="fund"|>Công nợ</);
  assert.equal(created.access.leaderId,created.access.members[0].id);
  assert.equal(created.creatorId,created.access.members[0].id);
  assert.equal(defaultPayer(),0);
  assert.notEqual(created.memberIds[1],created.memberIds[2]);
  assert.match($('#main').innerHTML,/group-tabs/);
  bills.push({id:1,title:'Bữa đầu tiên',amount:300000,payer:0,ids:[0,1],source:'personal'});
  actions.groups();
  assert.match($('#main').innerHTML,/Nhóm mới/);
  assert.doesNotMatch($('#main').innerHTML,/fund-card/);
  switchGroup('office');
  assert.equal(names.length,6);
  switchGroup(created.id);
  assert.equal(bills.length,1);
  assert.equal(bills[0].amount,300000);
  assert.ok($('#main').innerHTML.includes('Thêm bill</button><section class="member-balances"'));
  assert.match(home(),/aria-label="Tiền cộng dồn từng người"/);
  assert.ok(home().includes('<span class="payable" title="150.000 ₫"><b>−150k'));
  payments.push({from:1,to:0,amount:50000,status:'pending'});
  assert.ok(home().includes('<span class="payable" title="150.000 ₫"><b>−150k'));
  payments[0].status='confirmed';
  assert.ok(home().includes('<span class="payable" title="100.000 ₫"><b>−100k'));
  assert.match(home(),/Thu từ Huy/);
  bills.push({id:2,title:'Huy ứng lại',amount:40000,payer:1,ids:[0],source:'personal'});
  assert.ok(home().includes('<span class="payable" title="60.000 ₫"><b>−60k'));
  assert.match(home(),/0Đ/);
  bills.push({id:3,title:'Người khác ứng',amount:1000,payer:2,ids:[0],source:'personal'});
  assert.ok(home().includes('<b>Cần trả 1k</b>'));
  assert.ok(home().includes('<b>Cần thu 60k</b>'));
  assert.ok(home().includes('<b>+1k</b>'));

  actions.debts();
  assert.match($('#sheet-content').innerHTML,/Thanh toán của bạn/);
  assert.equal(page,'home');
  const withFund=createGroup('Nhóm góp quỹ','Bạn\\nHuy',true);
  assert.equal(fundEnabled,true);
  assert.equal(fund().cash,0);
  assert.match($('#main').innerHTML,/fund-card/);
  assert.match($('#main').innerHTML,/data-action="fund"/);
  switchGroup(created.id);
  go('fund');
  assert.equal(page,'home');
  assert.doesNotMatch($('#main').innerHTML,/fund-card/);
  actions.contacts();
  assert.equal($('.group-picker').hidden,true);
  assert.match($('#nav').innerHTML,/create-group/);
`, context);
console.log('Passed: list-first home, centered create, cancel/validation, independent new ledger and duplicate guest names, group switching.');
