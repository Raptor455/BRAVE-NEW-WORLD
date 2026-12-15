'use strict';
module.exports=async function parcours12({p,pause,snap,click,assert,scenario}){
const rapide=async sel=>{
 if(sel==='#cfGo'||sel==='#stGo'||sel==='#chgCont')return click(sel);
 const r=await p.evaluate(t=>{const b=document.querySelector(t);if(!b||b.disabled)return false;b.click();return true},sel);if(!r)await click(sel)
};
const photo=n=>snap('saison12/'+n);
const jours=n=>p.evaluate(n=>{const C=window.__camp,S=C.S;S.paused=true;for(let i=0;i<4*n&&!S.cur&&!S.over;i++)C.tick(.25);C.renderAll()},n);
const reprise=async()=>{await p.reload({timeout:260000});await p.waitForSelector('#chgCont',{timeout:260000});await rapide('#chgCont');await pause(2000)};

const etat=()=>p.evaluate(()=>{const C=window.__camp,S=C.S,c=S.compagnie,m=c.maison;return {jour:S.day,or:S.gold.franc,p:S.gold.esp,renom:c.renom,contrat:c.contrat,chef:m.chef.nom,f:m.famille,s:m.societe,g:m.mandats,conseil:m.conseil6,a:S.armies.filter(a=>a.franc||a.bande).length,nb:S.libres.chronique.maisons.length,postes:c.car.postes,conflits:S.libres.chronique.archives.slice(0,3)}});
const tab=k=>rapide('#c5tab'+k);
const maison=()=>rapide('#c5open');
const fonde=async(base,origin,age=49)=>{await rapide('#cfStart');await p.selectOption('#cfBase',base);await p.selectOption('#c5origine',String(origin));await p.selectOption('#c5famille','1');await p.fill('#cfAge',String(age));await photo('creation-'+base);await rapide('#cfGo');await pause(1700)};

const conseil=()=>rapide('#c6open'),ong=k=>rapide('#c6tab'+k),oui=()=>rapide('#c6oui'),ferme=()=>rapide('#cfClose');
const go=t=>rapide('#c6'+t),choisir=(t,v)=>p.selectOption('#c6'+t,String(v)),liste=async(t)=>p.locator('#c6'+t+' option').evaluateAll(l=>l.map(b=>[b.value,b.textContent]));
const clic=async(k)=>{await conseil();await ong(k)};

const test=async t=>{const b=await p.locator('#c6'+t).count();if(!b||!await p.isEnabled('#c6'+t)){throw Error('Commande absente ou désactivée '+t)}await go(t)};
const fondateur=async()=>{await fonde('lisbonne',2);await maison();await rapide('#c5apport');await rapide('#c5apport');await tab('direction');await rapide('#c5invest0');await rapide('#c5oui');await ferme()};
const av=async j=>{await ferme();await jours(j)};
const XII=()=>p.evaluate(()=>{const S=window.__camp.S,m=S.compagnie.maison;return JSON.parse(JSON.stringify({or:S.gold.franc,etat:S.gold.por,d:Math.floor(S.day),g:m.reseau12,sites:m.registre8.sites,priv:m.livre9.droits}))});
const ck=async t=>{if(!await p.locator('#c6'+t+'12').count()||!await p.isEnabled('#c6'+t+'12')){console.log('État', (await p.innerText('#mcard')).slice(0,1240));throw Error('Indisponible '+t)}await go(t+'12')};
const zone=async k=>{await choisir('zone12',k);await pause(120)};
const reprise12=async()=>{if(process.env.COURT?.split(',').includes(scenario))return;const t=await XII();await reprise();assert.deepEqual(await XII(),t);console.log('Reprise stable',t.d)};
const attendre=async(j,k)=>{await av(j);await clic(k)};
if(['conciliation','delegation','nationalisation','inspection','retrait'].includes(scenario)){
 const demo=scenario==='delegation',saisie=scenario==='nationalisation',deux=scenario!=='retrait';
 await fondateur();await clic('reseau');await ck('ouvrir');await ck('etablir0');await ck('verser');
 if(demo)await photo('lisbonne');await ong('traites');if(demo)await photo('ambassade');
 await ck('signer');if(saisie||demo)await ck('garantir');if(demo)await photo('partenariat');
 await ong('reseau');
 console.log('Destinations',await liste('destination12'));
 for(const id of deux?['salvador','olinda']:['salvador']){await choisir('destination12',id);await ck('envoyer')}
 const a=await XII();assert.equal(a.g.envois.length,deux?2:1);console.log('Lettres',a.g.envois);
 if(demo){await photo('lettres');await ck('atlas');await photo('transit');await rapide('#c12retour')}
 const delai=Math.max(...a.g.envois.map(t=>t.fin));await attendre(delai,'reseau');let e=await XII();
 console.log('Réseau',e.d,e.or,e.g.cours.por,e.sites.map(t=>t.ville));
 assert.equal(e.sites.length,deux?3:2);
 await zone('sud');await ck('etablir0');await ck('verser');
 if(demo){
  await choisir('chef12',3);await ck('nommer');await photo('central');await ck('mode2');await photo('delegue');await ck('atlas');await photo('reseau');await p.locator('#atlas12 .fiche12').filter({hasText:'Olinda'}).click({timeout:3000});assert.equal(await p.inputValue('#c6zone12'),'sud');
  await ck('travaux');await ck('verser');await ong('traites');await photo('influence');await ferme();await reprise12();await jours(30);
  await clic('reseau');await zone('sud');await photo('bilan');await p.locator('#c6rapatrier12').scrollIntoViewIfNeeded();await photo('comptes');const v=await XII();console.log('Clôture',v.g.regions.sud,v.g.cours.por);
  assert.equal(v.g.regions.sud.mode,2);assert.equal(v.g.regions.sud.bilan.contrats,16);await ck('rapatrier');await ck('carte0');await photo('carte-sud');
 }else{
  await ong('traites');e=await XII();let q=e.g.cours.por;
  if(!q.avis){await attendre(q.revue-e.d,'traites');e=await XII();q=e.g.cours.por}
  console.log('Audience',q);await photo('avis-'+scenario);if(saisie){await ong('reseau');await ck('atlas');await photo('menace');await rapide('#c12retour');await ong('traites')}assert.ok(q.avis);
  if(saisie&&!q.avis.id)throw Error('Risque inférieur au seuil de nationalisation');
  if(scenario==='conciliation'){await ong('reseau');await zone('sud');await choisir('chef12',3);await ck('nommer');await ck('mode2');await zone('europe');await ck('nommer');await ck('mode1');await ong('traites');await photo('apaisement');assert.ok(!(await XII()).g.cours.por.avis);await av(16);assert.equal((await XII()).g.cours.por.signe,0)}else if(scenario==='inspection'){await ck('inspection');assert.equal((await XII()).g.cours.por.revue,e.d+90);await photo('inspection')}
  else{
   await ferme();await reprise12();await jours(15);await clic('traites');await photo('issue-'+scenario);e=await XII();
   console.log('Décision',e.d,e.g.cours.por,e.g.pertes);assert.ok(e.g.cours.por.interdit>e.d);assert.equal(e.g.pertes.length,saisie?1:0);
   assert.ok(e.sites.some(t=>t.ville==='lisbonne'));if(saisie){assert.equal(e.sites.length,2);await ong('reseau');await zone('sud');await photo('apres-decret');await ck('atlas');await photo('reseau-reduit');await rapide('#c12retour')}
  }
 }
}
if(scenario==='tutelle'){
 await fondateur();await clic('suzerain');await test('lienservice');await oui();await photo('service');
 await ong('reseau');await ck('ouvrir');await ck('etablir0');await ck('verser');
 await attendre(31,'traites');
 const deja=await XII(),cour=deja.g.cours.por;console.log('Surveillance sans traité',cour,deja.g.regions.europe.bilan);
 assert.ok(cour.tutelle);assert.ok(cour.signe==null);assert.equal(deja.g.regions.europe.bilan.contrats,0);
 await photo('tutelle');await ck('signer');assert.equal((await XII()).g.cours.por.revue,cour.revue);
 await ong('reseau');for(const id of ['salvador','olinda']){await choisir('destination12',id);await ck('envoyer')}
 const fin=Math.max(...(await XII()).g.envois.map(t=>t.fin));
 await attendre(fin-deja.d,'reseau');await zone('sud');await ck('etablir0');await ck('verser');
 const maintenant=await XII();await attendre(maintenant.g.cours.por.revue-maintenant.d,'traites');
 const crise=await XII();console.log('Service du roi',crise.d,crise.g.cours.por);assert.ok(crise.g.cours.por.avis);await photo('couronne');
 await ck('renoncer');await oui();await photo('renonciation');
 const finCrise=await XII();assert.equal(finCrise.sites.length,3);assert.ok(finCrise.g.cours.por.interdit>crise.d);
 assert.equal(await p.evaluate(()=>window.__camp.S.compagnie.maison.actes10.lien.k),'service');
}
if(scenario==='colonie'){
 await fonde('lisbonne',2);
 await rapide('#cfMaison');await rapide('#c4gestion');await ferme();
 await maison();await rapide('#c5apport');await rapide('#c5apport');
 await tab('direction');await rapide('#c5invest0');await rapide('#c5oui');await ferme();
 await rapide('#cfCareer');await rapide('#carmer');await rapide('#c3sign');await ferme();
 const voyage=async(mer,max)=>p.evaluate(({mer,max})=>{
  const C=window.__camp,S=C.S;S.paused=true;
  for(let i=0;i<4*max&&!S.cur&&!S.over;i++){
   const a=S.armies.find(a=>a.franc);if(!a||!(mer?a.ship:a.legs.length))break;C.tick(.25)
  }
  C.renderAll();
 },{mer,max});
 await voyage(true,142);assert.equal((await etat()).contrat.phase,'terre');
 await rapide('#cfCareer');await rapide('#site0');await voyage(false,22);
 await rapide('#cfCareer');await p.fill('#c3nom','Port de la Maison');await rapide('#c3found');await ferme();
 await jours(10);assert.equal((await etat()).postes.length,1);
 await rapide('#cfMaison');await rapide('#c4gestion');await rapide('#c4etatTab');await rapide('#c4conc0');await ferme();
 await maison();await tab('chartes');await p.selectOption('#c5type0','port');await rapide('#c5batir0');
 await p.selectOption('#c5admin0','2');await rapide('#c5nommer0');await ferme();
 await clic('provinces');await photo('avant-colonie');
 if(await p.isEnabled('#c6accueil'))await rapide('#c6accueil');

  await ong('gouverneurs');await test('fief11');

 await ong('reseau');await ck('etablir0');await choisir('chef12',3);await ck('nommer');await ck('mode1');await ck('verser');
 await photo('administration');await ong('traites');await ck('signer');await ck('garantir');await photo('garantie');
 await attendre(30,'reseau');const q=await XII();const z=q.g.regions.sud;console.log('Comptoir et région',q.d,z.bilan,q.g.cours.por);
 assert.ok(z.bilan.brut>z.bilan.contrats);assert.ok(Math.abs(z.bilan.verse-z.bilan.brut*.6)<.011);assert.equal(z.chef,3);
 await photo('rentes');await ck('tous');await ong('gouverneurs');await photo('gouverneur');assert.equal((await etat()).postes[0].service.gestion,2);
}
if(scenario==='nation'){
 await rapide('#stPeo [data-peo="esp"]');await rapide('#stGo');await rapide('#mGo');await pause(1200);
 const libre=()=>p.evaluate(()=>{const S=window.__camp.S;return {side:S.hum[0],unites:S.armies.filter(a=>!(a.g&&a.at>=312)).length,maisons:S.libres?.chronique.maisons.length||0,bandes:S.armies.filter(a=>a.bande).length}});
 const initial=await libre();console.log('Espagne',initial);assert.equal(initial.side,'esp');assert.equal(initial.unites,227);assert.equal(initial.maisons,0);
 await jours(2);const b=await libre();assert.equal(b.bandes,0);await photo('nation-avant');
 await p.click('#lbOpen');await photo('nation-apres');const a=await libre();console.log('Ouverture',a);assert.equal(a.bandes,20);assert.equal(a.maisons,20);
 await ferme();await reprise();const charge=await libre();assert.deepEqual(charge,a);await p.click('#lbOpen');assert.deepEqual(await libre(),a);
}
};
