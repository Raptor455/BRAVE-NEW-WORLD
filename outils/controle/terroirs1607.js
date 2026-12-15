'use strict';
// Usage après hors-ligne.py : node outils/controle/terroirs1607.js DOSSIER [CAPTURES]
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const {pathToFileURL}=require('node:url'),{chromium}=require('playwright');
const base=path.resolve(process.argv[2]),sortie=process.argv[3];
const sites=require('../banc/terroirs-1607.json');
const familles={flandres:['Pré drainé'],normandie:['Verger'],italie:['Rizière','Vignoble'],espagne:['Oliveraie','Vignoble'],centre:['Bois de résineux']};
const lire=f=>fs.readFileSync(path.join(__dirname,'../../src/bataille',f),'utf8');
const modele=vm.runInNewContext(lire('022-terroirs-1607.part')+'\npaysages1607');
assert.equal(modele.identifier({v:1,lon:2.35,lat:48.85}),null);
assert.equal(modele.identifier({lat:0,lon:0}),null);
for(const {t} of Object.values(sites))assert.equal(t.site.season,'Printemps');
for(const [pente,hiver,z] of [[.04,false,52],[0,true,100],[0,false,450]])
  assert.notEqual(modele.usage('italie',.3,pente,hiver,z),'riz');
// Extraire la fonction de déplacement effectivement assemblée et lui passer
// le terrain relevé au centre de chaque parcelle dans le vrai jeu.
const html=fs.readFileSync(path.join(base,'bataille.html'),'utf8');
const extrait=html.slice(html.indexOf('  function slow(u,x0,y0)'),html.indexOf('  /* --- combat : gué'));
assert.ok(extrait.includes('SOL.culture'));
function verifierPas(sol,coefficient){
  for(const K of [1,2])for(const side of [0,1]){
    let humide=false,marais=false;
    const contexte={wet:()=>humide,inMarsh:()=>marais,pays:'test',K,
      SOL:{culture:(x,y)=>{assert.equal(x,5);assert.equal(y,7);return sol}}};
    const slow=vm.runInNewContext(extrait+'\nslow',contexte);
    const pas=k=>{
      const u={x:5*K,y:7*K,T:{kind:'foot'},side};
      slow(u,4*K,6*K);assert.ok(Math.abs(u.x/K-4-k)<1e-8&&Math.abs(u.y/K-6-k)<1e-8)
    };
    pas(coefficient);marais=true;pas(.42);humide=true;pas(.45);contexte.pays=null;humide=marais=false;pas(1)
  }
}
verifierPas(null,1);
(async()=>{
  const b=await chromium.launch({headless:true});
  try{
    const nav=await b.newContext({viewport:{width:1440,height:900},offline:true});
    const p=await nav.newPage(),erreurs=[],reseau=[];
    p.on('pageerror',e=>erreurs.push(e.message));
    p.on('console',m=>{if(/sol net|Shader Error/.test(m.text()))erreurs.push(m.text())});
    p.on('request',r=>{if(/^https?:/.test(r.url()))reseau.push(r.url())});
    p.on('requestfailed',r=>{if(r.url().startsWith('file:'))erreurs.push(r.url().slice(0,140))});
    const menu=pathToFileURL(path.join(base,'Batailles.html')).href;
    const etat=()=>p.evaluate(()=>window.__bellum.units.map(u=>[u.id,u.men,u.x,u.y,u.ang,u.order?.type]));
    const camera=()=>p.evaluate(()=>{const {tx,ty,yaw,dist}=window.__bellum.cam;return {tx,ty,yaw,dist}});
    const echeance=()=>p.waitForFunction(()=>window.__bellum?.units.length&&document.querySelector('#start').hidden);
    const visite=nom=>p.locator('#reperes').getByRole('button',{name:nom,exact:true}).click();
    for(const [id,{titre,t}] of Object.entries(sites)){
      assert.equal(modele.identifier(t.site),id);
      await p.goto(menu);
      assert.equal(await p.locator('#terroirs a[href]').count(),5);
      await p.click('#'+id);await echeance();
      assert.equal(await p.title(),titre);
      assert.equal(await p.evaluate(()=>window.__rgGeo.region),id);
      const initial=await camera(),debut=await etat();
      assert.equal(initial.dist,2400);assert.equal(initial.yaw,0);
      await p.keyboard.press('p');
      await p.waitForSelector('#reco:visible');
      await p.locator('#reperes button').first().click();
      const ferme=await camera();assert.equal(ferme.dist,159);
      console.log(id,'repère',Math.round(ferme.tx),Math.round(ferme.ty));
      for(const lieu of familles[id]){
        await visite(lieu);await p.mouse.move(720,450);
        const sol=await p.evaluate(()=>{
          const {tx,ty}=window.__bellum.cam;
          return window.__rgGeo.culture(tx,ty)
        });
        const k=['Rizière','Bois de résineux'].includes(lieu)?.80:.88;
        assert.deepEqual(sol,[lieu,k]);verifierPas(sol,k);
        await p.waitForFunction(n=>document.querySelector('#recoEtat').textContent.includes(n),lieu+' · marche −'+Math.round((1-k)*100)+' %');
        if(sortie&&lieu==='Rizière'){
          await p.waitForTimeout(1800);
          await p.screenshot({path:path.join(sortie,'reconnaissance.jpg'),quality:95})
        }
      }
      if(id==='flandres'){
        await visite('Gué');
        assert.ok(await p.evaluate(()=>{const c=window.__bellum.cam;return window.__rgGeo.crossAt(c.tx,c.ty)?.k==='gue'&&!window.__rgGeo.culture(c.tx,c.ty)}))
      }
      await p.keyboard.press('Escape');
      assert.equal(await p.isVisible('#reco'),false);assert.deepEqual(await camera(),initial);
      assert.deepEqual(await etat(),debut);
      await p.click('#cPays');await p.locator('#reperes button').first().click();await p.click('#recoFermer');
      assert.deepEqual(await camera(),ferme);assert.equal(await p.isVisible('#reco'),false);
      await p.reload();await echeance();await p.click('#cPays');await p.locator('#reperes button').first().click();
      assert.deepEqual(await camera(),ferme);await p.keyboard.press('Escape');
      await p.click('#bPause');await p.waitForFunction(()=>document.querySelector('#clock').textContent!=='00:00');
      await p.click('#bPause');assert.equal(await p.locator('#bPause').innerText(),'Reprendre');
      assert.deepEqual(erreurs,[]);assert.deepEqual(reseau,[]);
      console.log('OK',titre,familles[id].join(', '),'· caméra, marche, reprise et pause · zéro HTTP')
    }
  }finally{await b.close()}
})().catch(e=>{console.error(e.message.slice(0,600),e.stack.split('\n').slice(-3));process.exitCode=1});
