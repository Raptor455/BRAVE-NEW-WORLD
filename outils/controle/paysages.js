// Contrôle facultatif de la présentation 1607 sur un profil jetable.
const assert = require('node:assert/strict');
const path = require('node:path');
module.exports = async function paysages(p, dir) {
  await p.screenshot({path:path.join(dir,'accueil.jpg'),quality:92});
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
  const shot=async name=>{
    await p.waitForTimeout(1400);
    await p.screenshot({path:path.join(dir,name+'.jpg'),quality:92});
  };
  await p.ev('centerOn(...prj(9.19,45.46),3);true');
  await p.waitForTimeout(8200);
  await shot('plaine');
  const points=await p.ev(`(()=>{
    const a=S.armies.find(a=>a.g&&a.at===NI.milan);
    return {ville:toScreen(N[NI.milan].x,N[NI.milan].y),garde:grpScr(a),ok:pickArmy(...grpScr(a))===a}
  })()`);
  assert.ok(points.ok);
  await p.mouse.click(...points.ville);
  await p.mouse.move(650,12);
  await p.waitForSelector('#side .panorama');
  assert.ok(await p.ev('sel?.n===NI.milan'));
  const side=await p.locator('#side').boundingBox(),zoom=await p.locator('#zoom').boundingBox();
  assert.ok(zoom.x+zoom.width<side.x);
  await shot('milan-ville');
  await p.keyboard.press('Escape');
  await p.click('#nvBar .nvB[aria-label="Diplomatie"]');
  await p.waitForSelector('#nvDrop');
  await shot('diplomatie');
  await p.keyboard.press('Escape');
  await p.click('#atlasBtn');
  await p.waitForSelector('#atlasMap');
  await shot('atlas');
  await p.click('#atlasClose');
  await p.ev('centerOn(...prj(9.19,45.46),10);true');
  await p.waitForTimeout(7600);
  await shot('detail');
  // Essai graphique isolé. Ce siège artificiel ne déclenche aucun tour de jeu.
  await p.ev('S.siege.milan={side:ME(),a:-1,need:30,d:24};true');
  await shot('siege-test');
  await p.ev('delete S.siege.milan;centerOn(N[NI.naples].x,N[NI.naples].y,6);true');
  await p.waitForTimeout(5500);
  await shot('naples');
  await p.setViewportSize({width:900,height:660});
  await p.ev('centerOn(N[NI.naples].x,N[NI.naples].y,6);true');
  await shot('compact');
  assert.ok(await p.evaluate(()=>[...document.querySelectorAll('#nvBar button')].every(b=>{
    const r=b.getBoundingClientRect();return r.left>=0&&r.right<=innerWidth&&r.width>0
  })));
  assert.deepEqual(p.errs,[]);
};
