// Banc d'essai « villages nombreux » : la carte du monde avec des milliers de villages en plus (colonisation),
// et ce que ça coûte : images par seconde, pire image, redessin des tuiles, ms de simulation par jour, sauvegarde.
//
//   node outils/mesure/villages.js              (5 000 villages en plus sur la terre ferme)
//   node outils/mesure/villages.js 0            (carte telle quelle, pour comparer)
//   MESURE_TOUCHES=0.4 node ...                 (part des villages ajoutés qui ont un état dans la sauvegarde, défaut 0,4)
//   MESURE_PROFIL=1 node ...                    (profils CPU .cpuprofile dans outils/mesure/rapport/, à ouvrir dans Chrome)
//
// Rapport : outils/mesure/rapport/villages-<n>.json (ignoré par git). Hors ligne : CONTROLE_LIB comme pour outils/controle.
const fs = require('fs'), path = require('path'), { lancer } = require('./partie.js');
const RAPPORT = path.join(__dirname, 'rapport');
const EXTRA = +(process.argv[2] == null ? 5000 : process.argv[2]), TOUCHES = +(process.env.MESURE_TOUCHES || .4), PROFIL = !!process.env.MESURE_PROFIL;
fs.mkdirSync(RAPPORT, { recursive: true });

// villages ajoutés : mêmes champs que ceux de buildVillages, tirés au hasard (graine fixe) sur la terre ferme
const AJOUT = n => `(()=>{let g=12345;const rnd=()=>(g=(g*1103515245+12345)&0x7fffffff)/0x7fffffff;let k=0,essais=0;const id0=VIL.length;
  // autour des villes, deux sur trois aux Amériques (colonies), à 8-130 km : des grappes serrées comme le seront les terres colonisées
  const AM=TOWNS.filter(t=>t.lon<-25),EU=TOWNS.filter(t=>t.lon>=-25);
  while(k<${n}&&essais<${n}*200){essais++;const T0=rnd()<.66&&AM.length?AM[Math.floor(rnd()*AM.length)]:EU[Math.floor(rnd()*EU.length)],a=rnd()*6.283,r=8+Math.pow(rnd(),.7)*122,x=T0.x+Math.cos(a)*r,y=T0.y+Math.sin(a)*r;
    if(x<0||y<0||x>MW||y>MH||!landFast(x,y))continue;const t=townAt(x,y);if(!t||Math.hypot(t.x-x,t.y-y)<4.5)continue;
    const h=rnd(),kd=h<.3?'ferme':h<.9?'village':'bourg',cul=cityStyle(t),seed=900000+k,v={id:VIL.length,x,y,k:kd,t:t.i,cul,seed,n:vName(cul,kd,seed)};
    VIL.push(v);const key=vBucket(x,y);if(!VB.has(key))VB.set(key,[]);VB.get(key).push(v);k++}
  // une part des villages ajoutés a un état (vivres entamés, quelques-uns pillés)
  for(let i=id0;i<VIL.length;i++){if(rnd()>${TOUCHES})continue;const v=VIL[i],st=vMut(v);st.f=VK[v.k].cap*rnd()*.7;if(rnd()<.08){st.r=Math.floor(S.day)+240;st.by='rom';st.pd=Math.floor(S.day)}}
  TGEN++;return JSON.stringify({ajoutes:k,total:VIL.length,etats:Object.keys(S.vil).length})})()`;

const VUES = [['monde', 'centerOn(MW/2,MH/2,minS())'], ['europe', 'centerOn(...prj(2,47),.5)'], ['quebec', 'centerOn(...prj(-71.2,46.8),3)'], ['quebec-pres', 'centerOn(...prj(-71.2,46.8),8)']];

module.exports = { AJOUT };
if (require.main === module) (async () => {
  const P = await lancer('Carthage', '?carte=monde'), { p, ev, errs } = P;
  const R = { extra: EXTRA, debut: JSON.parse(await ev(`JSON.stringify({villes:N.filter(n=>!n.col).length,villages:VIL.length,etats:Object.keys(S.vil||{}).length})`)) };
  console.log('départ', JSON.stringify(R.debut));
  if (EXTRA > 0) { R.ajout = JSON.parse(await ev(AJOUT(EXTRA))); console.log('ajout', JSON.stringify(R.ajout)) }
  // chronomètres posés sur les fonctions de dessin des villages (ms cumulées, remises à zéro à chaque mesure)
  await ev(`(()=>{window.__VT={st:0,dyn:0};const a=drawVillagesStatic,b=drawVillagesDyn;
    drawVillagesStatic=function(){const t=performance.now();try{return a.apply(this,arguments)}finally{__VT.st+=performance.now()-t}};
    drawVillagesDyn=function(){const t=performance.now();try{return b.apply(this,arguments)}finally{__VT.dyn+=performance.now()-t}}})()`);
  await ev(`(()=>{S.paused=true;const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}})()`);
  const cdp = await p.context().newCDPSession(p); if (PROFIL) { await cdp.send('Profiler.enable'); await cdp.send('Profiler.setSamplingInterval', { interval: 200 }) }
  R.vues = {};
  for (const [nom, cmd] of VUES) {
    await ev(cmd);
    // attend que toutes les tuiles de la vue soient prêtes
    const t0 = Date.now();
    while (Date.now() - t0 < 30000) { const m = await ev(`(()=>{const w=cv.clientWidth,h=cv.clientHeight,L=lvlOf(view.s),[i0,i1,j0,j1]=tileRange(L,w,h,0);let m=0;for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++)if(!tileOK(TILES.get(L+'/'+i+'/'+j)))m++;return m})()`); if (!m) break; await p.waitForTimeout(200) }
    const pret = Date.now() - t0; await p.waitForTimeout(500);
    if (PROFIL) await cdp.send('Profiler.start');
    // images pendant 3 s : intervalle entre deux requestAnimationFrame, et ms de JavaScript de draw() (PERF.t)
    const im = JSON.parse(await p.evaluate(() => new Promise(ok => { const fr = []; let last = performance.now(); window.__ev('PERF.t={sim:0,draw:0,dyn:0,n:0};__VT.dyn=0');
      const f = t => { fr.push(t - last); last = t; if (fr.length < 400 && t - fr.t0 < 3000) requestAnimationFrame(f); else { const T = window.__ev('PERF.t'); fr.shift(); const s = [...fr].sort((a, b) => a - b);
        ok(JSON.stringify({ ips: Math.round(fr.length * 1000 / fr.reduce((a, b) => a + b, 0)), pire: Math.round(s[s.length - 1]), p95: Math.round(s[Math.floor(s.length * .95)]), draw: +(T.draw / Math.max(1, T.n)).toFixed(2), vilDyn: +(window.__ev('__VT.dyn') / Math.max(1, T.n)).toFixed(3) })) } };
      fr.t0 = performance.now(); requestAnimationFrame(f) })));
    if (PROFIL) { const { profile } = await cdp.send('Profiler.stop'); fs.writeFileSync(path.join(RAPPORT, `villages-${EXTRA}-${nom}.cpuprofile`), JSON.stringify(profile)) }
    // redessin complet des tuiles de la vue (comme après TGEN++ : saison, frontières, pont coupé)
    const tu = JSON.parse(await ev(`(()=>{TGEN++;__VT.st=0;const w=cv.clientWidth,h=cv.clientHeight,L=lvlOf(view.s),[i0,i1,j0,j1]=tileRange(L,w,h,0);let n=0;const t0=performance.now();
      for(let j=j0;j<=j1;j++)for(let i=i0;i<=i1;i++){renderTileAt(L,i,j);n++}const ms=performance.now()-t0;
      const vs=[0,0];{const [a0,b0]=toWorld(0,0),[a1,b1]=toWorld(w,h);vs[0]=villagesIn(a0,b0,a1,b1).length}
      return JSON.stringify({niveau:L,tuiles:n,ms:Math.round(ms),msTuile:+(ms/n).toFixed(1),msVillages:+__VT.st.toFixed(1),villagesVus:vs[0]})})()`));
    R.vues[nom] = { ...im, tuilesPretes: pret, redessin: tu };
    console.log(nom.padEnd(12), JSON.stringify(R.vues[nom]));
  }
  // simulation : 30 jours, tick(.25) x4 par jour, fenêtres fermées et batailles résolues
  if (PROFIL) await cdp.send('Profiler.start');
  R.sim = JSON.parse(await ev(`(()=>{const D=30,J=[];for(let d=0;d<D;d++){const t0=performance.now();for(let i=0;i<4;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){}
      const m=document.getElementById('modal');if(m&&getComputedStyle(m).display!=='none'){try{closeM()}catch(e){m.style.display='none'}}
      if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}J.push(performance.now()-t0)}S.paused=true;
    const s=[...J].sort((a,b)=>a-b);return JSON.stringify({jours:D,msJour:+(J.reduce((a,b)=>a+b,0)/D).toFixed(2),median:+s[D>>1].toFixed(2),pire:+s[D-1].toFixed(1),etats:Object.keys(S.vil).length})})()`));
  if (PROFIL) { const { profile } = await cdp.send('Profiler.stop'); fs.writeFileSync(path.join(RAPPORT, `villages-${EXTRA}-sim.cpuprofile`), JSON.stringify(profile)) }
  console.log('simulation  ', JSON.stringify(R.sim));
  // revenu : income() de chaque camp (townIncome -> ruinLoss)
  R.revenu = JSON.parse(await ev(`(()=>{const t0=performance.now();for(let k=0;k<20;k++)for(const f in FAC)try{income(f)}catch(e){}return JSON.stringify({msIncomeTous:+((performance.now()-t0)/20).toFixed(2)})})()`));
  console.log('revenu      ', JSON.stringify(R.revenu));
  // fonder 50 villages en cours de partie : temps, et tuiles du fond à refaire (TGEN++ = toutes)
  R.fondation = JSON.parse(await ev(`(()=>{centerOn(...prj(-71.2,46.8),3);const nT=TILES.size;let t0=performance.now(),k=0,sale=0;
    if(typeof vilAdd==='function'){for(let i=0;i<50;i++){const [x,y]=prj(-71.2+(i%10)*.3,46.2+Math.floor(i/10)*.25);if(vilAdd({x,y,k:'village'}))k++}
      sale=[...TILES.values()].filter(T=>T.gen===-1).length}else{for(let i=0;i<50;i++){const [x,y]=prj(-71.2+(i%10)*.3,46.2+Math.floor(i/10)*.25),t=townAt(x,y),v={id:VIL.length,x,y,k:'village',t:t.i,cul:cityStyle(t),seed:1+i};v.n=vName(v.cul,'village',v.seed);
      VIL.push(v);const key=vBucket(x,y);if(!VB.has(key))VB.set(key,[]);VB.get(key).push(v);TGEN++;k++}sale=nT}
    return JSON.stringify({villages:k,ms:+(performance.now()-t0).toFixed(1),tuilesEnCache:nT,tuilesARefaire:sale})})()`));
  console.log('fondation   ', JSON.stringify(R.fondation));
  // sauvegarde : taille, temps d'écriture (save) et de relecture (JSON.parse)
  R.sauvegarde = JSON.parse(await ev(`(()=>{let t0=performance.now();for(let k=0;k<5;k++)save();const ms=(performance.now()-t0)/5;const txt=localStorage.getItem(SAVE)||JSON.stringify(S);
    t0=performance.now();for(let k=0;k<5;k++)JSON.parse(txt);const msL=(performance.now()-t0)/5;
    return JSON.stringify({ko:Math.round(txt.length/1024),koVil:Math.round(JSON.stringify(S.vil||{}).length/1024),msSave:+ms.toFixed(1),msParse:+msL.toFixed(1)})})()`));
  console.log('sauvegarde  ', JSON.stringify(R.sauvegarde));
  R.erreurs = errs; console.log('erreurs', errs.length, errs.slice(0, 3));
  fs.writeFileSync(path.join(RAPPORT, `villages-${EXTRA}.json`), JSON.stringify(R, null, 1));
  await P.fermer();
})().catch(e => { console.error(e); process.exit(1); });
