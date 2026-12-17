'use strict';
// Seul le processus parent Godot envoie des commandes par son entrée standard.
const path=require('node:path'),fs=require('node:fs');
const readline=require('node:readline');
const moteur=path.resolve(__dirname,'../moteur');
if(fs.existsSync(path.join(moteur,'monde'))){
  process.env.BNW_MONDE=path.join(moteur,'monde');
  process.env.PLAYWRIGHT_BROWSERS_PATH=path.join(moteur,'chromium');
}
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const entree=readline.createInterface({input:process.stdin,crlfDelay:Infinity});
const lignes=entree[Symbol.asyncIterator]();
const publier=objet=>process.stdout.write(JSON.stringify(objet)+'\n');
process.stdout.on('error',()=>process.exit(1));
ouvrir(async api=>{
  const commander=require('./archives.cjs').brancher(await connecter(api),api.page.context().browser());
  // Le rendu est désormais effectué par Godot. Aucun tick autonome.
  await api.ev('passerEnGodot(true,true);S.paused=true;true');
  for await(const ligne of lignes){
    const req=JSON.parse(ligne);
    if(req.type==='fermer')break;
    if(req.type==='charger'){
      try{
        const point=JSON.parse(fs.readFileSync(process.argv[2],'utf8'));
        if(point.schema!==1||require('node:crypto').createHash('sha256').update(point.partie).digest('hex')!==req.empreinte)
          throw Error('Point modifié');
        req.partie=point.partie;
        JSON.parse(req.partie);
      }catch{
        publier({schema:1,refus:'Point de reprise invalide ou modifié.'});
        continue;
      }
    }
    publier(await commander(req));
  }
},{godot:true}).catch(e=>{publier({fatal:e.message.slice(0,240)});process.exitCode=1});
