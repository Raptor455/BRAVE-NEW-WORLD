'use strict';
// node outils/bilan-cadences.cjs chemin/vers/cadences
// Les pauses volontaires de dessin Web ne sont pas des images perdues.
const fs=require('node:fs');
const path=require('node:path');
const assert=require('node:assert/strict');
const scenarios=require('../parcours-cadences.json');
const dossier=process.argv[2]||process.env.BNW_MESURES;
const lire=nom=>JSON.parse(fs.readFileSync(path.join(dossier,nom+'.json'),'utf8'));
const arr=n=>+n.toFixed(3);
function stats(valeurs,cadence=false){
  const a=valeurs.slice().sort((u,v)=>u-v);
  if(!a.length)return null;
  assert(a.every(n=>Number.isFinite(n)&&n>=0));
  const rang=q=>arr(a[Math.ceil(a.length*q)-1]);
  const distribution={n:a.length,p50:rang(.50),p95:rang(.95),p99:rang(.99),max:rang(1)};
  if(!cadence)return distribution;
  return {...distribution,
    plus33:a.filter(x=>x>33.4).length,plus50:a.filter(x=>x>50).length,
    plus100:a.filter(x=>x>100).length,blocages:a.filter(x=>x>=250).length};
}
function grouper(liste){
  return Object.fromEntries(Object.keys(liste[0]).map(cle=>[cle,stats(liste.flatMap(s=>s[cle]),['boucle','actifs','x1','x4','x10'].includes(cle))]));
}
function analyser(s,nom){
  assert(!s.secours && !(s.erreurs?.length??s.erreurs),nom);
  assert(s.pivot<1 && s.journal.length===scenarios[nom].length,nom);
  const fixe=['pause','brusque'].includes(nom);
  assert(fixe?s.jour===0:s.jour>0&&s.ordres.length===2,nom);
  for(const [i,e] of s.journal.entries()){
    assert.deepEqual([e.ms,e.zoom,e.vitesse],scenarios[nom][i].slice(0,3));
  }
  let t=0;
  const boucle=s.intervalles.map(d=>t+=d);
  assert(t>59900&&t<62000);
  const vues=s.vues||boucle;
  const actifs=[], x1=[], x4=[], x10=[];
  const series={1:x1,4:x4,10:x10};
  // Exclure une trame à cheval sur un changement de vitesse.
  for(let i=1;i<vues.length;i++){
    const debut=vues[i-1],fin=vues[i];
    const a=s.journal.findLast(e=>e.t<=debut)?.vitesse;
    const b=s.journal.findLast(e=>e.t<fin)?.vitesse;
    if(!a||a!==b)continue;
    actifs.push(fin-debut);
    series[a].push(fin-debut);
  }
  const zoom=s.journal.filter(e=>Math.abs(e.origine-e.zoom)>.001);
  const pas=(s.echanges||[]).filter(e=>e[0]==='pas');
  return {
    boucle:s.intervalles.slice(1),actifs,x1,x4,x10,
    premier:zoom.map(e=>e.premier).filter(Number.isFinite),
    stabilisation:zoom.map(e=>e.fin).filter(Number.isFinite),
    calcul:pas.map(p=>p[2]),allerRetour:pas.map(p=>p[1]),
    ordres:(s.echanges||[]).filter(e=>e[0]==='ordre').map(p=>p[1])
  };
}
const rapport={};
for(const nom of ['web','godot']){
  const mem=[1,2,3].flatMap(i=>lire(nom+'-'+i+'-memoire'));
  const r=rapport[nom]={memoireMio:stats(mem.filter(m=>m.s>30).map(m=>m.mio))};
  if(nom==='godot')r.ouvertureMs=[1,2,3].map(i=>{
    const log=fs.readFileSync(path.join(dossier,'godot-'+i+'.log'),'utf8');
    return +log.match(/Prêt à (\d+) ms/)[1];
  });
  for(const situation of Object.keys(scenarios)){
    const sources=[1,2,3].map(i=>lire(nom+'-'+situation+'-'+i));
    r.version=sources[0].version;
    if(sources[0].gpu)r.gpu=sources[0].gpu;
    const passages=sources.map(s=>analyser(s,situation));
    const ensemble=grouper(passages);
    const zooms=sources.flatMap(s=>s.journal).filter(e=>Math.abs(e.origine-e.zoom)>.001);
    r[situation]={jours:sources.map(s=>s.jour),derive:arr(Math.max(...sources.map(s=>s.pivot))),
      gestes:zooms.length,interrompus:zooms.filter(e=>!Number.isFinite(e.fin)).length,
      jourNormalMs:situation==='marche'?sources.map(s=>{
        const [v0,v1,v2,v3]=[0,3,6,9].map(j=>s.journal[j]);
        return arr((v1.t-v0.t+v3.t-v2.t)/(v1.jour-v0.jour+v3.jour-v2.jour));
      }):null,
      ensemble,passages:passages.map((p,i)=>({premierRappel:sources[i].intervalles[0],
        boucle:stats(p.boucle,true),x1:stats(p.x1,true),premier:stats(p.premier)}))};
    console.log(nom,situation,'boucle p95',ensemble.boucle.p95,'premier p95',ensemble.premier.p95,'jours',r[situation].jours);
  }
  console.log(nom,'marche x1',r.marche.ensemble.x1,'memoire MiB',r.memoireMio);
}
fs.writeFileSync(path.join(dossier,'cadences-v40.json'),JSON.stringify(rapport,null,2)+'\n');
