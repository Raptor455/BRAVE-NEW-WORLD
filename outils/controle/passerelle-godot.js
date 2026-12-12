// Essai isolé dans le contexte temporaire Playwright de controle.js.
// Godot ne reçoit qu'un identifiant de rencontre. La sauvegarde reste côté JS.
const assert=require('node:assert/strict');
const fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {execFileSync}=require('node:child_process');
module.exports=async function passerelle(p,root){
  assert.ok(process.env.GODOT,'Indiquer le chemin du binaire Godot dans GODOT');
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo="fra"]');await p.click('#stGo');
  await p.waitForFunction(()=>window.__ev&&document.getElementById('mGo'),null,{timeout:120000});
  await p.click('#mGo');
  const essai=await p.ev(`(()=>{
    S.paused=true;
    const troupe=k=>S.armies.find(a=>a.side===k&&!a.dead&&!a.ship&&!a.g&&a.units.length);
    const a=troupe('fra'),d=troupe('esp');
    if(!a||!d)throw Error('Armées manquantes');
    d.x=a.x+1;d.y=a.y;
    // Réduire l'effectif de la rencontre aux capacités du démonstrateur.
    for(const u of [a,d])u.units=u.units.slice(0,15);
    S.cur={att:[a.id],def:[d.id],x:a.x+.5,y:a.y,node:nearestNode(a.x,a.y,()=>true).i};
    go3D(true);
    const cadre=$('battle3d');
    const paquet=JSON.parse(decodeURIComponent(cadre.src.split('#c=')[1]));
    cadre.remove();DIVE=null;
    window.__etatEssai=paquet.st;
    paquet.st={id:'essai-local-1607'};
    return paquet
  })()`);
  assert.equal(essai.v,2);
  assert.deepEqual(essai.b.pk,['fra','esp']);
  console.log('Rencontre',essai.b.title,essai.b.p.length,essai.b.e.length);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'bnw-'));
  try{
    const entree=path.join(dir,'entree.json'),sortie=path.join(dir,'retour.json');
    fs.writeFileSync(entree,JSON.stringify(essai));
    execFileSync(process.env.GODOT,['--headless','--path',path.join(root,'prototypes/godot1607'),'--',
      '--test','--input='+entree,'--output='+sortie],{timeout:60000,stdio:'inherit'});
    const data=JSON.parse(fs.readFileSync(sortie,'utf8'));
    assert.deepEqual(data.st,essai.st);
    const res=data.res;
    assert.equal(typeof res.win,'boolean');
    for(const k of ['p','e']){
      assert.ok(Array.isArray(res[k]));
      assert.equal(res[k].length,essai.b[k].length);
      res[k].forEach((n,i)=>assert.ok(Number.isSafeInteger(n)&&n>=0&&n<=essai.b[k][i].men))
    }
    const bilan=await p.evaluate(res=>{
      const st=window.__etatEssai;
      history.replaceState(null,'','#r='+encodeURIComponent(JSON.stringify({st,res})));
      return window.__ev(`(()=>{
        const origine=applyResult;let recu;
        applyResult=(b,r)=>{recu=r;return origine(b,r)};
        try{if(!readReturn()||S.cur)throw Error('Retour ignoré');return recu}
        finally{applyResult=origine}
      })()`)
    },res);
    assert.deepEqual(bilan,{attWin:res.win,A:res.p,D:res.e});
    assert.deepEqual(p.errs,[]);
    console.log('Retour de bataille validé',bilan)
  }finally{fs.rmSync(dir,{recursive:true,force:true})}
};
