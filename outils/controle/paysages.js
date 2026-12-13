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
  // Dessiner le port et le marché deux fois au même instant produit
  // les mêmes pixels. Le calendrier ne doit pas invalider les routes.
  const controle=await p.ev(`(()=>{
    const c=terroirs1607.toile(610,610);
    const ancien=ctx,jour=S.day,n=EDGES.length,m=BR.length;
    try{
      ctx=c.getContext('2d',{willReadFrequently:true});
      const tracer=(id,j)=>{
        const ville=N[NI[id]],{b,d}=paysage1607.etat(ville);
        S.day=j;
        ctx.setTransform(1,0,0,1,0,0);ctx.clearRect(0,0,c.width,c.height);
        ctx.translate(305,305);ctx.scale(3,3);
        campagne17.plan(ville,110,b,d,206);
        return c.toDataURL()
      };
      const a=tracer('naples',jour),b=tracer('naples',jour+2),d=tracer('naples',jour);
      const milan=tracer('milan',jour),hiver=tracer('bruxelles',301),ete=tracer('bruxelles',130);
      const marche=milan!==tracer('milan',jour+.16)&&milan===tracer('milan',jour);
      return [a===d,a!==b,a.length>20000,marche,hiver!==ete&&hiver===tracer('bruxelles',301),n===EDGES.length,m===BR.length]
    }finally{ctx=ancien;S.day=jour}
  })()`);
  assert.deepEqual(controle,[true,true,true,true,true,true,true]);
  await p.ev('centerOn(N[NI.cadix].x,N[NI.cadix].y,114);true');
  await p.waitForTimeout(2800);
  assert.ok(await p.ev(`(()=>{
    const a=S.armies.find(a=>a.g&&a.at===NI.cadix);
    return !!a&&pickArmy(...grpScr(a))===a
  })()`));
  await p.ev(`(()=>{const b=BR[BRI['cremone-milan-0']];centerOn(b.x,b.y,120)})()`);
  await p.waitForTimeout(3700);
  assert.ok(await p.ev(`(()=>{const b=BR[BRI['cremone-milan-0']];return pickBridge(...toScreen(b.x,b.y))===b})()`));
  await shot('pont');
  // Photographie isolée de la rade. Le trajet de test n'est jamais ajouté
  // à la partie. Même date, même dessin et aucune écriture dans le commerce.
  const mer=await p.ev(`(()=>{
    const v=view,g=ctx,t=S.day,aleatoire=Math.random;
    const c={id:15,k:'flota',side:ME(),P:[[11017,3349],[11023.1,3345.1],[11024.5,3344.2],[11028.3,3341.2]],t:8.92};
    [c.x,c.y,c.ang]=comPos(c);
    const avant=JSON.stringify([c,S.com,RIV[368],RIV[2787]]);
    try{
      const s=108;
      ctx=terroirs1607.toile(800,450).getContext('2d',{willReadFrequently:true});
      view={s,ox:400-c.x*s,oy:225-c.y*s};
      Math.random=()=>{throw Error('Le dessin maritime a consommé un tirage de la simulation')};
      const image=(j,convoi)=>{
        S.day=j;
        ctx.setTransform(1,0,0,1,0,0);ctx.clearRect(0,0,800,450);
        if(convoi)littoral19.commerce(ctx,c,s,400,225);
        else{
          ctx.setTransform(s,0,0,s,view.ox,view.oy);
          littoral19.houle(ctx,800,450,s)
        }
        return ctx.canvas.toDataURL()
      };
      const stable=flotte=>{
        const x=image(t,flotte),y=image(t+.081,flotte);
        return x!==y&&x===image(t,flotte)
      };
      const sorties=[368,2787,3730].every(k=>{
        const e=littoral19.embouchure(k);
        return e&&!landCtx.isPointInPath(landSmooth,e.X+e.nx*.48,e.Y+e.ny*.48)
      });
      return [sorties,stable(false),stable(true),avant===JSON.stringify([c,S.com,RIV[368],RIV[2787]])]
    }finally{Math.random=aleatoire;S.day=t;view=v;ctx=g}
  })()`);
  assert.deepEqual(mer,[true,true,true,true]);
  // Heure locale, commandes d'éclairage et rendu de la pluie sur un
  // canevas hors écran. Ces réglages doivent respecter le calendrier.
  const horloge=await p.ev('S.day');
  await p.click('#soleil20');
  await p.waitForSelector('#lumiere20');
  for(const [mode,h] of [['6.55',6.55],['12',12],['18.1',18.1],['22',22]]){
    await p.selectOption('#lumiere20',mode);
    const v=await p.ev('horizon20.ciel(11021,3339,110).heure');
    assert.equal(v,h)
  }
  await p.selectOption('#lumiere20','auto');
  await p.click('#soleil20');
  assert.equal(await p.ev('S.day'),horloge);
  const controleCiel=await p.ev(`(()=>{
    const ancien=ctx,vue=view,t=S.day,temps=S.nav.storms,aleatoire=Math.random;
    const meteo=JSON.stringify([S.com,S.nav.storms,S.speed,S.paused]);
    const n=N[NI.naples],s=108;
    try{
      Math.random=()=>{throw Error('Tirage de simulation pendant le rendu')};
      ctx=terroirs1607.toile(740,500).getContext('2d',{willReadFrequently:true});
      view={s,ox:370-n.x*s,oy:250-(n.y+1.6)*s};
      const photo=(heure,orage=false)=>{
        S.nav.storms=orage?[{x:n.x,y:n.y,r:45}]:[];
        horizon20.choisir(heure);
        ctx.setTransform(1,0,0,1,0,0);ctx.fillStyle='#528683';ctx.fillRect(0,0,740,500);
        horizon20.preparer(740,500,s);
        horizon20.fin(ctx,740,500,s);
        return ctx.canvas.toDataURL()
      };
      const jour=photo(12),aube=photo(6.55),nuit=photo(22),orage=photo(12,true);
      const stable=orage===photo(12,true);
      S.day=t+.003;
      const anime=orage!==photo(12,true);
      S.nav.storms=temps;
      return [new Set([jour,aube,nuit,orage]).size,stable,anime,
        meteo===JSON.stringify([S.com,S.nav.storms,S.speed,S.paused])]
    }finally{
      Math.random=aleatoire;ctx=ancien;view=vue;S.day=t;
      S.nav.storms=temps;horizon20.choisir(null)
    }
  })()`);
  assert.deepEqual(controleCiel,[4,true,true,true]);
  const campagne=await p.ev(`(()=>{
    const jour=S.day,storms=S.nav.storms,alea=Math.random;
    try{
      Math.random=()=>{throw Error('Tirage de simulation dans la météo locale')};
      horizon20.choisir(11.7);S.nav.storms=[];
      const b=BR.find(q=>q.id==='cremone-milan-0');
      const sol=j=>{S.day=j;return terres21.passage(b.x,b.y)};
      const a=sol(38.87),boue=sol(39.22),sec=sol(39.87);
      const retour=JSON.stringify(sol(39.22))===JSON.stringify(boue);
      const [plaine,vallee]=['milan','bilbao'].map(k=>{
        const n=N[NI[k]];return terres21.passage(n.x,n.y).creux
      });
      const champs=['Printemps','Été','Automne','Hiver'].map(k=>terroirs1607.textureCulture(0,k).toDataURL());
      return [a.grain>.7,boue.grain===0,boue.humid>.5,sec.humid<.1,retour,
        vallee>plaine, new Set(champs).size, boue.heure]
    }finally{S.day=jour;S.nav.storms=storms;Math.random=alea;horizon20.choisir(null)}
  })()`);
  assert.deepEqual(campagne,[true,true,true,true,true,true,4,11.7]);
  assert.deepEqual(p.errs,[]);
};
