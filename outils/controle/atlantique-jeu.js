'use strict';
const assert=require('node:assert/strict'),path=require('node:path');
module.exports=async function atlantique(p,rapport){
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo=fra]');
  await p.click('#stGo');
  await p.waitForFunction(()=>window.__ev&&document.getElementById('mGo'),null,{timeout:120000});
  await p.click('#mGo');
  await p.ev('S.paused=true;true');
  await p.click('[data-g=mer]');
  await p.click('[data-nv=bAtlantique]');
  const or=await p.ev('S.gold[ME()]');
  await p.selectOption('#atlA',{label:'Bordeaux'});
  await p.selectOption('#atlB',{label:'Port-Royal'});
  await p.click('[data-atl=foire]');
  assert.ok(await p.locator('#atlNeg').isVisible());
  await p.click('#atlNeg');
  await p.waitForSelector('.ad-search');
  await p.selectOption('.ad-search select','expiration');
  await p.selectOption('.ad-search select','all');
  await p.ev('closeModal();true');
  await p.click('[data-g=col]');
  await p.click('[data-nv=bAtlantique]');
  await p.check('#atlEsc');
  assert.equal(await p.ev('S.gold[ME()]'),or);
  await p.screenshot({path:path.join(rapport,'atlantique.jpg'),quality:92});
  await p.click('#atlGo');
  assert.ok(await p.locator('#atlGo').isDisabled());
  assert.ok(await p.ev('S.gold[ME()]')<or);
  await p.click('#mClose');
  const v=await p.ev(`(()=>{
    const c=S.com.cv.find(c=>c.charte);
    comTick(6);save();S=load();fixOldSave();afterLoad();
    const r=S.com.cv.find(t=>t.id===c.id),n=comNode(r.b),debut=r.t;
    const stock=comSt(n.id).manuf||0;
    // Isoler la navigation marchande, sans tirages de rencontres aléatoires.
    for(let j=0;j<170&&S.com.cv.includes(r);j++){comTick(1);if(r.t>=r.km)comArrive(r)}
    return {debut,km:r.km,port:n.n,esc:r.esc,stock:comSt(n.id).manuf-stock,fini:!S.com.cv.includes(r)}
  })()`);
  assert.ok(v.debut>0&&v.debut<v.km&&v.fini);
  assert.equal(v.port,'Port-Royal');assert.equal(v.esc,3);assert.equal(v.stock,12);
  assert.deepEqual(p.errs,[]);console.log(v)
};
