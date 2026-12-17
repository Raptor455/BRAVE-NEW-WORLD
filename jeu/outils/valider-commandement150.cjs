'use strict';
const assert=require('node:assert/strict');
const {ouvrir}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
if(process.env.BNW_PROFIL_ISOLE!=='oui')throw Error('Profil isolé obligatoire');
ouvrir(async api=>{
 const cmd=await connecter(api);
 await api.ev('passerEnGodot(true,true);true');
 await cmd({type:'init'});
 let chef=1;
 const voir=async(onglet,id='',action='',numero=0)=>(await cmd({type:'couronnes120',volet:116,commandement:true,onglet,chef,id,action,numero})).dossier;
 const agir=async(p,acte)=>{assert.ok(p.actions.some(x=>x.id===acte),JSON.stringify([p,acte]));const q=await voir(p.onglet,p.id,acte,p.numero);console.log(acte,q.message);assert.doesNotMatch(q.message,/impossible|périmé|insuffisant|indisponible/);return q};
 const depart=pays=>cmd({type:'depart',pays,mode:'couronne',difficulte:'normal'});
 for(const f of ['ang','por','esp','hol','fra']){
   const d=await depart(f);chef=d.chefs[0];
   for(const k of ['rangs','chefs','liaisons','recrues','reserve','service','doctrine']){
     const p=await voir(k);assert.ok(p.titre&&p.actions.length<=4);
   }
   assert.equal(await api.ev('S.gold[ME()]'),d.or);
   console.log(f,chef);
 }
 const bilan=()=>api.ev('S.armies.filter(a=>a.side===ME()&&!a.g).reduce((x,a)=>[x[0]+armyMen(a),x[1]+aFood(a),x[2]+a.units.length],[0,0,0])');
 const debut=await bilan(),chef0=chef;
 const offre=await voir('chefs');
 await agir(offre,'second');
 assert.match((await voir('chefs','0','second',offre.numero)).message,/périmé/);
 let p=await voir('rangs','0');
 await agir(p,'garde');
 assert.equal(await api.ev('S.armies.find(a=>a.id==='+chef+').units[0].gd'),1);
 p=await agir(await voir('chefs','1'),'det');
 assert.equal(p.chefs.length,4);
 chef=p.chefs.find(x=>!offre.chefs.includes(x));
 const save=await cmd({type:'sauver'});await cmd({type:'charger',partie:save.partie});
 await agir(await voir('liaisons',String(chef0)),'retour');
 assert.deepEqual(await bilan(),debut);chef=chef0;
 await agir(await voir('service','marche'),'marche/nuit');
 assert.equal(await api.ev('S.armies.find(a=>a.id===1).mo'),'nuit');
 await agir(await voir('service','marche'),'marche/col');
 await agir(await voir('reserve'),'mobiliser');
 await agir(await voir('reserve'),'renfort');
 await agir(await voir('doctrine','pays'),'adopter');
 await agir(await voir('service','place'),'sortie');
 await agir(await voir('service','mission'),'scout');
 await agir(await voir('service','place'),'entrer');
 await agir(await voir('service','travaux'),'materiel');
 p=await voir('recrues','paris');console.log(p.actions);
 await agir(p,p.actions[0].id);
 assert.ok(await api.ev('!!S.q.paris'));
 const commande=await cmd({type:'sauver'});
 const result=await api.ev('('+function(){
   const a=S.armies.find(a=>a.id===1);
   const b={att:[a.id],def:[],attMine:true,x:a.x,y:a.y,rf:1,arr:{}};
   const ratio=()=>battleMods(b,a,'att',a.units.find(u=>isCavK(UT[u.t].k))).a;
   const actif=ratio();S.commandement150.fra.doctrine='libre';
   const normal=ratio();S.commandement150.fra.doctrine='pays';
   const payload={b:{p:a.units.map(()=>({})),e:[]}};
   S.cur=b;try{addBattleMods(payload)}finally{S.cur=null}
   a.units[0].men-=150;S.day=30;window.cloture130();window.cloture130();
   return {ratio:actif/normal,corps:payload.b.corps?.p.length,garde:payload.b.p.filter(u=>u.gd).length,stock:S.commandement150.fra.reserve,manque:UT[a.units[0].t].men-a.units[0].men};
 }+')()');
 console.log(result);
 assert.equal(result.corps,2);assert.equal(result.garde,1);assert.equal(result.stock,0);
 assert.equal(result.manque,50);assert.ok(Math.abs(result.ratio-1.08)<.001);
 await cmd({type:'charger',partie:commande.partie});
 const avant=await bilan();
 p=await agir(await voir('chefs','1'),'promo');
 const autre=p.chefs.find(x=>!offre.chefs.includes(x));
 await agir(await voir('liaisons',String(autre)),'transfert');
 await agir(await voir('liaisons',String(autre)),'fusion');
 assert.deepEqual(await bilan(),avant);
 await depart('fra');
 chef=2;
 const ordre={id:chef,vers:'chambery'};
 const {prevu}=await cmd({type:'apercu',...ordre});
 await cmd({type:'ordre',...ordre,jour:prevu.jour,autorisation:prevu.autorisation});
 let fin;
 for(let i=0;i<12;i++){
   fin=await cmd({type:'pas',n:64});
   if(!fin.unites.find(a=>a.id===chef)?.route.length)break;
 }
 const siege=await voir('service','travaux');
 console.log('Siège',fin.jour,siege.detail);
 await agir(siege,'ep');
 await agir(await voir('service','travaux'),'mine');
 assert.ok(await api.ev("S.siege.chambery.sack==='ep'&&!!S.siege.chambery.mine"));
 console.log('Fin V150',debut);
},{godot:true}).catch(e=>{console.error(e);process.exitCode=1});
