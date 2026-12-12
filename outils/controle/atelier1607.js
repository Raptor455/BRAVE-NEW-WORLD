// Contrôle du contrat des modèles, sans navigateur ni dépendance externe.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict');
function part(dir,n){
  const root=path.join(__dirname,'../../src',dir);
  return fs.readFileSync(path.join(root,fs.readdirSync(root).find(f=>f.startsWith(n+'-'))),'utf8');
}
const campaign=n=>part('campagne',n);
const T=part('bataille','002').split('\n};')[0]+'\n};';
const deploy=part('bataille','011').split('\n}\n')[0]+'\n}';
const rec=campaign('026').split('\n').find(l=>l.startsWith('function recPool('));
vm.runInNewContext([campaign('002'),campaign('003'),campaign('004'),campaign('092'),rec,T,deploy,`
const S={bnw:1607,designs:[],q:{},armies:[]},ME=()=>S.peo,units=[],CAMP={b:{p:[],e:[]}};
function mk(side,t){return {side,T:T[t],type:t}}
const covered=new Set();
for(const side of Object.keys(PS_ARMEE)){
  S.peo=side;
  assert.deepEqual(wsPool(),recPool(side,{}));
  for(const t of wsPool()){
    assert.ok(wsPS(t));
    covered.add(t);
    for(const train of ['levee','reg','vet']){
      const d=JSON.parse(JSON.stringify({...newDesign(t),id:S.designs.length+1,name:'Essai',train}));
      S.designs.push(d);
      const u={t,d:d.id},x=u3D(u),s=dStats(d);
      assert.equal(s.men,T[t].men);
      assert.equal(s.mor,T[t].morale+x.moraleDelta);
      assert.equal(uCost(u),s.cost);
      assert.equal(uKm(u),s.km);
      assert.ok(s.days>0&&s.cost>0);
      assert.equal(uName({t,ds:d.id,d:s.days}),d.name);
      if(train==='reg')assert.equal(s.cost,UT[t].cost);
      assert.ok(dollSVG(d,true).includes('<svg'));
      CAMP.b.p=[{t,x,men:s.men}];units.length=0;deployCamp();
      assert.equal(units[0].T.ranged,T[t].ranged);
      assert.equal(units[0].T.mix,T[t].mix);
      assert.equal(units[0].T.morale,s.mor);
      assert.equal(units[0].gear.cloth,d.cloth);
    }
  }
}
assert.equal(covered.size,13);
console.log('OK ·',covered.size,'types,',S.designs.length,'modèles, recrutement et déploiement');
`].join('\n'),{window:{},PLACE:{},setTimeout:()=>{},assert,console});
