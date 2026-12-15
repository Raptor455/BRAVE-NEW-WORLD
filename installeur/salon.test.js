'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {cartes,demande}=require('./lanceur/salon');
const {commande}=require('./godot');
const chemin=require('node:path');

test('seules les IPv4 privées locales sont proposées',()=>{
  const ip=address=>({address,internal:false});
  const r=cartes({wifi:[ip('192.168.1.3'),ip('::1'),ip('8.8.8.8'),ip('127.0.0.1')],
    lan:[ip('10.0.0.2'),ip('172.31.0.1'),ip('172.32.0.1'),ip('192.168.1.3')]});
  assert.deepEqual(r,['192.168.1.3','10.0.0.2','172.31.0.1']);
});
test('le lanceur rejette les champs invalides et ne relaie que les options du jeu',()=>{
  const ip='192.168.1.2';
  const q={action:'creer',ip,couronnes:true,pays:['por','esp']};
  assert.deepEqual(demande({...q,executable:'autre'},[ip]),q);
  assert.throws(()=>demande({...q,reprise:true},[ip]));
  const reprise={action:'creer',ip,couronnes:false,reprise:true};
  assert.deepEqual(demande({...reprise,partie:'privé',chemin:'fichier'},[ip]),reprise);
  for(const champs of [{ip:'127.0.0.1'},{pays:['ang','ang']},{pays:['fra','autre']},{couronnes:1}])
    assert.throws(()=>demande({...q,...champs},[ip]));
  for(const code of [null,' ','X'.repeat(129)])assert.throws(()=>demande({action:'rejoindre',code},[]));
});
test('la ligne de commande reste fixe et distincte du duo sur le même PC',()=>{
  const c=commande('copie','salon','archives');
  assert.equal(chemin.basename(c.binaire),'node.exe');
  assert.deepEqual(c.args,[chemin.join('copie','Campagne','outils','passerelle.cjs'),'--salon119']);
  assert.equal(c.options.stdio[3],'ipc');
  assert.equal(c.options.shell,false);
  assert.equal(commande('copie',true,'archives').args[1],'--duo');
  assert.equal(chemin.basename(commande('copie',false,'archives').binaire),'godot.exe');
});
