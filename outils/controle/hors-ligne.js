'use strict';
// À lancer après outils/hors-ligne.py. Aucune exception de sécurité file://.
const {chromium}=require('playwright'),path=require('node:path');
const {pathToFileURL}=require('node:url'),assert=require('node:assert/strict');
(async()=>{
  const br=await chromium.launch();
  try{
    const ctx=await br.newContext({offline:true,viewport:{width:1440,height:900}});
    const p=await ctx.newPage(),erreurs=[],http=[];
    p.on('pageerror',e=>erreurs.push(e.message));
    p.on('request',r=>{if(/^https?:/.test(r.url()))http.push(r.url())});
    await p.goto(pathToFileURL(path.resolve(process.argv[2],'index.html')).href);
    await p.click('#chgNew',{timeout:150000});
    await p.click('#stPeo [data-peo=esp]');await p.click('#stGo');await p.click('#mGo');
    const conseil=async()=>{
      await p.click('#nvBar [data-g=roy]');
      await p.click('[data-nv=bConseil30]');
      await p.click('#interieur30 nav [data-page30=etats]')
    };
    await conseil();
    await p.click('[data-acte30=loi1]');
    const sauvegarde=()=>p.evaluate(()=>JSON.parse(localStorage.getItem('bnw.monde.v1'))?.conseil30?.pays.esp.lois[1]);
    assert.equal(await sauvegarde(),true,'décision enregistrée en file://');
    assert.ok(await p.evaluate(()=>JSON.parse(localStorage.getItem('bnw.monde.v1')).started),'partie en pause reconnue');
    await p.reload();await p.click('#chgCont',{timeout:150000});
    await conseil();
    assert.match(await p.locator('[data-acte30=loi1]').textContent(),/Révoquer/i);
    assert.equal(await sauvegarde(),true);
    await p.screenshot({path:'reprise-navigateur.jpg',quality:90});
    assert.deepEqual(erreurs,[]);
    assert.equal(http.filter(url=>/d3-delaunay|peerjs|three\.min|monde\.json/.test(url)).length,0);
    console.log('V30 hors ligne · ouverture directe, carte, décision, rechargement et reprise vérifiés. Requêtes HTTP tentées',http.length)
  }finally{await br.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
