'use strict';
// Exécuter avec node outils/controle/controle.js seul=marches
const assert=require('node:assert/strict');
module.exports=async function marches(p){
  await p.click('#chgNew');
  await p.click('#stPeo [data-peo=esp]');
  await p.click('#stGo');await p.click('#mGo');
  await p.ev('S.paused=true;true');
  const essai=await p.ev(`(()=>{
    const m=marches22,jour=S.day,rng=Math.random,or=S.gold.esp,ancien=S.marches22;
    const siege=S.siege,blocus=S.block;
    const verifier=(v,t)=>{if(!v)throw Error(t)};
    try{
      Math.random=()=>{throw Error('Tirage de simulation dans une prévision')};
      const signature=()=>JSON.stringify([S.gold,S.com,S.marches22,S.ord]);
      const debut=signature(),a=m.calcul(30);
      m.compte('esp',a);
      verifier(signature()===debut,'La prévision modifie la partie');
      verifier(!m.decider('esp',{action:'batir',id:'paris',g:0}),'Atelier étranger');
      verifier(!m.decider('esp',{action:'batir',id:'madrid',g:3}),'Projet inexistant');
      verifier(!m.decider('esp',{action:'edit',valeur:'toString'}),'Édit inconnu');
      S.gold.esp=0;
      verifier(!m.decider('esp',{action:'batir',id:'madrid',g:0}),'Trésor insuffisant');
      S.gold.esp=or;
      verifier(m.decider('esp',{action:'batir',id:'madrid',g:0}),'Investissement');
      verifier(!m.decider('esp',{action:'batir',id:'madrid',g:1})&&S.gold.esp===or-60,'Double dépense');
      // Avant la première clôture, même une ancienne partie accepte une livraison.
      const etat=JSON.stringify(S.marches22);
      m.decider('esp',{action:'edit',valeur:'reserve'});
      const arrivage={morue:12,bois:12};
      const cadix=comNode('cadix'),initial=m.ouverture(cadix);
      verifier(m.debarquer('esp',cadix,arrivage).length>0,'Débarquement avant la première clôture');
      const port=m.present().villes.cadix;
      verifier(port.stock[0]-initial[0]===port.debarque[0],'Stock initial perdu');
      S.marches22=JSON.parse(etat);
      const avant=m.calcul(30);
      verifier(avant.villes.madrid.prod[0]>a.villes.madrid.prod[0],'Production des moulins');
      const orApres=S.gold.esp;
      S.day=30;m.clore(30);
      verifier(JSON.stringify(avant)===JSON.stringify(m.present()),'Prévision différente du règlement à carte constante');
      const inscrit=signature();m.clore(30);
      verifier(inscrit===signature()&&S.gold.esp===orApres,'Double règlement');
      save();
      const reprise=load()?.marches22;
      verifier(JSON.stringify(reprise)===JSON.stringify(m.present()),'Sauvegarde incomplète');
      verifier(JSON.stringify(m.calcul(60,reprise))===JSON.stringify(m.calcul(60)),'Reprise différente');
      verifier(m.decider('esp',{action:'edit',valeur:'reserve'}),'Édit');
      const reserve=m.calcul(60);
      verifier(!reserve.liens.some(([a,b,g])=>!g&&reserve.villes[a].side==='esp'&&reserve.villes[b].side!=='esp'),'Export de grains interdit');
      const c={morue:9,bois:6};
      const v=S.marches22.villes.cadix;v.stock=[0,0,0];
      m.debarquer('esp',comNode('cadix'),c);
      verifier(v.stock[0]>0&&v.stock[1]>0&&c.morue+v.stock[0]*.2===9&&c.bois+v.stock[1]*.1===6,'Double vente au débarquement');
      S.siege={...siege,madrid:{}};S.block={...blocus,cadix:{side:'ang'}};
      reprise.villes.madrid.stock[0]=200;
      verifier(!m.calcul(60,reprise).villes.madrid.manque[0],"Réserves ignorées en état de siège");
      reprise.villes.madrid.stock[0]=0;
      const ferme=m.calcul(60,reprise);
      verifier(!ferme.liens.some(([x,y])=>x==='madrid'||y==='madrid'),'Siège franchi');
      verifier(!ferme.liens.some(([x,y,g,q,p,eau])=>eau&&(x==='cadix'||y==='cadix')),'Port pris sous blocus');
      verifier(ferme.villes.madrid.manque[0]>0&&ferme.villes.madrid.prix[0]>avant.villes.madrid.prix[0],'Disette sans hausse du prix');
      const ville=comNode('madrid'),normal=townIncome(ville);
      S.marches22=ferme;
      verifier(ferme.villes.madrid.perte>0&&townIncome(ville)<normal,'Impôt de la ville inchangé en période de disette');
      verifier(ordParts(ville).some(([cle,t])=>cle==='pénuries'&&t<0),'Ordre public inchangé');
      S.siege=siege;S.block=blocus;
      const villes=Object.keys(a.villes);
      let r=a,liens=0,crises=0;
      const cours=new Set();
      for(let d=60;d<=720;d+=30){
        r=m.calcul(d,r);liens+=r.liens.length;
        cours.add(r.pays.esp.cours[0]);crises+=r.pays.esp.crises;
        for(const [x,y,g,q,p] of r.liens){
          verifier(x!==y&&q>0&&p>0,'Transaction vide ou inversée');
          verifier(!atWar(r.villes[x].side,r.villes[y].side),'Commerce entre ennemis')
        }
        for(const id of villes){
          const v=r.villes[id];
          for(let i=0;i<3;i++){
            const delta=v.depart[i]+v.prod[i]+v.recu[i]-v.vendu[i]-v.besoin[i]+v.manque[i]-v.perdu[i];
            verifier(delta===v.stock[i]&&v.stock[i]>=0&&Number.isInteger(delta),'Stock incohérent à '+id);
            verifier(v.recu[i]<=v.capacite[i]&&v.vendu[i]<=v.capacite[i],'Capacité dépassée');
            verifier(v.prix[i]>0&&Number.isFinite(v.prix[i]),'Prix non numérique')
          }
        }
        for(let i=0;i<3;i++)verifier(Object.values(r.villes).reduce((a,v)=>a+v.recu[i]-v.vendu[i],0)===0,'Création de marchandises')
      }
      return [villes.length,liens,cours.size,r.pays.esp.historique.length,crises]
    }finally{
      S.day=jour;Math.random=rng;S.gold.esp=or;S.siege=siege;S.block=blocus;
      if(ancien)S.marches22=ancien;else delete S.marches22
    }
  })()`);
  assert.ok(essai[0]>40&&essai[1]>0&&essai[2]>2);assert.equal(essai[3],12);
  await p.ev('openEco();true');
  await p.click('.lien22');await p.click('[data-act="edit"][data-valeur="reserve"]');
  assert.equal(await p.ev('S.marches22.choix.esp.edit'),'reserve');
  await p.click('[data-act="bien"][data-g="0"]');
  await p.click('[data-act="ville"][data-id="madrid"]');
  await p.click('[data-act="priorite"]');
  assert.equal(await p.ev('S.marches22.choix.esp.priorite'),'madrid');
  await p.click('[data-act="page"][data-valeur="routes"]');
  await p.selectOption('#filtre22','achats');
  await p.click('#mClose');
  assert.deepEqual(p.errs,[]);
  console.log('Registres, prix, flux, sauvegarde, reprise et 24 clôtures',essai);
};
