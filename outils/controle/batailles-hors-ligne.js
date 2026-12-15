'use strict';
// Après outils/hors-ligne.py, vérifier les trois exercices de l'édition locale.
const {chromium}=require('playwright');
const assert=require('node:assert/strict'),path=require('node:path');
const {pathToFileURL}=require('node:url');
const menu=pathToFileURL(path.resolve(process.argv[2],'Batailles.html')).href;
(async()=>{
  const b=await chromium.launch({headless:true});
  try{
    const p=await b.newPage({offline:true,viewport:{width:1440,height:900}});
    const erreurs=[],web=[];
    p.on('pageerror',e=>erreurs.push(e.message));
    p.on('console',m=>{if(/villes \(dessin\)|Shader Error|sol net/.test(m.text()))erreurs.push(m.text())});
    p.on('request',r=>{if(/^https?:/.test(r.url()))web.push(r.url())});
    const etat=()=>p.evaluate(()=>window.__bellum.units.map(u=>[u.id,u.ang,u.men,u.x,u.y]));
    const camera=()=>p.evaluate(()=>window.__bellum.cam);
    for(const lien of ['po','palma','mer','defile']){
      await p.goto(menu);
      assert.equal(await p.locator('img').evaluateAll(imgs=>imgs.filter(i=>i.naturalWidth>0).length),3);
      await p.click('#'+lien);
      if(lien==='mer'){
        await p.click('#bPrep');await p.waitForTimeout(750);
        await p.click('#cZin');await p.waitForTimeout(500);
        assert.ok(await p.locator('canvas').count()>0)
      }else{
        await p.waitForFunction(()=>window.__bellum?.units.length>0);
        if(lien==='defile'){
          await p.waitForSelector('#vueRangs:visible');
          assert.equal(await p.locator('#vrNom').textContent(),'Cuirassiers');
          const debut=await etat(),vue=await camera();
          const selection=()=>p.evaluate(()=>window.__pilote.sel().map(u=>[u.id,u.order?.type,u.order?.x,u.order?.y]));
          const marche=await selection();
          assert.ok(marche.length>1&&marche.every(q=>q[1]==='move'));
          await p.mouse.click(520,400,{button:'right'});await p.keyboard.press('Backspace');
          await p.click('#vrPlus');await p.click('#vrG');
          assert.ok((await camera()).dist<vue.dist);assert.notEqual((await camera()).yaw,vue.yaw);
          await p.keyboard.press('ArrowRight');assert.notEqual(await p.locator('#vrNom').textContent(),'Cuirassiers');
          await p.click('#vrPrec');assert.equal(await p.locator('#vrNom').textContent(),'Cuirassiers');
          await p.keyboard.press('Escape');
          assert.equal((await camera()).dist,275);assert.deepEqual(await selection(),marche);
          assert.deepEqual(await etat(),debut);
          await p.keyboard.press('k');await p.click('#vrPause');
          const y=(await camera()).ty;await p.waitForTimeout(1100);
          await p.keyboard.press('Space');await p.waitForTimeout(200);
          assert.ok((await camera()).ty<y-2);
          const pause=await etat();
          assert.notDeepEqual(debut,pause);await p.waitForTimeout(500);assert.deepEqual(await etat(),pause);
          await p.click('#vrRetour');assert.equal((await camera()).dist,275);
          assert.equal(await p.isVisible('#vueRangs'),false);
          assert.equal(await p.locator('#bPause').innerText(),'Reprendre')
        }else if(lien==='palma'){
          await p.click('#bPrep');
          if((await p.getAttribute('#cRelief','aria-pressed'))!=='true')await p.click('#cRelief');
          await p.click('#cRl');await p.click('#cRr');await p.waitForTimeout(500);
          assert.ok(await p.evaluate(()=>!!window.__villes))
        }else{
          await p.waitForFunction(()=>document.querySelector('#start').hidden);
          assert.match(await p.locator('.brand').innerText(),/16 mars 1607/i);
          const avant=await etat(),cam=await camera();
          await p.keyboard.press('j');
          assert.equal(await p.getAttribute('#cSuivi','aria-pressed'),'false');
          // Cliquer au centre de la formation des Gardes, puis jouer la scène.
          const [x,y]=await p.evaluate(()=>{
            const u=window.__bellum.units.find(q=>q.type==='piquiers'&&q.side===0);
            return window.__d2.scr(u.x,u.y)
          });
          await p.mouse.click(x,y);await p.click('#cSuivi');
          assert.equal(await p.getAttribute('#cSuivi','aria-pressed'),'true');
          await p.waitForTimeout(750);
          assert.ok((await camera()).dist<cam.dist);
          await p.keyboard.press('j');await p.waitForTimeout(240);
          assert.deepEqual(await camera(),cam);
          await p.click('#cRelief');const relief=await p.getAttribute('#cRelief','aria-pressed');
          await p.click('#cImmersion');await p.waitForSelector('#vueRangs:visible');
          assert.equal(await p.getAttribute('#cRelief','aria-pressed'),'true');
          await p.keyboard.press('k');await p.waitForTimeout(100);
          assert.equal(await p.getAttribute('#cRelief','aria-pressed'),relief);
          assert.deepEqual(await camera(),cam);
          await p.click('#cRelief');
          await p.click('#cMeteo');await p.click('#cHeure');
          await p.click('#cRelief');await p.click('#cRelief');
          assert.deepEqual(await etat(),avant);
          await p.keyboard.press('j');
          await p.click('#bPause');await p.waitForTimeout(900);
          await p.keyboard.press('Escape');await p.click('#bPause');
          assert.notDeepEqual(await etat(),avant);
          assert.equal(await p.getAttribute('#cSuivi','aria-pressed'),'false');
          await p.click('#bReset');await p.waitForFunction(()=>window.__bellum?.units.length>0);
          assert.equal(await p.evaluate(()=>localStorage.getItem('bnw.monde.v1')),null)
        }
        assert.equal(await p.evaluate(()=>window.__solErr?.message),undefined)
      }
      assert.deepEqual(erreurs,[]);assert.deepEqual(web,[]);
      console.log('OK · '+lien+' · ouverture directe, zéro requête HTTP')
    }
  }finally{await b.close()}
})().catch(e=>{console.error(e.message.slice(0,480));process.exitCode=1});
