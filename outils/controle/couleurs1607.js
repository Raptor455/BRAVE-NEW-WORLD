// Rejouer le décorateur d'envoi à la bataille, sans DOM ni sauvegarde.
const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const assert=require('node:assert/strict');
const dir=path.join(__dirname,'../../src/campagne');
const js=fs.readFileSync(path.join(dir,fs.readdirSync(dir).find(n=>n.startsWith('058-'))),'utf8');
const debut=js.indexOf('{const _diveM=dive;');
const fin='return _diveM.apply(this,arguments)}}';
assert.ok(debut>=0&&js.indexOf(fin,debut)>debut);
const S={bnw:1607,armies:[]};
const monde=vm.createContext({S,MONDE:true,FAC:{},PX:{},dive:p=>p.b,sideName:k=>k});
vm.runInContext(js.slice(debut,js.indexOf(fin,debut)+fin.length),monde);
for(const joueur of ['fra','esp','ang','hol','por']){
  for(const attMine of [true,false]){
    const autre=joueur==='esp'?'fra':'esp';
    S.armies=[{id:41,side:joueur},{id:99,side:autre}];
    S.cur={attMine,att:[attMine?41:99],def:[attMine?99:41]};
    const b=monde.dive({b:{}});
    assert.deepEqual(Array.from(b.pk),[joueur,autre]);
    assert.deepEqual(Array.from(b.pkx,o=>o.n),[joueur,autre])
  }
}
monde.MONDE=false;
S.cur=null;
assert.deepEqual(Array.from(monde.dive({b:{}}).pk),['car','rom']);
console.log('OK · Cinq puissances en attaque et en défense, scénario de compatibilité inchangé');
