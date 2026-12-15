'use strict';
// Cette suite ne lit aucun profil. On peut fournir BNW_MONDE_REFERENCE
// (édition web hors ligne), BNW_POINT_V31 et BNW_REFERENCE_V31 (fixtures).
const assert=require('node:assert/strict');
const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {ouvrir,ecrire}=require('./campagne.cjs');
const {connecter}=require('./simulation.cjs');
const {brancher}=require('./archives.cjs');
const racine=process.env.BNW_ARCHIVES_TEST||os.tmpdir();
fs.mkdirSync(racine,{recursive:true});
const temporaire=fs.mkdtempSync(path.join(racine,'campagne39-'));
process.env.BNW_ARCHIVES_TEST=path.join(temporaire,'Archives');
const entree=path.join(process.env.BNW_ARCHIVES_TEST,'Importer.json');
const lire=nom=>JSON.parse(fs.readFileSync(path.join(process.env.BNW_ARCHIVES_TEST,nom),'utf8'));
const bilan={imports:[],refus:0,retours:[]};

function etat(s){
  const a=s.armies.find(x=>x.id===1), mes=s.armies.filter(a=>a.side==='fra');
  return {jour:s.day,or:s.gold.fra,hommes:mes.flatMap(a=>a.units.map(u=>u.men)),
    paris:s.own.paris,lyon:s.own.lyon,position:[a.x,a.y],but:a.target,chemin:a.legs.map(q=>[q.x,q.y]),
    navires:s.fleets.filter(f=>f.side==='fra').map(f=>f.ships),commissions:s.libres?.marches||[]};
}
async function surReference(reference,action){
  const moderne=process.env.BNW_MONDE;
  process.env.BNW_MONDE=reference;
  try{return await ouvrir(action)}finally{process.env.BNW_MONDE=moderne}
}

async function valider(){
  const copies=[];
  const ancien=process.env.BNW_MONDE_REFERENCE;
  if(ancien){
    const json=await surReference(ancien,({ev})=>ev(`(()=>{
      const a=S.armies.find(x=>x.id===1),n=N[NI.rouen];
      if(!order(a,n.x,n.y,n.i))throw Error('Ordre initial refusé');
      for(let i=0;i<24;i++){S.paused=false;tick(1/64);computeVis()}
      S.paused=true;save();return JSON.stringify(load())
    })()`));
    copies.push({nom:'Référence web antérieure',json,reference:ancien});
  }
  if(process.env.BNW_POINT_V31)copies.push({nom:'Point V31',json:fs.readFileSync(process.env.BNW_POINT_V31,'utf8')});
  if(process.env.BNW_REFERENCE_V31)copies.push({nom:'Campagne V31',json:fs.readFileSync(process.env.BNW_REFERENCE_V31,'utf8')});
  await ouvrir(async api=>{
    const jeu=brancher(await connecter(api)),cmd=(type,obj={})=>jeu({type,...obj});
    await api.ev('passerEnGodot();S.paused=true;true');
    await cmd('init');
    const partie=async()=>JSON.parse((await cmd('sauver')).partie);
    const initial=await partie();
    const stable=async()=>assert.deepEqual(etat(await partie()),etat(initial));
    const refuser=async(type,obj)=>{
      const r=await cmd(type,obj);
      assert(r.refus,'Refus attendu pour '+type);
      bilan.refus++;await stable();
    };
    assert.deepEqual((await cmd('bibliotheque')).rayon,{page:0,total:0,volumes:[]});
    await refuser('inspecter');
    await refuser('importer',{empreinte:'sans contrôle'});
    const premier=await cmd('exporter');
    assert.deepEqual(etat(lire(premier.archive.fichier)),etat(initial));
    await refuser('inspecter');
    // Ce nom est créé uniquement dans un nouveau répertoire temporaire.
    const fournir=json=>fs.writeFileSync(entree,json);
    for(const data of ['', '{','[]','null','{"schema":1,"partie":"{"}',
      ...[{bnw:1701},{peo:'ang'},{hum:['fra','ang']},{cur:{att:[1]}},{over:'win'},
        {day:-10},{armies:[initial.armies[0],initial.armies[0]]},{fleets:[{}]},
        {log:[{t:'<b>Incompatible</b>'}]},{erreur:JSON.parse('{"__proto__":{}}')}
      ].map(modif=>JSON.stringify({...initial,...modif}))]){
      fournir(data);await refuser('inspecter');
    }
    const invalide=structuredClone(initial);invalide.armies[0].units[0].t='type_inconnu';
    fournir(JSON.stringify(invalide));await refuser('inspecter');
    fournir(JSON.stringify(initial));
    const vue=await cmd('inspecter');
    assert(vue.archive,vue.refus);
    fournir(JSON.stringify({...initial,day:5}));
    await refuser('importer',{empreinte:vue.archive.empreinte});
    const nom=premier.archive.fichier;
    const originale=path.join(process.env.BNW_ARCHIVES_TEST,nom);
    const contenu=fs.readFileSync(originale);
    const voir=page=>cmd('bibliotheque',{page}).then(r=>r.rayon);
    let liste=await voir(42);
    assert.equal(liste.total,1);
    assert.equal(liste.page,0);
    const item=liste.volumes[0];
    assert.equal(item.fichier,nom);
    assert.equal(item.empreinte,premier.archive.empreinte);
    for(const rang of [null,99,-1,'0'])await refuser('inspecter',{rang,empreinte:item.empreinte});
    await refuser('inspecter',{rang:0,empreinte:'ancienne'});
    const param={rang:0,empreinte:item.empreinte};
    fs.appendFileSync(originale,' ');
    await refuser('inspecter',param);
    fs.writeFileSync(originale,contenu);
    const verifie=await cmd('inspecter',param);
    assert.equal(verifie.archive.fichier,nom);
    fs.appendFileSync(originale,' ');
    await refuser('importer',{empreinte:item.empreinte});
    fs.writeFileSync(originale,contenu);
    for(let k=0;k<4;k++)await cmd('exporter');
    fs.writeFileSync(path.join(process.env.BNW_ARCHIVES_TEST,'Avant-import-1607-J9-abcd0001.json'),'{');
    fs.writeFileSync(path.join(process.env.BNW_ARCHIVES_TEST,'Libre.json'),'{}');
    const pages=await Promise.all([voir(-5),voir(10)]);
    assert.equal(pages[0].total,6);
    assert.equal(pages[1].page,1);
    assert.equal(pages[1].volumes.length,2);
    const livres=pages.flatMap(p=>p.volumes);
    assert.equal(new Set(livres.map(v=>v.fichier)).size,6);
    assert.equal(livres.filter(v=>v.invalide&&v.secours).length,1);
    await stable();
    console.log('Refus et conservation de la partie',bilan.refus);
    const ordre=await cmd('ordre',{id:1,vers:'rouen'});
    assert(ordre.ordre);
    await cmd('pas',{n:24});
    const enRoute=await partie();
    copies.push({nom:'Campagne courante',json:JSON.stringify(enRoute),reference:process.env.BNW_MONDE});
    if(!process.env.BNW_POINT_V31)copies.push({nom:'Enveloppe Godot',json:JSON.stringify({schema:1,partie:JSON.stringify(enRoute)})});
    for(const c of copies){
      fournir(c.json);
      const brut=JSON.parse(c.json), s=brut.partie?JSON.parse(brut.partie):brut;
      const avant=await partie();
      const debut=Date.now();
      const r=await cmd('inspecter');
      assert(r.archive,c.nom+' · '+r.refus);
      const a=r.archive;
      assert.equal(a.format,brut.partie?'Point Godot':'Campagne web');
      assert.equal(a.jour,s.day);
      assert.equal(a.or,s.gold.fra);
      assert.deepEqual(etat(await partie()),etat(avant));
      const charge=await cmd('importer',{empreinte:a.empreinte});
      assert(charge.archive?.avant,c.nom+' · '+charge.refus);
      assert.equal(charge.pays,'fra');
      assert.equal(charge.scenario,1607);
      assert.deepEqual(etat(lire(charge.archive.avant)),etat(avant));
      assert.equal(fs.readFileSync(entree,'utf8'),c.json);
      assert.deepEqual(etat(await partie()),etat(s));
      assert((await cmd('importer',{empreinte:a.empreinte})).refus);
      const pas=await cmd('pas',{n:1});
      assert.equal(pas.jour,s.day+1/64);
      const copie=await cmd('exporter');
      assert(copie.archive?.fichier,copie.refus);
      c.export=lire(copie.archive.fichier);
      assert.deepEqual(etat(c.export),etat(await partie()));
      const stat={source:c.nom,format:a.format,date:a.date,jour:a.jour,or:a.or,hommes:a.hommes,
        navires:a.navires,commissions:s.libres?.marches.length||0,etapes:etat(s).chemin.length,
        reprise:pas.jour,ms:Date.now()-debut};
      bilan.imports.push(stat);
      console.log(stat);
    }
  });
  // Les exports sont des copies de la valeur de sauvegarde web. Le passage
  // par le stockage local ci-dessous est limité au Chromium jetable du test.
  for(const c of copies.filter(c=>c.reference)){
    const relu=await surReference(c.reference,async({ev,page})=>{
      await page.evaluate(s=>{window.__copie39=JSON.stringify(s)},c.export);
      return ev(`(()=>{
        localStorage.setItem(SAVE,window.__copie39);
        S=load();fixOldSave();afterLoad();computeVis();
        const copie=JSON.stringify(S);
        S.paused=false;tick(1/64);S.paused=true;computeVis();
        return {copie,jour:S.day}
      })()`);
    });
    assert.deepEqual(etat(JSON.parse(relu.copie)),etat(c.export));
    assert.equal(relu.jour,c.export.day+1/64);
    bilan.retours.push({source:c.nom,jour:relu.jour});
    console.log('Retour web confirmé',c.nom,relu.jour);
  }
  ecrire('archives.json',bilan);
}
valider().catch(e=>{console.error(String(e.stack||e).slice(0,1400));process.exitCode=1});
