'use strict';
// Contrôle de la projection et du tri sur le Pô et sur l’Aufide (V16).
// Node + Playwright, comme controle.js. CONTROLE_LIB permet le test hors ligne.
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm');
const assert=require('node:assert/strict'),{chromium}=require('playwright');
const root=path.resolve(__dirname,'../..');
const src=fs.readFileSync(path.join(root,'src/bataille/013-bataille-2d.part'),'utf8');
const directions={};
vm.runInNewContext(src.slice(src.indexOf('  function cap1607('),src.indexOf('  const vues1607=')),directions);
for(const [z,n] of [[42,16],[86,32],[137,128]]){
  const etats=new Set();
  for(let j=-256;j<256;j++){
    const a=j*Math.PI/128,t=directions.direction1607(a,z);
    const v=t.vue*Math.PI/8;
    assert.ok(Math.abs(Math.sin(v)-Math.sin(a))<=Math.PI/n+1e-8);
    assert.ok(Math.abs(t.face*Math.cos(v)-Math.cos(a))<=Math.PI/n+1e-8);
    etats.add(t.face+'_'+t.vue)
  }
  assert.equal(etats.size,n)
}
async function verifier(){
  const charge=JSON.parse(fs.readFileSync(path.join(root,'prototypes/godot1607/exercice.json')));
  charge.t=JSON.parse(fs.readFileSync(path.join(root,'outils/banc/terrains.json')))['Pô'].t;
  Object.assign(charge.b,{desc:'Contrôle des décors',enemy:'Espagne',terrain:charge.t.ter});
  let html=fs.readFileSync(path.join(root,'bataille.html'),'utf8');
  const i=html.lastIndexOf('/* ================= BOUCLE');
  assert.ok(i>0);
  html=(html.slice(0,i)+'window.__ev=c=>eval(c);\n'+html.slice(i))
    .replace('function buildMini(){const [a,b,c,d]=SOL.box','window.__tuiles=SOL;function buildMini(){const [a,b,c,d]=SOL.box')
    .replace('  function intercaler(g,q){','  window.__essai16=()=>({vent:visibles.reduce((t,o)=>t+(o.brise||0),0),gens:visibles.filter(o=>o.im.width===84&&o.im.height===116).length});function intercaler(g,q){')
    .replace('const reactions1607=new WeakMap();','window.__plan={scr,unscr};const reactions1607=new WeakMap();');
  const b=await chromium.launch({headless:true});
  try{
    const p=await b.newPage({viewport:{width:1180,height:760}});
    const erreurs=[];
    p.on('pageerror',e=>erreurs.push(e.message));
    await p.route('**/*',r=>{
      const url=r.request().url();
      if(url.startsWith('http://localhost/bataille.html'))return r.fulfill({body:html,contentType:'text/html'});
      if(url.endsWith('/three.min.js')){
        const lib=process.env.CONTROLE_LIB;
        if(!lib)return r.continue();
        const dossier=fs.readdirSync(lib).find(n=>n.startsWith('three'));
        return r.fulfill({path:path.join(lib,dossier,'package/build/three.min.js')})
      }
      return r.abort()
    });
    await p.goto('http://localhost/bataille.html?banc=1#c='+encodeURIComponent(JSON.stringify(charge)));
    await p.waitForFunction(()=>window.__bellum?.units.length&&window.__tuiles);
    const ev=c=>p.evaluate(c=>window.__ev(c),c);
    const troupes='units.map(u=>[u.x,u.y,u.ang,u.men])';
    const depart=await ev('begin();paused=true;'+troupes);
    async function vue(yaw,inc,zoom,oblique){
      await ev(`cam.tx=480;cam.ty=260;cam.yaw=${yaw};cam.dist=${zoom};
        $('cAngle').value=${inc};$('cRelief').setAttribute('aria-pressed','${oblique}');
        $('cAngle').dispatchEvent(new Event('input'));updateCamera();renderer.render(scene,camera);true`);
      await p.waitForFunction(()=>!window.__tuiles.pending,null,{timeout:60000});
      const bilan=await ev(`(()=>{
        renderer.render(scene,camera);
        const tous=decor1607.lots.flat(),cles=tous.map(o=>o.genre+'/'+o.x+'/'+o.y);
        const q=__plan.unscr(...__plan.scr(470,271));
        return {n:tous.length,uniques:new Set(cles).size,erreur:window.__solErr?.message,
          maisons:tous.filter(o=>o.genre==='maison'&&o.image).length,
          puits:tous.filter(o=>o.genre==='puits').length,
          valides:tous.every(o=>Number.isFinite(o.x+o.y)),ecart:Math.hypot(q.x-470,q.y-271),
          tuiles:__tuiles.CACHE.size}
      })()`);
      assert.equal(bilan.erreur,undefined);assert.ok(bilan.valides);
      assert.ok(bilan.ecart<1e-7);assert.ok(bilan.tuiles<=90);
      if(oblique&&zoom<200){
        assert.ok(bilan.maisons>=2);assert.ok(bilan.puits>=1);
        assert.equal(bilan.n,bilan.uniques,'ancre dupliquée');
      }else assert.equal(bilan.n,0);
      return bilan
    }
    const premier=await vue(.27,38,78,true);
    await vue(-1.61,30,94,true);await vue(2.21,70,130,true);
    await vue(.27,38,78,false);await vue(.27,38,670,true);
    const retour=await vue(.27,38,78,true);
    assert.equal(premier.n,retour.n);
    assert.deepEqual(await ev(troupes),depart);assert.deepEqual(erreurs,[]);
    console.log('OK · 16/32/128 orientations, 6 vues, ancrages uniques, retour au plan, caméra et armées stables')
    // Vérifier aussi un village. L'état des parcelles et les graines ne
    // doivent dépendre ni de l'ordre des tuiles, ni du premier angle de vue.
    charge.t=JSON.parse(fs.readFileSync(path.join(root,'outils/banc/terrains.json')))['Aufide'].t;
    await p.goto('http://localhost/bataille.html?banc=1&essai=village#c='+encodeURIComponent(JSON.stringify(charge)));
    await p.waitForFunction(()=>window.__bellum?.units.length&&window.__tuiles?.VIL);
    await ev("begin();paused=true;cam.tx=-68;cam.ty=1354;cam.dist=124;cam.yaw=-.4;updateCamera();renderer.render(scene,camera);true");
    async function bourg(){
      await p.waitForFunction(()=>!window.__tuiles.pending,null,{timeout:60000});
      const r=await ev(`(()=>{
        renderer.render(scene,camera);
        const v=__tuiles.VIL,tous=decor1607.lots.flat(),H=tous.filter(o=>o.genre==='maison');
        const etats=H.map(o=>[o.style,o.graine,o.x,o.y]).sort();
        const parcelles=__tuiles.PAR.filter(o=>Math.hypot(o.b[0]-v.x,o.b[1]-v.y)<110);
        return {etats,types:new Set(H.map(o=>o.style)).size,nb:v.H.length,clotures:tous.filter(o=>o.genre==='cloture').length,
          bornes:v.jardins.every(q=>roadDist(q.x,q.y)>5),champs:parcelles.length,erreur:window.__solErr?.message,
          temple:H.filter(o=>o.style==='chapelle').length,marche:tous.filter(o=>o.genre==='etal').length,
          valides:H.every(o=>o.image?.im.width>0&&Number.isFinite(o.image.base))}
      })()`);
      assert.equal(r.erreur,undefined);assert.ok(r.valides);assert.ok(r.bornes);
      assert.equal(r.etats.length,r.nb);assert.equal(r.temple,1);
      assert.ok(r.types>=7&&r.clotures>0&&r.marche>=1&&r.champs>0);
      return r
    }
    const debut=await bourg();
    await ev('cam.yaw=2.68;cam.dist=147;updateCamera();renderer.render(scene,camera);true');
    const fin=await bourg();
    assert.deepEqual(debut.etats,fin.etats);assert.deepEqual(erreurs,[]);
    console.log('OK · Aufide,',fin.nb,'bâtiments,',fin.types,'styles,',fin.champs,'parcelles proches, marché, jardins et rotation');
    const vie=await ev(`(()=>{
      const [x,y]=__tuiles.VIL.H.find(o=>o[6]==='chapelle');
      const vue=()=>{
        renderer.render(scene,camera);
        const sujets=__essai16();
        const o=decor1607.lots.flat().find(q=>q.genre==='maison'&&q.style==='chapelle');
        return {u:o.usure,vent:sujets.vent,gens:sujets.gens}
      };
      const debut=vue(),pause=vue();
      time+=1.5;const marche=vue();
      const degats=[];
      for(let i=0;i<4;i++){decor1607.impact(x,y);degats.push(vue().u)}
      time+=10;const repli=vue();
      decor1607.reset();const fin=vue();
      const R=terroirs1607.region;
      return {debut,pause,marche,degats,repli,fin,
        regions:[R(4.35,50.85),R(-.34,49.18),R(9.19,45.46),R(undefined,49.9)],
        identique:terroirs1607.textureCulture(2,'Été')===terroirs1607.textureCulture(2,'Été'),
        saisons:terroirs1607.textureCulture(2,'Été')!==terroirs1607.textureCulture(2,'Hiver')}
    })()`);
    assert.deepEqual(vie.debut,vie.pause);
    assert.notEqual(vie.debut.vent,vie.marche.vent);
    assert.ok(vie.debut.gens>0);assert.equal(vie.repli.gens,0);
    assert.deepEqual(vie.degats,[1,2,3,3]);assert.equal(vie.fin.u,0);
    assert.deepEqual(vie.regions,['flandres','manche','midi','centre']);
    assert.ok(vie.identique&&vie.saisons);assert.deepEqual(erreurs,[]);
    console.log('OK · V16, trois familles et repli neutre, textures saisonnières, vent, pause,',vie.debut.gens,'habitants, mise à couvert, trois niveaux de dégâts et remise à zéro');
    // Une bataille autonome conserve ses réglages. Avec un ciel hérité,
    // contrôler aussi le retour au cycle de campagne et les fenêtres.
    charge.t.site={v:1,season:'Été',seed:0,lat:50.85,lon:4.35,
      ciel:{heure:22,nuit:1,humid:.72,creux:.6,nuages:.82,grain:.7}};
    await p.goto('http://localhost/bataille.html?banc=1&essai=pluie#c='+encodeURIComponent(JSON.stringify(charge)));
    await p.waitForFunction(()=>window.__bellum?.units.length&&window.__tuiles?.VIL);
    await ev("begin();paused=true;cam.tx=-68;cam.ty=1354;cam.dist=124;cam.yaw=-.4;updateCamera();renderer.render(scene,camera);true");
    await p.waitForFunction(()=>!window.__tuiles.pending,null,{timeout:60000});
    const avant=await ev(troupes);
    assert.equal(await ev("$('cMeteo').value"),'pluie');
    const feux=()=>ev("renderer.render(scene,camera);decor1607.lots.flat().reduce((n,o)=>n+(o.image?.feux?.length||0),0)");
    const nuit=await feux();assert.ok(nuit>0);
    for(const k of [1,2,3,0]){
      assert.equal(await ev("$('cHeure').click();+$('cHeure').value"),k);
      assert.equal(await feux(),k?0:nuit)
    }
    assert.deepEqual(await ev(troupes),avant);
    assert.deepEqual(erreurs,[]);
    console.log('OK · V21, pluie, nuit, retour au ciel de campagne et stabilité des unités');
  }finally{await b.close()}
}
verifier().catch(e=>{console.error(e);process.exitCode=1})
