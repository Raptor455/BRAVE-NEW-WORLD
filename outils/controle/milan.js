// Lot 1. Aucun changement de la campagne normale. Le profil Playwright est jetable.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
module.exports = async function milan(p, dir) {
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo=esp]');
  // Même tirage pour la création du scénario seulement. Rétablir Math.random même en cas d’erreur.
  await p.ev(`(()=>{
    const original=Math.random;
    let seed=16070301;
    Math.random=()=>((seed=(Math.imul(1664525,seed)+1013904223)>>>0)/4294967296);
    try { $('stGo').click(); } finally { Math.random=original; }
  })()`);
  await p.click('#mGo');
  const report = await p.ev(`(()=>{
    const n=N.find(n=>n.id==='milan'), g=S.armies.find(a=>a.g&&a.at===n.i);
    const roads=ADJ[n.i].map(k=>{const e=EDGES[k];return N[e.a===n.i?e.b:e.a].id});
    const water=RIV.map((r,i)=>({name:RIVN[i],km:r.reduce((d,[x,y])=>Math.min(d,Math.hypot(x-n.x,y-n.y)),Infinity)}))
      .sort((a,b)=>a.km-b.km)[0];
    const clicks=[.58,1.1,3].map(z=>{
      centerOn(n.x,n.y,z);
      const s=toScreen(n.x,n.y),[x,y]=toWorld(...s);
      return {zoom:view.s,id:pickTown(...s)?.id,error:Math.hypot(x-n.x,y-n.y),north:toScreen(...prj(9.19,45.6))[1]<s[1]};
    });
    // Des points de test, sans prétendre reconstituer les voies de 1607.
    const paths=[[9.02,45.46],[9.36,45.46]].map(([lon,lat])=>{
      const [x,y]=prj(lon,lat);
      const a={...g,x,y,at:null,g:false,legs:[]};
      const route=plan(a,n.x,n.y,n.i);
      if(!route)return null;
      const last=route.legs.at(-1);
      return {lon,lat,days:route.days,steps:route.legs.length,
        blocked:legsBlocked(x,y,route.legs),arrival:Math.hypot(last.x-n.x,last.y-n.y)};
    });
    return {roads,water,clicks,paths,owner:ownerN(n.i),side:g.side,day:S.day};
  })()`);
  console.log(JSON.stringify(report));
  assert.equal(report.day,0);
  assert.equal(report.owner,'esp');
  assert.equal(report.side,'esp');
  assert.equal(report.water.name,'le Pô');
  assert.deepEqual(report.clicks.map(c=>c.zoom),[.58,1.1,3]);
  assert.ok(report.clicks.every(c=>c.north && c.id==='milan' && c.error<.001));
  for(const r of report.paths)assert.ok(r && r.days>0 && Number.isFinite(r.days) && r.steps && !r.blocked && r.arrival<.01);
  for (const zoom of [.58,1.1,3]) {
    await p.ev('centerOn(...prj(9.19,45.46),'+zoom+');true');
    await p.waitForTimeout(4000);
    await p.screenshot({path:path.join(dir,'milan-'+zoom+'.jpg'),quality:90});
  }
  const save=await p.evaluate(()=>localStorage.getItem('bnw.monde.v1'));
  const reference=JSON.parse(fs.readFileSync(path.join(__dirname,'fixtures','milan-1607.json'),'utf8'));
  // La référence date des 312 premiers lieux. Les garnisons des lieux ajoutés ensuite (ticket #20, numéros 312 et plus) ne sont pas comparées ;
  // la reprise complète de cette sauvegarde est vérifiée par lieux-reprise.js.
  const anciennes=s=>s.armies.filter(a=>!(a.g&&a.at>=312));
  const summary=s=>[s.bnw,s.peo,s.day,s.gold.esp,anciennes(s).length,anciennes(s).filter(a=>a.side==='esp').map(a=>[a.at,a.food,a.units.map(u=>[u.t,u.men])])];
  // MILAN_MAJ=1 : le départ a changé exprès (armées, effectifs) ; on réécrit la partie de référence au lieu de la comparer
  if(process.env.MILAN_MAJ){fs.writeFileSync(path.join(__dirname,'fixtures','milan-1607.json'),save);console.log('      référence milan-1607.json réécrite')}
  else assert.deepEqual(summary(JSON.parse(save)),summary(reference));
  // Repasser par le chargeur de campagne et la migration des anciennes sauvegardes.
  await p.evaluate(json=>localStorage.setItem('bnw.monde.v1',json),JSON.stringify(reference));
  const restored=await p.ev('(()=>{S=load();fixOldSave();afterLoad();return JSON.stringify(S)})()');
  if(!process.env.MILAN_MAJ)assert.deepEqual(summary(JSON.parse(restored)),summary(reference));
  // Une partie d'avant les effectifs historiques (régiments de 2 400, garnisons en régiments) : convertie par le chargeur (bloc 168).
  const avant=JSON.parse(fs.readFileSync(path.join(__dirname,'fixtures','milan-1607-avant-effectifs.json'),'utf8'));
  await p.evaluate(json=>localStorage.setItem('bnw.monde.v1',json),JSON.stringify(avant));
  const conv=JSON.parse(await p.ev('(()=>{S=load();fixOldSave();afterLoad();return JSON.stringify(S)})()'));
  const spi=a=>a.find(x=>x.name==='Ambrogio Spinola').units.map(u=>[u.t,u.men]),plein={tercio:[3000,1500],mousquet:[2400,1200],arquebuse:[2400,1200],enfants:[1200,600],cuirass:[1000,500],chevleg:[1200,600],dragons:[1200,600],canleg:[48,48],canlourd:[64,64]};
  assert.equal(conv.eff17,1);
  assert.deepEqual(spi(conv.armies),spi(avant.armies).map(([t,m])=>[t,m*plein[t][1]/plein[t][0]]));
  assert.ok(conv.armies.filter(a=>a.g&&a.side==='esp').every(a=>a.units.every(u=>u.t==='cpresidio'||u.t==='milice')));
  await p.evaluate(json=>localStorage.setItem('bnw.monde.v1',json),save);await p.ev('(()=>{S=load();fixOldSave();afterLoad();return true})()');
  fs.writeFileSync(path.join(dir,'milan-depart.json'),save);
  fs.writeFileSync(path.join(dir,'milan-terrain.json'),JSON.stringify(report,null,2));
  assert.deepEqual(p.errs,[]);
};
