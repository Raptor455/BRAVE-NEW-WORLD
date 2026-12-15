'use strict';
// Deux clients du vrai coordinateur, sur la seule boucle locale.
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path');
const executer=require('node:util').promisify(require('node:child_process').execFile);
const {createInterface}=require('node:readline');
const {poste,lancerSalon,grouper,decoder}=require('./passerelle.cjs');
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

async function verifier(couronnes,pays,reprise=false){
  let sauvegarde;
  const loge=Promise.withResolvers(),fin=Promise.withResolvers();
  let entree;
  const demande={action:'creer',ip:'127.0.0.1',couronnes,pays,reprise};
  const table=lancerSalon(demande,m=>{
    if(m.phase!=='invitation')return;
    assert.equal(m.code.length,51);
    assert.equal(decoder(m.code).identity,couronnes?'cours100':'duo100');
    const code=m.code.toLowerCase().replace(/-/g,' ');
    entree=lancerSalon({action:'rejoindre',code},()=>{},async env=>{
      loge.resolve(client(env));await fin.promise;
    });
  },async env=>{
    const a=client(env),b=await loge.promise;
    try{
      const [x,y]=await Promise.all([a.demander('init'),b.demander('init')]);
      const nations=couronnes?pays:['fra','fra'];
      assert.deepEqual([x.pays,y.pays],nations);
      assert.deepEqual([x.coop.poste,y.coop.poste],['hote','invite']);
      const chef=r=>r.unites.find(u=>u.commandable);
      if(reprise){
        assert.equal(x.jour,1);assert.equal(y.jour,1);
        assert.equal(chef(y).id,y.chefs[1]);
        assert.equal(chef(x).id,x.chefs[0]);
        assert(!Object.hasOwn(y,'partie')&&!Object.hasOwn(y,'journal')&&!Object.hasOwn(y,'sceau'));
        assert(!JSON.stringify(y).includes('Journal local 119'));
        assert.ok((await b.demander('charger',{partie:'{}'})).refus);
        assert.ok((await b.demander('bataille',{action:'choix'})).refus);
      }
      if(couronnes)assert.equal(chef(y).pays,pays[1]);
      assert.ok((await b.demander('halte',{id:chef(x).id})).refus);
      assert.ok((await b.demander('sauver')).refus);
      assert.ok((await b.demander('pas',{n:64})).refus);
      const p=await a.demander('pas',{n:64}),q=await b.demander('actualiser');
      assert.equal(p.jour,q.jour);assert.ok(q.jour>0);
      b.fermer();await new Promise(ok=>setTimeout(ok,350));
      const pause=await a.demander('actualiser');
      assert.ok(pause.arret&&pause.coop.fin);
      const partie=JSON.parse((await a.demander('sauver')).partie);
      sauvegarde=partie;
      assert.deepEqual(partie.hum,[nations[0]]);
      console.log('Salon privé',nations,'J',p.jour,'droits, suspension, sauvegarde solo OK');
    }finally{fin.resolve();a.fermer();b.fermer()}
  });
  await table;await entree;
  return sauvegarde;
}
async function points(){
  const racine=path.resolve(__dirname,'..');
  const profil=fs.mkdtempSync(path.join(process.env.BNW_MESURES,'salon119-'));
  process.env.APPDATA=process.env.LOCALAPPDATA=profil;
  const dossier=path.join(profil,'BNW-Campagne-Godot-1607');
  const f=path.join(dossier,'essai-1607-v1.json');
  const godot=path.join(racine,'moteur','godot.exe');
  const exe=fs.existsSync(godot)?godot:process.env.GODOT;
  const script=path.join(profil,'creer119.gd');
  fs.writeFileSync(script,`extends SceneTree
func _initialize():
	var ici := ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	if ici.to_lower()!=OS.get_environment("BNW_119_DEST").replace("\\\\","/").to_lower():
		quit(2)
		return
	var partie:=FileAccess.get_file_as_string("user://source.json")
	var j={"POINT":"user://essai-1607-v1.json","terrain":{"centre":Vector2.ZERO,"zoom":1.0},"journal":["Journal local 119"],"choix":42,"registre":{"depeches":{"billets":[]}}}
	var ok:=preload("res://session.gd").new().enregistrer(j,partie)
	quit(0 if ok else 1)
`);
  const creer=async partie=>{
    fs.writeFileSync(path.join(dossier,'source.json'),JSON.stringify(partie));
    await executer(exe,['--headless','--path',racine,'--script',script],
      {env:{...process.env,BNW_119_DEST:dossier},windowsHide:true,timeout:30000});
  };
  const refus=async()=>{
    let annonce=false;
    const req={action:'creer',ip:'127.0.0.1',couronnes:false,reprise:true};
    await assert.rejects(lancerSalon(req,()=>{annonce=true;throw Error('Invitation prématurée')}),{raison:'pointSalon'});
    assert.equal(annonce,false);
  };
  fs.mkdirSync(dossier);
  await refus();
  const s=await verifier(false);
  await creer(s);
  const avant=fs.readFileSync(f,'utf8');
  assert.equal((await verifier(false,undefined,true)).day,2);
  assert.equal(fs.readFileSync(f,'utf8'),avant);
  fs.writeFileSync(f,avant.replace('Journal local 119','Journal falsifié'));
  await refus();
  await creer({...s,hum:['ang'],peo:'ang'});await refus();
  await creer({...s,armies:s.armies.filter(a=>a.side!=='fra'||a.g)});await refus();
  console.log('Reprise F5 de J1 à J2, point intact. Refus des points absent, altéré, étranger ou sans chefs.');
}
async function essai(){
  assert.equal(process.env.BNW_PROFIL_ISOLE,'oui');
  const code='192.168.1.8/4444/cours100/0123456789abcdef0123456789abcdef';
  const groupe=grouper(code);
  assert.deepEqual(decoder(groupe),decoder(code));
  assert.throws(()=>decoder(groupe.slice(0,-1)+(groupe.endsWith('N')?'0':'N')));
  for(const x of ['8.8.8.8','0.0.0.0','172.32.0.2','nom.local'])assert.throws(()=>grouper(code.replace('192.168.1.8',x)));
  await assert.rejects(lancerSalon({action:'creer',ip:'127.0.0.1',couronnes:true,pays:['fra','fra']},()=>{}));
  if(process.argv.includes('--reprise'))return points();
  await verifier(true,['esp','hol']);
  await verifier(true,['por','fra']);
  await verifier(false);
}
const timer=setTimeout(()=>{console.error('Délai du salon');process.exit(1)},process.argv.includes('--reprise')?360000:160000);
essai().catch(e=>{console.error(e);process.exitCode=1}).finally(()=>clearTimeout(timer));
