'use strict';
// Repères des écarts et motifs transparents, calculés une fois par édition.
// L’édition du joueur utilise son propre dossier de données hors ligne.
const {ouvrir}=require('./campagne.cjs');
const path=require('node:path'),fs=require('node:fs');
const cible=path.resolve(__dirname,'../donnees');

function decoder(){
  const ouestEurope=(lon,lat)=>lon>-11&&lon<30&&lat>=35&&lat<59;
  const [lon,lat]=laeaI(N[NI.paris].x,N[NI.paris].y);
  function point(x,y){
    const [l,b]=laeaI(x,y);
    return [(l-lon)*NORD_X,(lat-b)*NORD_Y];
  }
  const ici=([x,y])=>x>-2600&&x<3150&&y>-2200&&y<2050;
  const toile=(w,h)=>Object.assign(document.createElement('canvas'),{width:w,height:h});
  const png=c=>c.toDataURL('image/png').split(',')[1];
  // Même grille, tirages et exclusions que campagnes() dans 180-paysages.
  const pas=3.39, cases=new Map(), exemples=[], bourg=VIL.filter(v=>ouestEurope(...unprj(v.x,v.y)));
  for(let i=Math.floor(5100/pas);i<Math.ceil(11400/pas);i++){
    for(let j=0;j<Math.ceil(6500/pas);j++){
      const R=n=>hash(19*i+n*71,7*j+n*19);
      if(R(1)>.73)continue;
      const x=(i+.2+R(2)*.6)*pas,y=(j+.2+R(3)*.6)*pas;
      if(x>=11400||!landFast(x,y)||!exKnown(ME(),x,y))continue;
      const p=point(x,y);
      if(!ici(p)||Math.abs(unprj(x,y)[1])>62)continue;
      if(['foret','marais','montagne','desert'].includes(terrFast(x,y))||nearestVillage(x,y,2.5))continue;
      // Écarter les motifs qui déborderaient du rivage.
      if(!landFast(x-2,y)||!landFast(x+2,y)||!landFast(x,y-2)||!landFast(x,y+2))continue;
      const cle=p.map(t=>Math.floor(t/128)).join('/');
      if(!cases.has(cle))cases.set(cle,[]);
      cases.get(cle).push(...p);
      if(i%3===1&&j%5===1&&ouestEurope(...unprj(x,y)))exemples.push({x,y,k:'ecart',seed:Math.floor(R(12)*131071)});
    }
  }
  const index=[],fermes=[];
  for(const [cle,liste] of cases){
    index.push([...cle.split('/').map(Number),fermes.length/2,liste.length/2]);
    fermes.push(...liste);
  }
  const data=new Uint8Array(new Float32Array(fermes).buffer);
  let octets='';
  for(let i=0;i<data.length;i+=16384)octets+=String.fromCharCode(...data.subarray(i,i+16384));
  const ponts=BR.filter(b=>!b.sea&&ici(point(b.x,b.y))&&exKnown(ME(),b.x,b.y)).map(b=>{
    const p=point(b.x,b.y),fin=point(b.x+Math.cos(b.ang),b.y+Math.sin(b.ang));
    return [b.id,p,fin.map((q,i)=>q-p[i]),b.road==='route'||b.road==='via'];
  });
  function lot(n,m,cote,peindre){
    const c=toile(n*cote,m*cote);
    const avant=ctx,orientation=nordRendu,ancien={...view};
    try{
      ctx=c.getContext('2d');nordRendu=null;
      for(let i=0;i<n*m;i++){
        ctx.save();
        const x=(i%n+.5)*cote,y=(Math.floor(i/n)+.5)*cote;
        ctx.translate(x,y);ctx.beginPath();ctx.rect(-cote/2+2,-cote/2+2,cote-4,cote-4);ctx.clip();
        peindre(i,cote);
        ctx.restore();
      }
      return png(c);
    }finally{ctx=avant;nordRendu=orientation;Object.assign(view,ancien)}
  }
  const pieces=lot(8,4,384,(i,w)=>{
    const v=exemples[Math.floor((i+.5)*exemples.length/32)],s=w/6;
    if(!v)throw Error('Pas de cultures de référence.');
    view.s=s;view.ox=w/2-v.x*s;view.oy=w/2-v.y*s;
    ctx.scale(s,s);ctx.translate(-v.x,-v.y);
    if(i>=24)paysage1607.parcelles({...v,k:'ferme'},s);
    else paysage1607.parcelles(v,s);
    if(i%2===0&&i<24){
      const region=terroirs1607.region(...unprj(v.x,v.y));
      paysage1607.logis(ctx,v.x,v.y,.32,'ferme',region,i%4);
    }
  });
  const villages=lot(4,3,192,(i,w)=>{
    const type=['ferme','village','bourg'][Math.floor(i/4)];
    const a=bourg.filter(v=>type==='village'?!['ferme','bourg'].includes(v.k):v.k===type);
    const v={...(a.length?a:bourg)[i%(a.length||bourg.length)],k:type};
    ctx.scale(w/2,w/2);ctx.translate(-v.x,-v.y);paysage1607.village(v,64);
  });
  const passages=lot(2,1,192,(i,w)=>{
    ctx.scale(w/1.52,w/1.52);
    campagne17.pont(ctx,{road:i===1?'route':'piste',ang:0},.485,.125);
  });
  return {index,ponts,images:{pieces,villages,passages},fermes:btoa(octets)};
}

ouvrir(async({ev})=>{
  fs.mkdirSync(cible,{recursive:true});
  const {index,ponts,images,fermes}=await ev('('+decoder+')()');
  if(!index.length||!ponts.length||!fermes.length)throw Error('Données manquantes');
  for(const [nom,base] of Object.entries(images))fs.writeFileSync(path.join(cible,nom+'.png'),Buffer.from(base,'base64'));
  const b=Buffer.from(fermes,'base64');
  fs.writeFileSync(path.join(cible,'fermes.dat'),b);
  fs.writeFileSync(path.join(cible,'terroirs.json'),JSON.stringify({index,ponts}));
  console.log(b.length/8,'écarts',index.length,'secteurs',ponts.length,'ponts');
},{terroirs:true}).catch(e=>{console.error(e);process.exitCode=1});
