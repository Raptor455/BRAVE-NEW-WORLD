'use strict';
// Contrôle étendu hors ligne, campagne du 1er mars 1607.
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
if(process.env.BNW_PROFIL_ISOLE!=='oui')throw Error('Profil isolé obligatoire');
const texte=fs.readFileSync(path.join(__dirname,'../lieux180.gd'),'utf8');
const lignes=texte.split('const LIEUX := [')[1].split(/\r?\n\]/)[0].trim().replace(/,\s*$/,'');
const lieux=JSON.parse('['+lignes+']').filter(l=>l[6]!=='chef');
assert.equal(new Set(lieux.map(l=>l[0])).size,131);
ouvrir(async api=>{
  const cmd=await connecter(api);
  await api.ev('passerEnGodot(true,true);true');
  await cmd({type:'init'});
  await cmd({type:'depart',pays:'fra',mode:'couronne',difficulte:'normal'});
  let ordre;
  for(const [localite,nom,x,y] of lieux){
    const point=[(x-2.35)*90,(48.86-y)*111.195];
    const req={type:'apercu',id:1,vers:'',point,zoom:8,localite};
    const {prevu,refus}=await cmd(req);
    assert.ok(prevu?.route?.length,nom+' '+refus);
    assert.equal(prevu.localite,localite);
    const [u,v]=prevu.route.at(-1);
    assert.ok(Math.hypot(u-point[0],v-point[1])<.2,nom);
    if(localite==='cherbourg')ordre={...req,type:'ordre',jour:prevu.jour};
  }
  assert.ok(ordre);
  const resultat=await cmd(ordre);
  assert.equal(resultat.ordre?.localite,'cherbourg',resultat.refus);
  const ecart=await api.ev('(()=>{const a=S.armies.find(u=>u.id===1),p=a.legs.at(-1),[x,y]=laeaF(-1.622,49.638);return Math.hypot(x-p.x,y-p.y)})()');
  assert.ok(ecart<.2,String(ecart));
  console.log(lieux.length,'aperçus, terminus vérifiés et ordre de marche vers Cherbourg confirmé');
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
