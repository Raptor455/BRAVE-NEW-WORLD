// Comparaison dans une seule partie. Exécution volontaire, avec un navigateur WebGL 2.
const assert=require('node:assert/strict');
const path=require('node:path');
module.exports=async function projection(p,dir){
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo="fra"]');
  await p.click('#stGo');
  await p.waitForFunction(()=>window.__ev&&document.getElementById('mGo'),null,{timeout:120000});
  await p.click('#mGo');
  await p.ev('S.paused=true;centerOn(...prj(1,47),1.1);true');
  await p.waitForTimeout(6000);
  p.on('console',m=>{if(m.type()==='warning')console.log(m.text().slice(0,180))});
  const choisir=async mode=>{
    await p.ev('openMenu();true');
    await p.click('[data-projection="'+mode+'"]',{timeout:8000});
    await p.ev('closeModal();true');
    await p.waitForTimeout(900);
    assert.equal(await p.ev("nordGL.actif&&!!$('projectionGL')&&!$('projectionGL').hidden"),mode==='webgl');
  };
  for(const mode of ['canvas','webgl','webgl','canvas']){
    await choisir(mode);
    const ms=await p.evaluate(async()=>{
      const frame=()=>new Promise(requestAnimationFrame);
      const result=[];
      for(const mobile of [false,true]){
        let t=await frame();const a=[];
        for(let i=0;i<60;i++){
          if(mobile)window.__ev('panCarte('+(i<30?3:-3)+',0)');
          const u=await frame();a.push(u-t);t=u
        }
        a.sort((a,b)=>a-b);result.push([a[29],a[56]].map(x=>+x.toFixed(1)))
      }
      return result
    });
    console.log(mode,'fixe puis panoramique (médiane et p95 en ms)',ms);
  }
  for(const [lieu,x,y,s] of [['alpes',8.4,46,3],['italie',12,42,.58]]){
    await p.ev('centerOn(...prj('+x+','+y+'),'+s+');true');
    await p.waitForTimeout(4500);
    for(const mode of ['canvas','webgl']){
      await choisir(mode);
      await p.screenshot({path:path.join(dir,lieu+'-'+mode+'.jpg'),quality:92});
      assert.equal(await p.ev('N.filter(n=>pickTown(...toScreen(n.x,n.y))!==n).length'),0);
    }
    const erreur=await p.ev(`(()=>{
      const t=document.createElement('canvas');t.width=400;t.height=225;
      const g=t.getContext('2d',{willReadFrequently:true});
      function reduire(c){g.drawImage(c,0,0,400,225);return g.getImageData(0,0,400,225).data}
      draw();const a=reduire($('projectionGL'));nordGL.choix(false);draw();const b=reduire(cv);
      return a.reduce((s,v,i)=>s+Math.abs(v-b[i]),0)/(400*225*3)
    })()`);
    console.log(lieu,'écart moyen par canal sur 255',erreur);
    assert.ok(erreur<5);
  }
  await choisir('webgl');
  await p.setViewportSize({width:1100,height:680});
  await p.click('#zIn');await p.waitForTimeout(1000);
  assert.ok(await p.ev("nordGL.actif&&$('projectionGL').width===cv.width&&$('projectionGL').height===cv.height&&view.s>.58"));
  const perte=await p.ev("!!$('projectionGL').getContext('webgl2').getExtension('WEBGL_lose_context')?.loseContext");
  if(perte){
    await p.ev("$('projectionGL').getContext('webgl2').getExtension('WEBGL_lose_context').loseContext()");
    await p.waitForFunction(()=>window.__ev("!nordGL.actif&&$('projectionGL').hidden"));
    console.log('Perte du contexte et retour à Canvas vérifiés')
  }
  assert.deepEqual(p.errs,[]);
};
