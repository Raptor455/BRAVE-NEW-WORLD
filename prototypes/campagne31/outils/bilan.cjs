'use strict';
// La cadence de la boucle, le rendu et la durée d'un échange sont distincts.
// Le 95e centile est la valeur au rang supérieur dans la série triée.
const {sortie,ecrire}=require('./campagne.cjs');
const path=require('node:path');
const fs=require('node:fs');
const lire=nom=>JSON.parse(fs.readFileSync(path.join(sortie,nom+'.json'),'utf8'));
const arr=x=>Number(x.toFixed(3));
function stats(liste){
  if(!liste.length)return null;
  const a=liste.slice().sort((x,y)=>x-y);
  const q=p=>arr(a[Math.max(0,Math.ceil(p*a.length)-1)]);
  const plus=t=>a.filter(x=>x>t).length;
  return {n:a.length,p50:q(.5),p95:q(.95),p99:q(.99),max:q(1),
    plus33:plus(33.4),plus50:plus(50),plus100:plus(100),blocages:a.filter(x=>x>=250).length};
}
function run(s) {
  const cadres=[];
  if(s.vues){
    for(let i=1;i<s.vues.length;i++)cadres.push([s.vues[i-1],s.vues[i]-s.vues[i-1]]);
  }else{
    let t=0;
    for(const d of s.intervalles){cadres.push([t,d]);t+=d}
  }
  const marche=cadres.filter(([t])=>t>=31000&&t<56000);
  const x1=marche.filter(([t])=>t<36000||(t>=41000&&t<46000));
  const gestes=s.journal.filter(e=>Math.abs(e.origine-e.zoom)>.001);
  const pas=(s.echanges||[]).filter(e=>e[0]==='pas');
  return {
    boucle:s.intervalles,marche:marche.map(d=>d[1]),x1:x1.map(d=>d[1]),
    premier:gestes.map(e=>e.premier).filter(Number.isFinite),
    stabilisation:gestes.map(e=>e.fin).filter(Number.isFinite),
    allerRetour:pas.map(p=>p[1]),simulation:pas.map(p=>p[2]),
    ordres:(s.echanges||[]).filter(e=>e[0]==='ordre').map(p=>p[1])
  };
}
const rapport={};
for(const nom of ['web','godot']){
  const rep=[1,2,3].map(i=>lire(nom+'-'+i));
  const series=rep.map(run);
  const resume=liste=>Object.fromEntries(Object.keys(liste[0]).map(k=>[k,stats(liste.flatMap(r=>r[k]))]));
  rapport[nom]={version:rep[0].version,gpu:rep[0].gpu,jours:rep.map(r=>r.jour),
    erreurs:rep.map(r=>r.erreurs),pivot:rep.map(r=>r.pivot),
    passages:series.map(s=>resume([s])),ensemble:resume(series)};
  console.log(nom,rapport[nom].jours,rapport[nom].ensemble);
}
ecrire('bilan.json',rapport);
