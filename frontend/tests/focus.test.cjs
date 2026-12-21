const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const handlers={},dataset={};
vm.runInNewContext(fs.readFileSync(require.resolve('../focus.js'),'utf8'),{
 document:{documentElement:{dataset},addEventListener:(name,fn)=>handlers[name]=fn}
});
assert.equal(dataset.focus,undefined);
for(const pointerType of ['touch','mouse','pen']){
 handlers.pointerdown({pointerType});
 assert.equal(dataset.focus,'pointer');
 handlers.keydown({key:'2'});
 assert.equal(dataset.focus,'pointer','typing must not restore a tap outline');
 handlers.keydown({key:'Tab'});
 assert.equal(dataset.focus,undefined,'Tab must restore keyboard focus');
 handlers.pointerdown({pointerType});
 handlers.keydown({key:'ArrowRight'});
 assert.equal(dataset.focus,undefined,'radio/segment arrows must show focus');
}
handlers.pointerdown({});
handlers.keydown({key:'Tab',ctrlKey:true});
assert.equal(dataset.focus,'pointer','browser shortcuts do not change page focus');
handlers.keydown({key:'Tab',shiftKey:true});
assert.equal(dataset.focus,undefined);
console.log('Pointer and keyboard focus tests passed');
