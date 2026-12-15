'use strict';
// Simulation sans ordre du joueur. Par défaut un appel à tick par jour et
// visibilité au relevé mensuel. Le rendu Godot ne s'exécute pas ici.
// BNW_PROFIL_ISOLE=oui, BNW_MESURES et BNW_MONDE désignent la copie de test.
// node outils/valider-equilibre105.cjs fra 20 1 [--temoin]
// Les cinq puissances sont relevées dans chaque campagne. Le pays indiqué
// occupe la place humaine inactive. Des contextes jetables séparent les essais.
const assert=require('node:assert/strict'),vm=require('node:vm');
const fs=require('node:fs'),path=require('node:path');
const {ouvrir,signature}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
if(process.env.BNW_PROFIL_ISOLE!=='oui'||!process.env.BNW_MESURES)throw Error('Profil isolé requis');
const args=process.argv.slice(2),temoin=args.includes('--temoin');
const [pays='fra',ans='20',pas='1']=args.filter(k=>!k.startsWith('--'));
assert(['fra','ang','esp','hol','por'].includes(pays));
assert(Number.isInteger(+ans)&&+ans>0&&+ans<=106);
assert([1,2,4,8,16,32,64].includes(+pas));
const economie=require('./economie102.cjs');
const original=fs.readFileSync(path.join(process.env.BNW_MONDE,'index.html'),'utf8');
function paix(texte){
 // La première paix clôt aussi un deuxième conflit de la liste initiale.
 // La troisième entrée doit néanmoins être examinée.
 const bloc=texte.slice(texte.indexOf('function iaMois()')).split('\n').find(l=>l.includes('iaRevue(I.g[k])'));
 const I={g:{a:{a:'A'},b:{a:'B'},c:{a:'C'}}},vus=[];
 let erreurs=0;
 const iaRevue=W=>{vus.push(W.a);if(W.a==='A')delete I.g.b};
 vm.runInNewContext(bloc,{I,iaRevue,console:{error(){erreurs++}}},{timeout:500});
 return {erreurs,vus};
}
assert.deepEqual(paix(economie.preparer(original)),{erreurs:0,vus:['A','C']});
if(temoin)economie.preparer=html=>html; // Seulement dans ce processus de test.
fs.mkdirSync(process.env.BNW_MESURES,{recursive:true});
const fichier=path.resolve(process.env.BNW_MESURES,(temoin?'temoin-':'suivi-')+pays+'.json');
function installer(n){
 const codes=['fra','ang','esp','hol','por'];
 const d=()=>Math.floor(S.day);
 let graine=16070301;Math.random=()=>((graine=(Math.imul(1664525,graine)+1013904223)>>>0)/4294967296);
 const analyse=k=>{
   const E=butsEtat(k);
   const troupes=S.armies.filter(a=>a.side===k&&!a.dead&&!a.g);
   const f=S.fleets.filter(a=>a.side===k&&!a.dead);
   const r={or:Math.round(S.gold[k]*10)/10,score:E.score,buts:E.faits,places:N.filter(n=>!n.col&&ownerN(n.i)===k).length,
     soldats:Math.round(troupes.reduce((n,a)=>n+a.units.reduce((s,u)=>s+u.men,0),0)),
     navires:f.reduce((n,o)=>n+shipsN(o),0),commerce:butsCommerce(k,false),recettesCumulees:S.com?.tot?.[k]||0,
     amerique:N.filter(n=>!n.col&&ownerN(n.i)===k&&comAmer(n)).length,
     portsAmerique:N.filter(n=>n.port&&!n.col&&ownerN(n.i)===k&&comAmer(n)).length,
     estimation:eqeCommerce(k)};
   if(window.comptes102){
     Object.assign(r,{reserve:window.reserve102(k)},window.comptes102(k));
     if(Math.abs(r.ventes+r.droits+r.redevances-r.total)>.051||r.mois>12||
       (isHuman(k)&&r.reserve!==0))throw Error('Relevé incohérent pour '+k+' à J'+S.day);
   }
   for(const [nom,v] of Object.entries(r))if(!Number.isFinite(v)||nom!=='or'&&v<0)throw Error(k+' '+nom+' invalide à J'+S.day);
   return r;
 };
 const relever=()=>({jour:S.day,annee:cal(d()).year,mois:cal(d()).mo+1,puissances:Object.fromEntries(codes.map(k=>[k,analyse(k)]))});
 const bilan={pays:ME(),autresSousIA:codes.filter(k=>aiSides().includes(k)),terre:0,mer:0,fermetures:0,pas:n,releves:[relever()]};
 window.an102=()=>{
   const fin=d()+360;
   while(d()<fin&&!S.over){
     const jour=S.day;
     S.paused=false;tick(1/n);
     if(!S.over&&S.day<=jour)throw Error('Temps bloqué à J'+jour);
     let garde=0;
     while(S.cur||NAVQ.length){
       if(++garde>50)throw Error('Délégations bloquées à J'+S.day);
       if(S.cur)bilan.terre++;else bilan.mer++;
       window.__front38.deleguer();
     }
     if(!$('modal').hidden){closeModal();bilan.fermetures++}
     if(S.day%30===0){computeVis();bilan.releves.push(relever())}
   }
   S.paused=true;
   bilan.jour=S.day;bilan.fin=!!S.over;
   return bilan;
 };
 return true;
}
ouvrir(async api=>{
 const t=Date.now(),erreurs=[];
 const jeu=await connecter(api);
 await api.ev('passerEnGodot(true,true);true');
 await jeu({type:'init'});
 const r=await jeu({type:'depart',mode:'couronne',pays,difficulte:'normal'});
 if(r.pays!==pays)throw Error(r.refus||'Départ refusé');
 api.page.on('console',m=>{if(m.type()==='error'&&erreurs.length<10)erreurs.push(m.text().split('\n')[0].slice(0,190))});
 await api.ev('('+installer+')('+Number(pas)+')');
 const monde=signature(process.env.BNW_MONDE);
 for(let i=0;i<Number(ans);i++){
   const partie=await api.ev('window.an102()');
   const p=partie.releves.at(-1).puissances;
   const secondes=Math.round((Date.now()-t)/100)/10;
   console.log(pays,partie.jour,'esp',p.esp.or,p.esp.navires,'hol',p.hol.commerce,p.hol.amerique,'t',secondes);
   fs.writeFileSync(fichier,JSON.stringify({monde,temoin,secondes,erreurs,partie},null,1));
   if(partie.fin)break;
   assert.equal(partie.jour,360*(i+1));
   assert.equal(partie.releves.length,1+12*(i+1));
   if(!temoin)assert.equal(p.hol.mois,12);
 }
},{godot:true}).catch(e=>{console.error(String(e.stack||e).slice(0,750));process.exitCode=1});
