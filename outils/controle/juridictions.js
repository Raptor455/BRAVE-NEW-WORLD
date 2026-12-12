// Contrôle indépendant du navigateur. Seuls les croquis européens doivent être disjoints.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const bloc=n=>fs.readFileSync(__dirname+'/../../src/campagne/'+n+'.part','utf8');
const zones=vm.runInNewContext(bloc('150-juridictions')+'\njuridictions1607()', {MONDE:false});
const villes=vm.runInNewContext(bloc('110-lieux-1607')+'\nLIEUX_1607');
const cote=([x,y],[X,Y],[u,v])=>(X-x)*(v-y)-(Y-y)*(u-x);
const segments=a=>a.poly.map((p,i)=>[p,a.poly[(i+1)%a.poly.length]]);
function dans(a,p){
  let ok=false;
  for(const [u,v] of segments(a)){
    if(Math.abs(cote(u,v,p))<1e-9&&(p[0]-u[0])*(p[0]-v[0])<=0&&(p[1]-u[1])*(p[1]-v[1])<=0)return false;
    if((u[1]>p[1])!==(v[1]>p[1])&&cote(u,v,p)*(v[1]-u[1])>0)ok=!ok;
  }
  return ok;
}
const erreurs=[];
assert.equal(zones.length,new Set(zones.map(a=>a.id)).size);
for(const a of zones){
  if(!dans(a,[a.x,a.y]))erreurs.push('centre '+a.id);
  if(a.lieu){
    const r=villes.find(r=>r[0]===a.lieu);
    if(!r||!dans(a,[r[2],r[3]]))erreurs.push('ville '+a.lieu);
  }
  for(const b of zones){
    if(a!==b&&a.poly.some(p=>dans(b,p)))erreurs.push('inclusion '+a.id+' dans '+b.id);
    if(a.id>b.id)continue;
    for(const [u,v] of segments(a))for(const [p,q] of segments(b))
      if(cote(u,v,p)*cote(u,v,q)<-1e-9&&cote(p,q,u)*cote(p,q,v)<-1e-9)erreurs.push('croisement '+a.id+' '+b.id+' '+u+' '+p);
  }
}
assert.deepEqual(erreurs,[]);
console.log('OK · '+zones.length+' zones, centres, villes et intersections');
