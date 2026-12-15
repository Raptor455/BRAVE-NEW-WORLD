'use strict';
const assert=require('node:assert/strict');
const {ouvrir}=require('./campagne.cjs');

// Empreintes binaires des cases et empreintes des objets dérivés après
// reconstruction des frontières et des chemins par le vrai scénario.
async function relever(){
  const h=async b=>{
    const somme=new Uint8Array(await crypto.subtle.digest('SHA-256',b));
    return Array.from(somme).map(x=>x.toString(16).padStart(2,'0')).join('');
  };
  const objet=o=>h(new TextEncoder().encode(JSON.stringify(o)));
  return {
    cache:!!window.__provinces55,
    dessin:await Promise.all([h(TLAB.lab),objet(CELL.map(n=>n?.pts)),objet(BORDER),
      objet(EDGES),objet(N.map(n=>[n.id,n.x,n.y]))])
  };
}
async function essai(godot){
  const debut=Date.now();
  const {cache,dessin}=await ouvrir(({ev})=>ev('('+relever+')()'),{godot});
  console.log({cache,ms:Date.now()-debut,dessin});
  assert.equal(cache,godot);
  return dessin;
}
(async()=>assert.deepEqual(await essai(true),await essai(false)))().catch(e=>{
  console.error(e);
  process.exitCode=1;
});
