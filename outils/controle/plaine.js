// Même effectif que le prototype Godot, sur le terrain « Pô » du banc navigateur.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
module.exports=async function plaine(p,base,root,rapport){
  const lire=f=>JSON.parse(fs.readFileSync(path.join(root,f),'utf8'));
  const charge=lire('prototypes/godot1607/exercice.json');
  charge.t=lire('outils/banc/terrains.json')['Pô'].t;
  Object.assign(charge.b,{desc:'Exercice de comparaison.',enemy:'Espagne',terrain:charge.t.ter});
  const erreurs=[];
  p.on('pageerror',e=>erreurs.push(e.message));
  await p.setViewportSize({width:1440,height:900});
  await p.goto(base+'bataille.html?banc=1#c='+encodeURIComponent(JSON.stringify(charge)));
  await p.waitForFunction(()=>window.__bellum?.units?.length&&window.__ev,null,{timeout:120000});
  await p.waitForTimeout(1500);
  const stats=await p.evaluate(async()=>{
    const b=document.getElementById('bDepGo');
    if(b&&b.offsetParent)b.click();else window.__ev('begin()');
    window.__ev('paused=false');
    const totaux=[0,0];
    for(const u of window.__bellum.units)totaux[u.side]+=u.men||0;
    const frame=()=>new Promise(requestAnimationFrame);
    for(let i=0;i<10;i++)await frame();
    let t=await frame();const ms=[];
    for(let i=0;i<60;i++){const u=await frame();ms.push(u-t);t=u}
    ms.sort((a,b)=>a-b);
    return {totaux:totaux.map(Math.round),mediane:ms[29],p95:ms[56],pause:window.__ev('paused')}
  });
  console.log('Bataille navigateur 1440 × 900',stats);
  await p.screenshot({path:path.join(rapport,'plaine-js.jpg'),quality:92});
  assert.equal(stats.pause,false);
  assert.deepEqual(stats.totaux,['p','e'].map(k=>charge.b[k].reduce((s,u)=>s+u.men,0)));
  assert.deepEqual(erreurs,[])
};
