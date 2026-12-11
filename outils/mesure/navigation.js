// Mesure de la navigation hauturière (bloc 019b, carte du monde) : temps de seaCurves au chargement,
// cent routes Europe → Amérique, durées des traversées classiques selon le mois de départ, et une flotte qui les fait vraiment.
//   CONTROLE_LIB=/tmp/lib node outils/mesure/navigation.js      (depuis la racine du dépôt ; ~40 s)
const { lancer } = require('./partie.js');
(async () => {
  const P = await lancer('Carthage', '?carte=monde');
  console.log(await P.ev(`(()=>{const H=window.__navh,NV=H.NAVH,o={},S0=S,froid=()=>{NV.G=null;NV.WG=null;NV.L=[];NV.cache.clear()};
    S=null;froid();let t=performance.now();seaCurves();o.seaCurvesFroid=Math.round(performance.now()-t);NV.cache.clear();t=performance.now();seaCurves();o.seaCurvesGrillesFaites=Math.round(performance.now()-t);
    const P=N.filter(n=>n.port&&n.anch),eu=P.filter(n=>unprj(n.x,n.y)[0]>-20),am=P.filter(n=>unprj(n.x,n.y)[0]<-20);let nul=0;NV.cache.clear();t=performance.now();
    for(let i=0;i<100;i++){const a=eu[i%eu.length].anch,b=am[(i*7)%am.length].anch;if(!seaPath(a[0],a[1],b[0],b[1],'cote'))nul++}
    o.centRoutes=Math.round(performance.now()-t);o.sansRoute=nul;S=S0;
    o.aretes=EDGES.filter(e=>e.type==='mer'||e.type==='detroit').map(e=>N[e.a].id+'-'+N[e.b].id+':'+(e.sv?e.sv.length+' pts':'AUCUNE'));return JSON.stringify(o)})()`));
  console.log('\nroute | départ avril | juillet | octobre | janvier');
  console.log(await P.ev(`(()=>{const H=window.__navh,J=mo=>30*((mo-2+12)%12),pt=(lo,la)=>prj(lo,la);
    const T=[['La Rochelle → Québec','larochelle','quebec'],['Québec → La Rochelle','quebec','larochelle'],['Brest → Québec','brest','quebec'],['Plymouth → Jamestown','plymouth','jamestown'],['Jamestown → Plymouth','jamestown','plymouth'],
      ['Cadix → Saint-Domingue','cadix',pt(-69.9,18.3)],['Séville → La Havane','seville',pt(-82.4,23.2)],['La Havane → Cadix',pt(-82.4,23.2),'cadix'],['Cadix → Veracruz','cadix',pt(-96.1,19.2)],
      ['Lisbonne → Salvador de Bahia','lisbonne',pt(-38.5,-13)],['Salvador de Bahia → Lisbonne',pt(-38.5,-13),'lisbonne'],['Amsterdam → Nouvelle-Amsterdam','amsterdam','nouvamsterdam']];
    return T.map(([n,a,b])=>[n,...[3,6,9,0].map(mo=>{const x=H.traversee(a,b,J(mo));return x?Math.round(x.jours)+' j ('+Math.round(x.km)+' km)':'—'})].join(' | ')).join('\\n')})()`));
  console.log('\nune flotte (cinq navires de chaque type) part en avril et suit la route au quart de jour :');
  console.log(await P.ev(`(()=>{const J=mo=>30*((mo-2+12)%12),pt=(lo,la)=>prj(lo,la),day0=S.day,r=[];
    const T=[['La Rochelle → Québec','larochelle','quebec'],['Québec → La Rochelle','quebec','larochelle'],['Cadix → Saint-Domingue','cadix',pt(-69.9,18.3)],['La Havane → Cadix',pt(-82.4,23.2),'cadix'],['Lisbonne → Salvador de Bahia','lisbonne',pt(-38.5,-13)]];
    for(const [n,a,b] of T){const pa=Array.isArray(a)?a:N[NI[a]].anch,pb=Array.isArray(b)?b:N[NI[b]].anch,sh={};Object.keys(SHIP).forEach(k=>sh[k]=5);S.day=J(3);
      const f=newFleet(ME(),0,sh,'Essai');f.x=pa[0];f.y=pa[1];f.at=null;f.mode='large';f.legs=fleetLegsTo(f,pb[0],pb[1])||[];let d=0;
      while(f.legs.length&&d<250){S.day+=.25;d+=.25;tickFleets(.25);if(d%1===0&&typeof windDaily==='function')windDaily()}
      r.push(n+' : '+d+' j');S.fleets=S.fleets.filter(x=>x!==f)}S.day=day0;return r.join('\\n')})()`));
  if (P.errs.length) console.log('erreurs :', P.errs);
  await P.fermer();
})();
