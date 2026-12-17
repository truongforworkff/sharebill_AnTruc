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
  assert.equal(created.access.leaderId,created.access.members[0].id);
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
  actions.contacts();
  assert.equal($('.group-picker').hidden,true);
  assert.match($('#nav').innerHTML,/create-group/);
`, context);
console.log('Passed: list-first home, centered create, cancel/validation, independent new ledger and duplicate guest names, group switching.');
