'use strict';
const {ouvrir,sortie}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const fs=require('node:fs'),path=require('node:path');
const dir=path.resolve(__dirname,'../atlas');
const debut=Date.now();
async function placer(ev,id,s) {
  await ev(`centerOn(N[NI.${id}].x,N[NI.${id}].y,${s});reveillerCarte();true`);
  await ev(`new Promise((ok,ko)=>{
    const t=performance.now();let pret=null;
    function suite(){
      const c=cameraCarte,now=performance.now();
      if(c.erreurs||c.secours||now-t>20000)return ko(Error('Terrain incomplet'));
      if(c.rapide||c.fondu||c.incomplete||c.lot||c.voileFin||c.raccord||c.reprise||MD_DIRTY.length)pret=null;
      else if(!pret)pret=now;
      if(pret&&now-pret>650&&now-t>1200)return ok(true);
      requestAnimationFrame(suite)
    }
    requestAnimationFrame(suite)
  })`);
}
ouvrir(async api=>{
  const {page,ev}=api;
  const jouer=await connecter(api);
  const initial=await jouer({type:'init'});
  console.log(initial.unites.filter(a=>a.commandable),initial.lieux.length);
  fs.mkdirSync(dir,{recursive:true});
  fs.mkdirSync(sortie,{recursive:true});
  fs.writeFileSync(path.join(dir,'depart.json'),JSON.stringify(initial));
  for(const s of [.38,3,64]){
    await placer(ev,'paris',s);
    await page.screenshot({path:path.join(sortie,'avant-'+s+'.png')});
  }
  // Garder le terrain et les constructions. Retirer les couches refaites par Godot.
  await ev(`drawDynamic=()=>{};dessinerNomsVilles=()=>{};nomsVillages=()=>{};
    echelles1607.capitales=()=>{};horizon20.pluie=()=>{};nomsLointains=()=>{};
    territoryDirty=true;true`);
  const couches=[];
  for(const [id,niveaux] of Object.entries({paris:[.38,.72,1.5,3,6,12,24,48,64],
    rouen:[6,12,24,48,64],lyon:[1.5,3,6,12,24,48,64]})){
    for(const s of niveaux){
      await placer(ev,id,s);
      const nom=id+'-'+s+'.jpg';
      const base64=await ev('draw();cv.toDataURL("image/jpeg",.95).split(",")[1]');
      fs.writeFileSync(path.join(dir,nom),Buffer.from(base64,'base64'));
      couches.push({nom,s,p:initial.lieux.find(l=>l.id===id).p});
      console.log(nom,Math.round((Date.now()-debut)/1000));
    }
  }
  fs.writeFileSync(path.join(dir,'sol.json'),JSON.stringify(couches.sort((a,b)=>a.s-b.s)));
}).catch(e=>{console.error(e);process.exitCode=1});
