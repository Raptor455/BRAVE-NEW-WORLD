'use strict';
// Décor peint déterministe, prairie de la revue et bâtiments et végétation communs de la version web.
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
(async()=>{
 const b=await chromium.launch({headless:true});
 try{
 const page=await b.newPage({offline:true});
 const terroirs=path.resolve(__dirname,'../../../src/commun/terroirs-1607.part');
 await page.addScriptTag({content:fs.readFileSync(terroirs,'utf8')});
 // Charger les dessinateurs du dépôt sans initialiser la simulation web.
 const lire=nom=>fs.readFileSync(path.resolve(__dirname,'../../../src',nom+'.part'),'utf8');
 function extrait(src,debut,fin){
   const i=src.indexOf(debut),j=src.indexOf(fin,i+debut.length);
   if(i<0||j<=i)throw Error('Bloc de dessin BNW introuvable : '+debut);
   return src.slice(i,j);
 }
 const champ=lire('bataille/023-batailles-rangees-champ-genere-fil-conce');
 await page.addScriptTag({content:lire('bataille/022-cultures-1607')});
 const ailes=await page.evaluate(()=>{
   const c=document.createElement('canvas');c.width=1980;c.height=1728;
   const g=c.getContext('2d');
   for(let i=0;i<24;i++)g.drawImage(cultures1607.moulin(i),330*(i%6),432*Math.floor(i/6));
   return c.toDataURL().split(',')[1];
 });
 fs.writeFileSync(path.join(process.env.BNW_MESURES,'moulin08.png'),Buffer.from(ailes,'base64'));
 const dessin=[
   extrait(lire('commun/figurines-1607'),'function rond(g,color','return {pol,trait,rond}'),
   extrait(lire('campagne/181-territoires-1607'),'function riviere(g,w,z)','function pont(g,b,L,W)'),
   extrait(champ,'function patine(g,x,y,r,t)','// Petites couronnes'),
   extrait(champ,'function potager(g,j,S)','function peindreVillage('),
   extrait(lire('commun/figurines-1607'),'function pol(g,color','function rond(g,color'),
   extrait(lire('campagne/181-territoires-1607'),'function pont(g,b,L,W)','function bosquets('),
   extrait(lire('bataille/003-terrain-hauteur-couleurs'),'function hash(x,y)','const riverX='),
   extrait(champ,'const hs=(a,b)=>hash','// bois : seaux'),
   extrait(champ,'let BASE=null','/* parcelles :'),
   extrait(champ,'function buildGrain()','/* une tuile :'),
   extrait(champ,'function detailsPrairie(','function cultiver('),
   extrait(champ,'function smooth(p,P)','function build()')
 ].join('\n');
 await page.addScriptTag({content:`
 function paysageWeb(stream,bois,champs){
   const {sin,cos}=Math,CT={site:{humid:.18},f:{cx:71,cy:130}},site=CT.site;
   const winter=false,autumn=false,spring=true,pays='centre',profil=null;
   const K=1,GS=4,GX0=0,GY0=0,GNX=401,GNY=226,HG=new Float32Array(GNX*GNY);
   const inMarsh=()=>false,seaAt=()=>false,mtn=()=>0,rivD=(x,y)=>Math.abs(stream(y)-x)-15;
   const inFo=(x,y)=>bois.reduce((m,[u,v,n,w,h])=>Math.max(m,1-Math.hypot((x-u)/w,(y-v)/h)),0);
   const inPar=(x,y)=>champs.find(([u,v,a])=>{
     const i=(x-u)*cos(a)+(y-v)*sin(a),j=(y-v)*cos(a)-(x-u)*sin(a);
     return i>=-124&&i<248&&j>=-76&&j<152;
   });
   let GRAIN;
   ${dessin}
   // Vallée fictive. Conserver la pente douce des prés au bord de l'eau.
   const bosses=[[505,336,33,166,86],[1128,197,24,180,95],[275,560,22,105,80],
     [1060,673,32,130,105],[1341,570,22,170,72],[124,189,18,99,115]];
   for(let j=0;j<GNY;j++)for(let i=0;i<GNX;i++){
     const x=i*GS,y=j*GS,d=Math.max(0,rivD(x,y)),f=1-Math.exp(-d/64);
     let z=6+13*fbm(x*.009,y*.009)+3*vnoise(x*.022+8,y*.022);
     for(const [u,v,h,w,b] of bosses)z+=h*Math.exp(-(((x-u)/w)**2+((y-v)/b)**2));
     HG[i+j*GNX]=z*f;
   }
   buildBase();buildGrain();
   return {potager,riviere,hx,BASE,GRAIN,smooth,ornieres,pont,detailsPrairie};
 }`});
 const bits=await page.evaluate(async input=>{
  const c=document.createElement('canvas');c.width=4800;c.height=2700;
  const g=c.getContext('2d');g.scale(3,3);
  const im=new Image();im.src='data:image/png;base64,'+input;await im.decode();
  const champs=[[50,130,.29],[1470,60,-.32],[170,777,-.24],[1450,760,.35],[1060,46,.18]];
  const bois=[[76,424,255,100,260],[393,75,180,173,55],[1423,93,190,154,74],[1552,505,245,85,209],[482,824,178,215,60],[1160,815,208,190,50],[925,138,75,58,61]];
  const stream=y=>800+20*Math.sin((y-450)*.016)+10*Math.sin((y-450)*.033);
  const web=paysageWeb(stream,bois,champs);
  g.drawImage(web.BASE,-2,-2,1604,904);
  g.save();g.globalCompositeOperation='soft-light';g.globalAlpha=.57;
  g.drawImage(im,0,0,1600,900);
  g.restore();
  const ville=document.createElement('canvas');
  ville.width=c.width;ville.height=c.height;
  const urb=ville.getContext('2d');urb.scale(3,3);
  let seed=160707;
  const r=()=>((seed=Math.imul(seed,1664525)+1013904223>>>0)/4294967296);
  const dot=(x,y,a,b,col)=>{g.fillStyle=col;g.beginPath();g.ellipse(x,y,a,b,0,0,7);g.fill()};
  const path=(pts,col,w=0)=>{
    g.beginPath();for(let i=0;i<pts.length;i+=2)g.lineTo(pts[i],pts[i+1]);
    if(w){g.lineWidth=w;g.strokeStyle=col;g.stroke()}else{g.fillStyle=col;g.fill()}
  };
  const haze=(x,y,w,h,col)=>{
    g.save();g.translate(x,y);g.scale(w,h);
    let t=g.createRadialGradient(0,0,0,0,0,1);t.addColorStop(0,col);t.addColorStop(1,col.slice(0,7)+'00');
    g.fillStyle=t;g.fillRect(-1,-1,2,2);g.restore();
  };
  for(let i=0;i<75;i++){
    const x=r()*1600,y=r()*900;
    haze(x,y,70+r()*150,40+r()*60,'#37432347');haze(x-32,y-42,100,60,'#efd77748');
  }
  const botanique=terroirs1607.hasard(16070301),lisiere=[];
  for(const [x,y,a] of champs){
    g.save();g.translate(x,y);g.rotate(a);
    for(let j=-1;j<=1;j++)for(let k=-1;k<=1;k++){
      const u=j*124,v=k*76;
      const culture=terroirs1607.textureCulture([4,1,0,3][r()*4|0],'Printemps');
      g.globalAlpha=.69;
      g.drawImage(culture,u,v,121,73);
      g.globalAlpha=1;
      if(k!==0)for(let l=0;l<120;l+=4){
        if(botanique()<.16)continue;
        const dx=u+l,dy=v+74+botanique()*1.4;
        lisiere.push([x+dx*Math.cos(a)-dy*Math.sin(a),y+dx*Math.sin(a)+dy*Math.cos(a),.27+botanique()*.24,'haie']);
      }
    }
    g.restore();
  }
  g.save();
  g.globalCompositeOperation='soft-light';g.globalAlpha=.39;
  g.drawImage(web.BASE,-2,-2,1604,904);
  g.restore();
  g.save();g.scale(.5,.5);
  g.fillStyle=g.createPattern(web.GRAIN,'repeat');g.globalAlpha=.69;
  g.fillRect(0,0,3200,1800);g.restore();
  web.detailsPrairie(g,4,0,0,1600,900);
  const road=x=>450-0.094*(x-800)+16*Math.sin((x-800)*.009);
  let water=[],lane=[];
  for(let y=0;y<=900;y+=2)water.push(stream(y)+r(),y);
  for(let x=0;x<=1600;x+=3)lane.push(x,road(x)+r());
  g.lineJoin='round';
  const chemins=[[541,-30,601,70,646,108,710,119,stream(169)-36,169,stream(169),169,862,169,915,179,1008,141,1039,66,1084,-10],[852,67,860,111,856,151,854,194,894,227],[975,155,919,150,904,192,896,223],[842,452,849,411,866,315,893,220,870,130,831,0],[727,900,760,692,740,557,752,466,760,448]];
  // Superpositions de terre et doubles ornières des routes du jeu web.
  for(const pts of [...chemins,lane]){
    const large=pts===lane, w=large?5:3.6, echelle=large?2.15:1.67;
    const P=[];
    for(let i=0;i<pts.length-2;i+=2){
      const x=pts[i],y=pts[i+1],dx=pts[i+2]-x,dy=pts[i+3]-y;
      const n=Math.ceil(Math.hypot(dx,dy)/7);
      for(let j=0;j<n;j++)P.push([(x+dx*j/n)/echelle,(y+dy*j/n)/echelle]);
    }
    P.push([pts.at(-2)/echelle,pts.at(-1)/echelle]);
    g.save();g.lineCap='round';g.scale(echelle,echelle);
    g.beginPath();web.smooth(P,g);
    for(const [ep,col] of [[w+5.8,'#83573028'],[w+2.6,'#ab8b5572'],[w+1.4,'#70482545'],[w,'#c6b086']]){
      g.lineWidth=ep;g.strokeStyle=col;g.stroke();
    }
    web.ornieres(g,P,w);
    g.save();
    // Le même grain de terre fond les traces dans la chaussée.
    g.globalAlpha=.38;
    g.strokeStyle=g.createPattern(web.GRAIN,'repeat');
    g.lineWidth=w;
    g.stroke();
    g.restore();
    g.restore();
  }
  // Garder la suite pseudo-aléatoire du décor validé pour les bois et les berges.
  for(let x=0;x<1600;x+=.32){r();r();r();r();r()}
  // Le tracé suit le même axe que les reflets et les ponts de la revue.
  g.save();g.scale(42,42);g.lineJoin='round';g.lineCap='round';g.beginPath();
  for(let i=0;i<water.length;i+=2)g.lineTo(water[i]/42,water[i+1]/42);
  web.riviere(g,27/42,.026);
  g.restore();
  for(const cote of [-1,1])for(let i=0;i<1800;i++){
    const y=i*.5,t=web.hx(i,15,cote),v=Math.sin(y*.087+cote)+.6*Math.cos(y*.19);
    if(v<.18)continue;
    const x=stream(y)+cote*(14+t*4-v*1.55);
    dot(x,y,1.1+t,.64,t<.43?'#394c3e70':'#d6ba8299');
    if(t>.75)path([x,y,x+.3,y-v*2.7],'#7e833b',.42);
  }
  for(let i=0;i<1700;i++){
    let y=r()*900,x=stream(y)+r()*24-12;
    dot(x,y,.25+2*r(),.15+r()*.4,i%3?'#bde8c845':'#1e454e50');
  }
  for(let i=0;i<25000;i++){
    let x=r()*1600,y=r()*900;
    if(Math.abs(x-stream(y))>17)dot(x,y,.3+r(),.18+r()*.35,i%2?'#433b252e':'#ffe19a35');
  }
  for(let i=0;i<6;i++){
    const y=142+i*9;
    haze(870,y,39,16,'#b391652c');
  }
  for(let j=0;j<3200;j++){
    const y=r()*900,x=stream(y)+(13+r()*5)*(r()<.5?1:-1);
    dot(x,y,1.5,.8,'#2f331d90');
    dot(x,y-.55,1,.65,j%5?'#929149':'#d6be8d');
    if(j%3===0)path([x,y,x+.8,y-1-r()*2],'#657132',.46);
  }
  for(const [x,y,road,ang,L,W] of [[800,450,'route',.048,30,13],[stream(169),169,'piste',0,27,10]]){
    g.save();g.translate(x,y);g.rotate(ang);
    // Raccorder le tablier à la chaussée sans les bouts arrondis du symbole de carte.
    g.beginPath();g.rect(-L-1,-W,L*2+2,3*W);g.clip();
    web.pont(g,{road,ang},L,W);g.restore();
    for(let i=0;i<85;i++){r();r()}
  }
  // Dessins du jeu web, projection des décors 1607 à la même inclinaison que le bourg.
  // Le tirage des essences est indépendant des maisons et des positions du terrain.
  function tree(x,y,s,genre){
    const ton=botanique(),haie=genre==='haie',pin=genre==='pin';
    const im=terroirs1607.feuillage({genre,ton,saison:'vert',carte:true});
    const rayon=s*(haie?5.7:7.1);
    const ample=haie?Math.sin(ton*29):0;
    const haut=haie?1.44:pin?4.4:genre==='pommier'?2.23:3.3;
    const w=(2.3+.37*ample)*rayon,h=rayon*(haut*(.86+.28*ton-.11*ample)*.8+1.22*.60);
    dot(x-rayon*.52,y+rayon*.1,rayon*1.12,rayon*.42,'#211d1659');
    g.drawImage(im,x-w*.5,y-h*.97,w,h);
  }
  const trees=[];
  for(const [x,y,n,w,h] of bois){
    for(let j=0;j<n;j++){
      const a=r()*6.28,f=Math.sqrt(r());
      trees.push([x+w*Math.sin(a)*f,y+h*Math.cos(a)*f,.5+r()*.96]);
    }
  }
  for(let i=0;i<310;i++){
    const y=r()*900;
    if(Math.abs(y-450)>22&&Math.abs(y-169)>20)trees.push([stream(y)+(r()<.5?-1:1)*(17+r()*7),y,.12+r()*.42]);
  }

  // Même projection et mêmes matériaux que les villages de campagne 1607.
  // Les lots sont ordonnés du fond vers le premier plan, sans toucher à la simulation.
  const soleil={x:-.59,y:.38,direction:-1,ambiance:'jour'},p=.60;
  const lots=[
    [866,101,'maison',.29],[885,106,'grange',.29],[911,107,'logis',-.34],
    [875,122,'colombage',.35],[896,126,'maison',.35],[917,123,'ferme',-.34],
    [932,133,'chaumiere',-.35],[850,142,'logis',-.27],
    [901,154,'chapelle',-.37],[931,159,'maison',.24],[947,163,'grange',.24],
    [845,193,'ferme',.25],[872,190,'maison',.25],[923,185,'colombage',-.36],
    [938,191,'maison',-.36],[899,197,'halle',.28],[854,212,'chaumiere',.37],
    [879,213,'grange',.37],[913,214,'maison',-.32],[877,226,'ferme',.30],
    [710,726,'ferme',-.32],[729,732,'grange',-.32],[706,748,'chaumiere',.32],
    [723,754,'maison',.32]
  ];
  // Épargner les chemins, les bâtiments et les deux sorties de pont.
  function surChemin(x,y,marge){
    for(const pts of chemins)for(let i=2;i<pts.length;i+=2){
      const a=x-pts[i-2],b=y-pts[i-1],u=pts[i]-pts[i-2],v=pts[i+1]-pts[i-1];
      const t=Math.max(0,Math.min(1,(a*u+b*v)/(u*u+v*v)));
      if(Math.hypot(a-t*u,b-t*v)<9+marge)return true;
    }
    return false;
  }
  const libre=(x,y,marge)=>!surChemin(x,y,marge)&&Math.abs(y-road(x))>10+marge &&
    Math.abs(x-stream(y))>14+marge &&
    !(Math.abs(y-169)<14+marge && x>735 && x<955) &&
    !lots.some(([u,v])=>Math.abs(x-u)<10+marge && Math.abs(y-v)<7+marge);
  const decor=[];
  for(const [x,y,s] of trees){
    const rive=s<.55&&Math.abs(x-stream(y))<28;
    if(!libre(x,y,rive?1:4*s))continue;
    const genre=rive?(botanique()<.72?'haie':'f'):botanique()<.12?'pin':'f';
    decor.push([x,y,s,genre]);
  }
  // Bosquets discontinus en retrait des deux rives.
  for(let y=38;y<880;y+=8)for(const cote of [-1,1]){
    if(Math.sin(.055*y+cote*1.7)<.12)continue;
    const x=stream(y)+cote*(22+botanique()*5);
    if(libre(x,y,4))decor.push([x,y,.46+botanique()*.37,botanique()<.56?'haie':'f']);
  }
  for(const t of lisiere)if(libre(t[0],t[1],2))decor.push(t);
  // Verger et haies du hameau, avec une petite irrégularité de plantation.
  for(let j=0;j<4;j++)for(let i=0;i<6;i++){
    const x=953+i*13-j*3+botanique()*1.7,y=106+j*12+i*2+botanique();
    if(libre(x,y,3))
      decor.push([x,y,.63+botanique()*.13,'pommier']);
  }
  for(const [x,y] of [[850,113],[870,151],[912,168],[897,183],[943,179],[842,211],[742,723],[700,732]]){
    if(libre(x,y,1))decor.push([x,y,.71,'f']);
  }
  const verger=(x,y)=>x>941&&x<1025&&y>98&&y<164;
  g.imageSmoothingQuality='high';
  for(const t of decor.sort((a,b)=>a[1]-b[1])){
    if(t[3]!=='pommier' && verger(t[0],t[1]))continue;
    tree(...t);
  }
  haze(890,163,50,30,'#d5b67d88');
  for(const [x,y,a] of [[858,127,.22],[952,127,.24],[950,138,.24],[740,746,.25],[690,734,-.32]])
    web.potager(g,{x,y,w:13,h:10,a,seed:x},5);
  for(const [x,y,a,genre] of [[859,137,.22,'muret'],[962,133,.24,'cloture'],[948,146,.26,'cloture'],[740,755,.25,'muret']]){
    for(let k=-2;k<=2;k++){
      const m=terroirs1607.mur({a,genre,r:1.7,ton:.5},0,p);
      g.drawImage(m.im,x+3.4*k*Math.cos(a)-2.33,y+3.4*k*Math.sin(a)*p-3.06,4.66,4.66);
    }
  }
  for(const [x,y,t] of [[870,151,.1],[860,152,.61],[865,144,.89]]){
    dot(x-1,y,5,1.8,'#452e1e78');
    g.drawImage(terroirs1607.etal(t),x-4.5,y-7,9,8);
  }
  for(const [x,y] of [[957,187],[966,191],[717,733]])g.drawImage(terroirs1607.meule(),x-4,y-6,8,7);
  dot(965,184,12,4,'#31270f62');
  const puits=terroirs1607.puits(p);
  g.drawImage(puits,866,153,6,7.3);
  for(const [x,y,style,a] of lots){
    const e=style==='chapelle'?2.05:1.34+(x%7)*.035;
    const w=style==='chapelle'?14:style==='ferme'?12:10,h=style==='chapelle'?8:6.7;
    const m=terroirs1607.maison({region:'centre',style,a,w,h,graine:x*91+y*151},0,p,soleil);
    g.save();g.translate(x,y);g.scale(e,e);
    g.save();g.rotate(a*p);
    path([-w*.45,-h*.34,w*.5,-h*.32,w*.5+3,h*.58,3-w*.5,h*.58],'#34281c64');
    g.restore();
    g.drawImage(m.im,-m.w/2,-m.base,m.w,m.h);
    g.restore();
  }
  for(let j=0;j<12000;j++){
    const x=r()*1600,y=r()*900;
    if(Math.abs(x-stream(y))>21)dot(x,y,.5,.35,j%2?'#3621192c':'#ffd58533');
  }
  for(let i=0;i<8;i++)haze(r()*1600,r()*900,190,74,'#fff1d333');
  // Les trois cartes partagent une échelle et une porte, pas un quadrillage.
  function peindreVille(g,style){
    const fort=style===2,palais=style===1,rand=terroirs1607.hasard(160710+style);
    // Coordonnées locales du val historique au centre d'une étendue triple.
    g.drawImage(im,-1600,-900,4800,2700);
    g.lineJoin='round';g.lineCap='round';
    function ligne(points,c,w,dx=0,dy=0){
      g.beginPath();for(const [x,y] of points)g.lineTo(x+dx,y+dy);
      if(w){g.strokeStyle=c;g.lineWidth=w;g.stroke()}else{g.fillStyle=c;g.fill()}
    }
    function ovale(x,y,w,h,c){
      g.fillStyle=c;g.beginPath();g.ellipse(x,y,w,h,0,0,7);g.fill();
    }
    const ombre=(x,y,w,h)=>ovale(x,y,w,h,'#271c194b');
    const plaine=style===-1;
    // Terres, voies, bosquets et méandres au-delà du cadrage d'origine.
    for(let i=0;i<85;i++){
      const x=rand()*4800-1600,y=rand()*2700-900;
      if(!plaine&&x>340&&x<2800)continue;
      g.save();g.translate(x,y);g.rotate(rand()*.88-.44);g.globalAlpha=.58;
      const culture=terroirs1607.textureCulture([0,1,4,3][i%4],'Printemps');
      for(let j=0;j<4;j++)g.drawImage(culture,j%2*164,(j>>1)*98,161,95);
      g.restore();
    }
    for(let j=0;j<56;j++){
      const x=rand()*4800-1600,y=rand()*2700-900;
      if((!plaine&&x>300&&x<2910)||Math.abs(y-450)<490)continue;
      for(let i=0;i<44;i++)arbre(x+rand()*208,y+rand()*135);
    }
    if(plaine){
      const chemin=Array.from({length:241},(_,j)=>[j*20-1600,road(j*20-1600)]);
      for(const [c,w] of [['#6b4b3488',21],['#c6aa7d',17],['#b19974',10]])ligne(chemin,c,w);
      const eau=Array.from({length:541},(_,j)=>[stream(j*5-900)+72*Math.sin(Math.max(0,Math.abs(j*5-1350)-450)*.009),j*5-900]);
      for(const [c,w] of [['#45472c',39],['#a59b67',34],['#38686b',28],['#598b86',21]])ligne(eau,c,w);
      for(const [x,y] of eau)if(rand()<.36)arbre(x+(rand()<.5?1:-1)*(24+rand()*22),y);
      for(const [x,y,dx] of [[541,0,-230],[1084,0,290],[831,0,100],[727,900,-198]]){
        const d=y?1:-1;
        ligne([[x,y],[x+dx*.6,y+d*300],[x+dx,y+d*920]],'#b6a078',10);
      }
      // Fondu périphérique du val sans étirer ses bâtiments.
      // Étendre les lisières puis fondre les couleurs vers les terres voisines.
      g.save();
      for(let i=0;i<80;i++){
        g.globalAlpha=(1-i/80)**2;
        for(const d of [-1,1]){
          const x=d<0?-1-i:1600+i,y=d<0?-1-i:900+i;
          g.drawImage(c,d<0?3*i:4797-3*i,0,3,2700,x,0,1,900);
          g.drawImage(c,0,d<0?3*i:2697-3*i,4800,3,0,y,1600,1);
        }
      }
      g.restore();g.drawImage(c,0,0,1600,900);
      return;
    }
    const enceinte=fort?[[551,450],[512,94],[683,-411],[1090,-515],[1660,-456],[2160,-218],[2233,364],[2135,1031],[1860,1383],[1100,1432],[642,1355],[526,845],[551,450]]:
      [[551,450],[592,89],[518,-216],[753,-551],[1363,-726],[1760,-635],[2280,-704],[2785,-368],[palais?2960:2830,120],[2912,661],[2747,1218],[2210,1543],[1660,1613],[1010,1521],[640,1289],[542,832],[551,450]];
    const sol=enceinte;
    ligne(sol,palais?'#b9a47f':'#a9946b',0);g.save();g.clip();
    for(let i=0;i<2100;i++)ovale(500+rand()*2500,rand()*2400-750,20+rand()*75,10+rand()*50,i%2?'#80623815':'#edded015');
    const rues=[[[540,449],[753,446],[1016,475],[1199,433],[1320,441],[1467,392],[1630,390]],
      [[752,-20],[839,151],[1055,280],[1199,433],[1282,626],[1495,930]],
      [[980,942],[919,760],[1020,620],[1199,433],[1310,283],[1520,178],[1660,198]],
      [[1302,-15],[1340,128],[1310,283],[1417,315],[1467,392],[1435,553],[1610,629]],
      [[554,660],[785,593],[919,760],[1195,803],[1282,626],[1435,553]]];
    if(palais){
      rues[1]=[[865,-40],[955,125],[1199,433],[1514,744],[1524,930]];
      rues[2]=[[631,947],[851,759],[1199,433],[1490,12]];
      rues[3]=[[1600,250],[1442,237],[1350,298],[1320,441],[1360,595],[1540,620]];
    }
    if(fort)rues.splice(1,4,[[998,109],[1016,475],[980,813]]);
    if(!fort)rues.push([[551,450],[1370,435],[1810,403],[2140,210],[2820,275]],[[1400,-745],[1620,-290],[1810,403],[1960,828],[1830,1630]],[[2670,-620],[2300,-283],[2140,210],[2260,880],[2720,1310]]);
    for(const pts of rues){
      ligne(pts,'#6b4c3435',48);ligne(pts,'#d9c091',36);ligne(pts,'#b29a7344',24);
    }
    for(let y=-720;y<1630;y+=6)for(let x=513+(y%12);x<2950;x+=12){
      g.fillStyle=rand()<.5?'#41321817':'#fff4be23';g.fillRect(x,y,11.3,5.4);
    }
    g.globalAlpha=.44;g.fillStyle=g.createPattern(web.GRAIN,'repeat');g.fillRect(-1600,-900,4800,2700);g.restore();
    const route=[[-1620,360],[-740,416],[0,440],[151,434],[351,468],[551,450]];
    ligne(route,'#6c4a323d',47);ligne(route,'#c5ad7d',39);
    for(const dy of [-9,8])ligne(route,'#79573657',2,0,dy);
    function arbre(x,y){
      const w=28+rand()*22;
      ombre(x-9,y,w*.59,w*.19);
      g.drawImage(terroirs1607.feuillage({genre:'f',ton:rand(),saison:'vert',carte:true}),x-w/2,y-1.27*w,w,w*1.34);
    }
    // Monuments dessinés dans la même projection que les maisons 1607.
    function monument(x,y,genre){
      g.save();g.translate(x,y);
      const ardoise=palais?'#975038':'#404754',lumiere=palais?'#c2754c':'#606d7d';
      const pierre=palais?'#ead3a2':'#dacaac',ocre=palais?'#ae794c':'#a28b72';
      const brun='#493730';
      function pan(c,...v){
        g.beginPath();for(let i=0;i<v.length;i+=2)g.lineTo(v[i],v[i+1]);
        g.closePath();g.fillStyle=c;g.fill();g.lineWidth=.65;g.strokeStyle='#413024a0';g.stroke();
      }
      function r(x,y,w,h,c){g.fillStyle=c;g.fillRect(x,y,w,h)}
      function baie(x,y,w,h){
        r(x-w/2-1,y-h,w+2,h+1,ocre);
        r(x-w/2,y-h,w,h,brun);ovale(x,y-h,w/2,w/2,brun);
        r(x-.4,y-h-w*.35,.8,h+w*.35,pierre);r(x-w/2,y-h*.72,w,.8,pierre);
        r(x-w/2-1,y,w+2,1.4,'#fff1c6');
      }
      function corps(x,y,w,h,n,etages=1){
        pan(ocre,x,y,x-11,y-8,x-11,y-h-8,x,y-h);
        r(x,y-h,w,h,pierre);
        for(let j=0;j<h;j+=4)r(x,y-j,w,.5,'#70432629');
        r(x,y-3,w,3,ocre);r(x,y-h,w,3,'#705539');
        for(let e=0;e<etages;e++){
          const yy=y-6-e*h/etages;
          for(let j=0;j<n;j++)baie(x+w*(j+.5)/n,yy,Math.min(6,w/n*.5),h/etages*.51);
          r(x-1,yy+2,w+2,1.3,'#faf0d3');
        }
      }
      function comble(x,y,w,h){
        pan(ardoise,x-13,y-8,x+1,y-h-6,x+w-8,y-h-6,x+w+3,y+1,x-2,y+1);
        pan(lumiere,x-2,y+1,x+1,y-h-6,x+w-8,y-h-6,x+w+3,y+1);
        for(let i=2;i<h;i+=3)r(x+1,y-i,w-6,.65,'#31231e50');
        for(let u=x+8;u<x+w-6;u+=16){
          r(u-2,y-6,5,6,pierre);r(u-1,y-5,3,4,brun);
          pan(brun,u-3,y-6,u,y-10,u+4,y-6)
        }
      }
      function fleche(x,y,w,h){
        corps(x-w/2,y,w,h,2,2);
        r(x-w/2-2,y-h-3,w+4,4,pierre);
        const haut=y-h-w*1.78;
        pan(ardoise,x-w/2-11,y-h-8,x-4,haut,x+w/2+2,y-h-3,x-w/2-2,y-h-3);
        pan(lumiere,x-4,haut,x+w/2+2,y-h-3,x-2,y-h-3);
        r(x-5,haut-8,1.6,10,'#8d6129');ovale(x-4.2,haut-7,2,2,'#f4cf74');
      }
      ombre(-22,0,96,22);
      if(genre==='cathedrale'){
        corps(-60,0,124,43,10);comble(-60,-43,124,26);
        for(let i=-49;i<63;i+=12)pan(ocre,i,-27,i+3,-27,i+5,0,i-1,0);
        corps(-23,6,51,65,3);pan(pierre,-25,-57,2,-88,30,-57);
        for(const a of [-29,33])fleche(a,5,19,74);
        for(const [ray,c] of [[12,ocre],[10,brun],[8,'#536a7a']])ovale(2,-49,ray,ray,c);
        for(let i=0;i<8;i++)ligne([[2,-49],[2+9*Math.cos(i*.785),-49+9*Math.sin(i*.785)]],pierre,.85);
        ovale(2,-49,3,3,'#e9c587');baie(2,4,15,25);
      }else if(genre==='palais'){
        corps(-82,-24,164,43,14,2);comble(-82,-67,164,19);
        for(const u of [-86,49]){corps(u,7,41,57,3,2);comble(u,-50,41,22)}
        corps(-26,-17,52,59,4,2);comble(-26,-76,52,23);
        for(const u of [-28,5]){r(u,-6,25,20,'#65703b');r(u+2,-4,21,16,'#879148')}
        ovale(0,5,8,5,'#6c9185');ovale(0,2,3,3,pierre)
      }else{
        corps(-62,0,124,45,11,2);comble(-62,-45,124,21);fleche(0,4,25,83);
        ovale(0,-57,9,9,'#d7ab5b');ovale(0,-57,7,7,brun);
        ligne([[0,-63],[0,-57],[4,-54]],'#ffe5a0',1.3);
      }
      g.restore();
    }
    const lots=[],types=palais?['logis','brique','maison','halle']:['colombage','logis','grange','maison'];
    function distance(x,y,pts){
      let d=Infinity;
      for(let i=1;i<pts.length;i++){
        const [u,v]=pts[i-1],a=pts[i][0]-u,b=pts[i][1]-v;
        const t=Math.max(0,Math.min(1,((x-u)*a+(y-v)*b)/(a*a+b*b)));
        d=Math.min(d,Math.hypot(x-u-t*a,y-v-t*b));
      }
      return d;
    }
    const interieur=new Path2D();
    for(const [x,y] of enceinte)interieur.lineTo(x,y);
    interieur.closePath();
    const test=document.createElement('canvas').getContext('2d');
    // Quatre places séparées et des rangées mitoyennes par îlot.
    const places=[-180,240,680,1100];
    if(fort){
      for(const y of [-326,56,462,903,1290])for(let i=0;i<7;i++)
        lots.push([803+156*i,y,.24*Math.cos(i),7,i%3?'grange':'logis']);
    }else{
      lots.push([1410,425,0,1,'cathedrale'],[2030,683,0,1,'palais'],[1715,-349,0,1,'mairie'],[2420,1030,-.34,9,'chapelle']);
      // Faubourgs entre les places de rassemblement.
      for(const [x,y] of [[260,32],[315,537],[150,916],[392,1260]]){
        for(let n=0;n<6;n++)lots.push([x+n*29-80,y+Math.sin(n)*6,.22,3.1,n%3?'maison':'grange']);
        for(let k=0;k<3;k++)web.potager(g,{x:x+k*48-75,y:y+31,w:39,h:22,a:.1,seed:k+28},5);
      }
      if(palais){
        for(let j=0;j<22;j++)arbre(2830+rand()*200,600+rand()*180);
      }else for(let j=0;j<24;j++)arbre(2530+rand()*240,-595+rand()*130);
      for(let j=0;j<30;j++)for(let i=0;i<14;i++){
        const u=610+i*177+Math.sin(j*.79)*38+rand()*8,v=-732+j*80+Math.sin(i*.7+j*.42)*17;
        const a=.24*Math.sin(i*.84+j*.61)+.085*(rand()-.5);
        const largeur=32+rand()*3;
        const passage=rand()<.16?1+Math.floor(rand()*3):-1;
        for(let rang=0;rang<2;rang++)for(let n=0;n<5;n++){
          if(n===passage)continue;
          const x=u+n*largeur*Math.cos(a)-rang*44*Math.sin(a),y=v+rang*33+n*largeur*Math.sin(a)*.60;
          if(!test.isPointInPath(interieur,x,y)||distance(x,y,enceinte)<80)continue;
          if(x<1540&&places.some(t=>y>t-73&&y<t+105))continue;
          if(rues.some(r=>distance(x,y,r)<32)||Math.hypot(x-1340,y-432)<113)continue;
          if(lots.slice(0,4).some(([cx,cy])=>Math.abs(x-cx)<130&&y>cy-120&&y<cy+71))continue;
          if(i%4===1&&j%3===1&&rang===1&&n>0&&n<4){
            if(n===2)web.potager(g,{x,y,w:68,h:21,a:a*.6,seed:i+j},5);
            continue;
          }
          const type=rand()<.028?'arbre':x>2120&&y<355?(n%2?'halle':'brique'):types[Math.floor(rand()*types.length)];
          lots.push([x,y,a+(rang?.035:-.035),largeur/10+.13+.36*rand(),type]);
        }
      }
    }
    const modeles=new Map();
    for(const [x,y,a,k,genre] of lots.sort((a,b)=>a[1]-b[1])){
      if(genre==='arbre'){arbre(x,y);continue}
      if(['cathedrale','palais','mairie'].includes(genre)){monument(x,y,genre);continue}
      const angle=Math.round(a*20)/20,id=Math.floor(rand()*4),cle=[genre,angle,id].join('/');
      if(!modeles.has(cle))modeles.set(cle,terroirs1607.maison({region:fort?'centre':palais?'midi':'flandres',style:genre,a:angle,w:genre==='chapelle'?13:10,h:7,graine:181+id},0,p,soleil));
      const m=modeles.get(cle);
      ombre(x-13,y,7*k,2*k);
      g.drawImage(m.im,x-k*m.w/2,y-k*m.base,k*m.w,k*m.h);
    }
    if(!fort){
      for(const [x,y,t] of [[1265,434,.2],[1303,430,.7],[1343,480,.9],[1380,484,.45],[1417,480,.66]])
        g.drawImage(terroirs1607.etal(t),x-17,y-27,34,30);
      g.drawImage(terroirs1607.puits(p),1282,469,30,35);
    }
    // Ombres, assises et parapets suivent les ruptures de pente du dessin.
    const pierre=palais?'#dbc59e':fort?'#b6a081':'#c8b090';
    for(const [c,w,dx,dy] of [['#261c185b',61,-19,16],['#483b31',53,0,7],['#876c54',51,0,3],['#aa8f6d',49,0,-5],['#473729',48,0,-13],[pierre,45,0,-13],['#806750',32,0,-13],['#b1916d',26,0,-13]])
      ligne(enceinte,c,w,dx,dy);
    g.lineCap="butt";g.setLineDash([10,7]);ligne(enceinte,'#604938',52,0,-11);ligne(enceinte,pierre,51,0,-16);g.setLineDash([]);g.lineCap="round";
    ligne(enceinte,'#967a5e',32,0,-14);
    ligne(enceinte,'#c2a582',25,0,-14);
    function tour(x,y,r,toit){
      ombre(x-18,y,r*1.48,r*.59);
      const grad=g.createLinearGradient(x-r,y,x+r,y);
      for(const [i,c] of [[0,'#584437'],[.42,'#9d7d5f'],[.83,pierre],[1,'#a98b6b']])grad.addColorStop(i,c);
      const bande=(h,k,c)=>ovale(x,y-h,r*k,r*.39*k,c);
      bande(0,1,grad);g.fillStyle=grad;g.fillRect(x-r,y-62,r*2,62);
      for(let j=0;j<9;j++){
        g.strokeStyle='#5d463423';g.lineWidth=1;g.beginPath();g.ellipse(x,y-j*7,r,.39*r,0,0,Math.PI);g.stroke();
      }
      for(const t of [-.69,0,.69]){
        const u=x+t*r,v=y-36+Math.sqrt(1-t*t)*r*.34;
        g.fillStyle='#43362e';g.fillRect(u-3,v,6,14);ovale(u,v,3,3,'#43362e');
        g.fillStyle='#ead4ab';g.fillRect(u-4,v+14,9,2);
      }
      bande(55,1.08,'#624937');bande(60,1.09,pierre);bande(64,1,'#77583e');
      if(toit&&palais){
        bande(66,1.13,'#403835');bande(71,1.13,'#ecd6aa');
        const u=y-73;
        for(let h=0;h<r;h++)ovale(x,u-h,Math.sqrt(r*r-h*h),r*.34,'#455957');
        for(const a of [-.85,-.44,0,.44,.85]){
          g.beginPath();g.moveTo(x+a*r,u+10);g.quadraticCurveTo(x+a*r,u-r,x,u-r-6);
          g.strokeStyle='#8da092';g.lineWidth=2;g.stroke();
        }
        g.fillStyle='#d5bc89';g.fillRect(x-6,u-r-19,12,15);
        bande(93+r,.23,'#574e42');bande(96+r,.19,'#b19859');
      }else if(toit){
        const top=[x+6,y-62-r*(palais?1.16:1.66)];
        for(let j=0;j<16;j++){
          const point=a=>[x+1.18*r*Math.cos(a),y-65+.44*r*Math.sin(a)];
          ligne([top,point(j*Math.PI/16),point((j+1)*Math.PI/16)],['#858889','#676e79','#525965','#414757'][Math.floor(j/4)],0);
        }
        ligne([top,[top[0],top[1]-19]],'#49332a',2);
        ligne([[x+7,top[1]-19],[x+30,top[1]-14],[x+22,top[1]-11],[x+28,top[1]-5],[x+7,top[1]-8]],'#a24234',0);
      }else for(let k=0;k<12;k++){
        const t=k*Math.PI/6;
        g.fillStyle=pierre;g.fillRect(x+r*Math.cos(t)-5,y-72+r*.38*Math.sin(t),10,11);
      }
    }
    for(let j=1;j<enceinte.length;j++){
      const [x,y]=enceinte[j-1],[u,v]=enceinte[j];
      if(Math.hypot(u-x,v-y)>470)tour((x+u)/2,(y+v)/2,32,!fort);
    }
    for(let j=1;j<enceinte.length-1;j++){
      const [x,y]=enceinte[j];
      if(Math.abs(y-450)<130&&x<660||!fort&&j%3===2)continue;
      tour(x,y,31+rand()*15,!fort&&(j%2===1||palais));
    }
    // Corps de porte, voussoirs et vantaux.
    g.fillStyle='#654e39';g.fillRect(488,367,126,99);
    for(let j=0;j<11;j++)for(let i=0;i<7;i++){
      g.fillStyle=rand()<.4?pierre:'#b69974';g.fillRect(490+i*18,369+j*8.8,17.4,8.1);
    }
    g.fillStyle='#442e22';g.beginPath();g.arc(551,433,29,Math.PI,2*Math.PI);g.lineTo(580,465);g.lineTo(522,465);g.fill();
    for(let j=-26;j<=26;j+=5)ligne([[551+j,435-Math.sqrt(784-j*j)],[551+j,463]],j<0?'#684730':'#815839',4);
    for(const y of [434,455])for(const x of [525,555])ligne([[x,y],[x+21,y]],'#392d24',3);
    for(let j=0;j<13;j++){
      g.beginPath();g.arc(551,433,33,Math.PI+j*Math.PI/13,Math.PI+(j+.94)*Math.PI/13);
      g.lineWidth=9;g.strokeStyle=pierre;g.stroke();
    }
    tour(491,461,31,!fort);tour(611,461,31,!fort);
  }
  const cartes=[c.toDataURL().split(',')[1]];
  for(let style=0;style<3;style++){
    peindreVille(urb,style);
    cartes.push(ville.toDataURL().split(',')[1]);
  }
  urb.setTransform(1,0,0,1,1600,900);
  for(let style=-1;style<3;style++){
    peindreVille(urb,style);
    cartes.push(ville.toDataURL().split(',')[1]);
  }
  return cartes;
 },fs.readFileSync(path.join(__dirname,'../art_militaire/prairie.png')).toString('base64'));
 for(const [i,nom] of ['val07','ville09','renaissance10','fort10','plaine11','cite11','halles11','ormes11'].entries())
   fs.writeFileSync(path.join(process.env.BNW_MESURES,nom+'.png'),Buffer.from(bits[i],'base64'));
 }finally{await b.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
