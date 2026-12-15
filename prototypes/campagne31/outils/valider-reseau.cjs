'use strict';
// Les deux extrémités de cet essai restent sur l’interface de bouclage.
const {poste,heberger,rejoindre,recevoir}=require('./passerelle.cjs');
const {ecrire}=require('./campagne.cjs');
const {createInterface}=require('node:readline');
const assert=require('node:assert/strict');
function client(env){
  const canal=poste(env);
  const file=createInterface({input:canal,crlfDelay:Infinity})[Symbol.asyncIterator]();
  return {fermer:()=>canal.destroy(),async demander(type,champs={}){
    canal.write(JSON.stringify({schema:1,type,...champs})+'\n');
    const {value}=await file.next();
    if(!value)throw Error('Connexion interrompue');
    return JSON.parse(value);
  }};
}
async function essai(){
  assert.equal(process.env.BNW_PROFIL_ISOLE,'oui');
  const posteB=Promise.withResolvers(),fin=Promise.withResolvers();
  let invite;
  const rapport={};
  const procedure=heberger('127.0.0.1',true,code=>{
    invite=(async()=>{
      const erreur=code.slice(0,-1)+(code.at(-1)==='a'?'b':'a');
      await assert.rejects(rejoindre(erreur));
      const s=await rejoindre(code);rapport.transport=s.getCipher().name;
      await recevoir(s,async env=>{posteB.resolve(client(env));await fin.promise});
    })().catch(e=>{posteB.reject(e);throw e});
  },async env=>{
    const a=client(env),b=await posteB.promise;
    try{
      const [fr,ang]=await Promise.all([a.demander('init'),b.demander('init')]);
      assert.equal(fr.pays,'fra');assert.equal(ang.pays,'ang');
      assert.ok(fr.unites.every(t=>!t.commandable||t.pays==='fra'));
      assert.ok(ang.unites.every(t=>!t.commandable||t.pays==='ang'));
      const id=ang.chefs[0];
      assert.ok((await b.demander('halte',{id:fr.chefs[0]})).refus);
      assert.ok((await b.demander('sauver')).refus);
      assert.ok((await b.demander('pas',{n:64})).refus);
      const cible=ang.lieux.find(l=>l.pays==='ang'&&l.id!=='londres'&&l.p[0]>-1200);
      const vers=cible.id;
      const vu=await b.demander('apercu',{id,vers});
      assert.ok(vu.prevu,vu.refus);
      const marche=await b.demander('ordre',{id,vers,jour:vu.prevu.jour});
      assert.ok(marche.ordre,marche.refus);
      const jour=await a.demander('pas',{n:64}),recu=await b.demander('actualiser');
      assert.equal(recu.jour,jour.jour);assert.ok(jour.jour>0);
      assert.ok((await a.demander('sauver')).refus);
      rapport.refus=['code invalide','ordre sur autre pays','sauvegarde invité','horloge invité','sauvegarde hôte avant déconnexion'];
      b.fermer();await new Promise(ok=>setTimeout(ok,350));
      const pause=await a.demander('actualiser');
      assert.ok(pause.coop?.fin&&pause.arret);rapport.suspendue=true;
      const partie=JSON.parse((await a.demander('sauver')).partie);
      assert.equal(partie.hum.join(','),'fra');
      const chef=partie.armies.find(t=>t.id===id);
      assert.ok(chef.legs.length||chef.at===cible.i);
      rapport.pays=[fr.pays,ang.pays];rapport.ordre=[chef.name,cible.nom];rapport.jour=jour.jour;

    }finally{fin.resolve();a.fermer();b.fermer()}
  });
  await procedure;await invite;
  ecrire('reseau100.json',rapport);console.log(rapport);
}
const limite=setTimeout(()=>{console.error('Délai du duo dépassé');process.exit(1)},150000);
essai().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>clearTimeout(limite));
