'use strict';
// Compiler les données de carte de la campagne initiale. Aucun cliché de la vue.
// Les plans des bourgs sont les dessins transparents du jeu à leur taille au sol.
const {ouvrir,signature,sha}=require('./campagne.cjs');
const fs=require('node:fs'),path=require('node:path');
const cible=path.resolve(__dirname,'../donnees');
const carte=path.resolve(__dirname,'../../../carte/monde');
const ecrire=(nom,objet)=>fs.writeFileSync(path.join(cible,nom),objet);
const fichier=(nom,obj)=>ecrire(nom,JSON.stringify(obj));
function extraire(){
  const [lon,lat]=laeaI(N[NI.paris].x,N[NI.paris].y);
  const point=(x,y)=>{
    const [l,b]=laeaI(x,y);
    return [Math.round((l-lon)*NORD_X*1000)/1000,Math.round((lat-b)*NORD_Y*1000)/1000];
  };
  const connu=(x,y)=>exKnown(ME(),x,y);
  const dans=([x,y])=>x>-12350&&x<3900&&y>-3600&&y<11950;
  const ici=({x,y})=>dans(point(x,y))&&connu(x,y);
  const chemins=[];
  function tracer(lot,P,a=-1,b=-1){
    let ligne=[];
    function couper(){
      if(ligne.length>=4)chemins.push([lot,a,b,ligne]);
      ligne=[];
    }
    for(const [x,y] of P){
      const p=point(x,y);
      if(!dans(p)||!connu(x,y)||lot===8&&!landCtx.isPointInPath(landPath,x,y)){couper();continue}
      ligne.push(...p);
      if(ligne.length>=160){couper();ligne.push(...p)}
    }
    couper();
  }
  for(let k=0;k<RIVD.length;k++)tracer(RIVO[k],RIVD[k].P);
  for(const e of EDGES)if(['route','piste'].includes(e.type))
    tracer(e.type==='route'?6:7,e.cv||[N[e.a],N[e.b]].map(n=>[n.x,n.y]),e.a,e.b);
  for(const b of BORDER)tracer(8,b.pts,b.a,b.b);
  const villages=VIL.filter(ici).map(v=>{
    if(v.ch)tracer(9,v.ch);
    return [point(v.x,v.y),v.k,v.n,v.seed||v.id];
  });
  const cites=N.filter(n=>!n.col&&dans(point(n.x,n.y))).map(n=>({i:n.i,id:n.id,nom:n.n,p:point(n.x,n.y),
    rayon:paysage1607.rayon(n,1),region:n.reg||'',pays:ownerN(n.i),port:!!n.port,km:[n.x,n.y]}));
  const pays=Object.fromEntries(Object.entries(FAC).map(([k,f])=>[k,[f.n,...f.c]]));
  const noms=FACLAB.filter(ici).map(f=>[f.o,point(f.x,f.y),f.n]).sort((a,b)=>b[2]-a[2]);
  const toile=(w,h)=>Object.assign(document.createElement('canvas'),{width:w,height:h});
  const png=c=>c.toDataURL('image/png').split(',')[1];
  // Index de province sur 2 octets, terre sur le troisième. Les frontières et
  // les cours d'eau demeurent vectoriels jusqu'au dernier niveau de zoom.
  const carte=toile(3800,4900),g=carte.getContext('2d',{alpha:false});
  g.scale(1/3,1/3);g.fillStyle='#0000ff';g.fill(landPath);
  const zones=g.getImageData(0,0,3800,4900);
  g.clearRect(0,0,11400,14700);
  const code=j=>(j*7877)%251+1;
  for(const n of N)if(!n.col&&CELL[n.i]){
    const j=n.i+1;
    g.fillStyle='rgb('+(j%256)+','+(j>>8)+','+code(j)+')';
    g.fill(CELL[n.i].path);
  }
  // Un pixel anticrénelé entre deux polygones ne doit pas devenir un autre
  // pays. La composante de contrôle permet d'écarter les mélanges en lisière.
  const ids=g.getImageData(0,0,3800,4900).data;
  const lire=i=>{
    const j=ids[i]+256*ids[i+1];
    return !j||ids[i+2]===code(j)?j:-1;
  };
  for(let i=0;i<ids.length;i+=4){
    let j=lire(i);
    if(j<0)for(const d of [-4,4,-15200,15200,-8,8,-30400,30400]){
      j=lire(i+d);if(j>0)break;
    }
    if(j>0){zones.data[i]=j%256;zones.data[i+1]=j>>8}
  }
  g.putImageData(zones,0,0);
  // Végétation et marais du moteur à 1,5 km, pour l'Europe et les rives de
  // Méditerranée. Les détails visuels ne modifient jamais le coût du terrain.
  const foret=toile(3200,3456),fg=foret.getContext('2d'),biome=fg.createImageData(3200,3456);
  for(let b=0;b<3456;b++)for(let a=0;a<3200;a++){
    const x=6600+(a+.5)*1.5,y=(b+.5)*1.5,i=4*(b*3200+a);
    const t=terrainAt(x,y);
    biome.data[i]=t==='foret'?255:0;
    biome.data[i+1]=t==='marais'?255:0;
    biome.data[i+2]=t==='desert'?255:0;
    biome.data[i+3]=255;
  }
  fg.putImageData(biome,0,0);
  const connuCarte=toile(exW(),exH()),c=connuCarte.getContext('2d');
  c.fillStyle='#fff';
  for(let y=0;y<exH();y++)for(let x=0;x<exW();x++)
    if(connu((x+.5)*EX_G,(y+.5)*EX_G))c.fillRect(x,y,1,1);
  const arbres=toile(4*80,2*96),h=arbres.getContext('2d');
  for(let i=0;i<8;i++)paysage1607.arbre(h,(i%4)*80+40,i<4?80:176,23,i<4?'nord':'midi',i);
  window.planNatif=i=>{
    const n=N[i],{b,d}=paysage1607.etat(n),r=paysage1607.rayon(n,64);
    const c=toile(512,512),avant=ctx,orientation=nordRendu;
    try{
      ctx=c.getContext('2d');nordRendu=view;
      ctx.translate(256,256);ctx.scale(512/166,512/166);
      campagne17.plan(n,64,b,d,r);
      return png(c);
    } finally {ctx=avant;nordRendu=orientation}
  };
  return {chemins,villages,cites,pays,noms,proprietaires:N.map(n=>ownerN(n.i)),
    images:{foret:png(foret),provinces:png(carte),exploration:png(connuCarte),arbres:png(arbres)}};
}
// Grille complète, mer et enclaves comprises. Les séries conservent aussi
// les cases sans ville (-1) que la carte d'affichage ne représente pas.
function grilleProvinces(){
  const {G,gw,gh,lab}=TLAB,series=[];
  for(let i=0;i<lab.length;){
    let fin=i+1;
    while(fin<lab.length&&lab[fin]===lab[i])fin++;
    series.push(lab[i],fin-i);
    i=fin;
  }
  return {G,gw,gh,villes:N.filter(n=>!n.col).map(n=>[n.id,n.x,n.y]),series};
}
ouvrir(async({ev})=>{
  fs.mkdirSync(path.join(cible,'villes'),{recursive:true});
  fs.writeFileSync(path.join(cible,'.gdignore'),'');
  const grille=await ev('('+grilleProvinces+')()');
  grille.reseau=await ev('window.__export55');
  if(!grille.reseau)throw Error('Réseau non calculé');
  const somme=sha(JSON.stringify(grille));
  fichier('provinces55.json',{source:signature(process.env.BNW_MONDE),somme,grille});
  console.log('Provinces',grille.gw,grille.gh,grille.villes.length,somme);
  if(process.argv.includes('--provinces'))return;
  const {images,chemins,...index}=await ev('('+extraire+')()');
  for(const [nom,base] of Object.entries(images))ecrire(nom+'.png',Buffer.from(base,'base64'));
  fichier('monde.json',JSON.parse(fs.readFileSync(path.join(carte,'monde.json'),'utf8')));
  fichier('reperes.json',index);
  fichier('traces.json',chemins);
  console.log(chemins.length,'tracés',index.villages.length,'villages',index.cites.length,'villes');
  if(process.argv.includes("--sol"))return;
  for(const n of index.cites){
    const dessin=await ev('planNatif('+n.i+')');
    ecrire('villes/'+n.i+'.png',Buffer.from(dessin,'base64'));
    if(n.id==='paris')console.log('Paris',n);
  }
  console.log('Plans terminés');
},{exporter:true}).catch(e=>{console.error(e);process.exitCode=1});
