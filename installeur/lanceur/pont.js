'use strict';
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('bnw',{
  ecouter:fn=>ipcRenderer.on('bnw:etat',(_,etat)=>fn(etat)),
  verifier:()=>ipcRenderer.send('bnw:commande','verifier'),
  godot:()=>ipcRenderer.send('bnw:commande','godot'),
  reseaux:()=>ipcRenderer.send('bnw:commande','reseaux'),
  cartes:fn=>ipcRenderer.on('bnw:reseaux',(_,cartes)=>fn(cartes)),
  invitation:fn=>ipcRenderer.on('bnw:invitation',(_,code)=>fn(code)),
  creer:(ip,couronnes,pays,reprise)=>ipcRenderer.send('bnw:commande','salon',{action:'creer',ip,couronnes,pays,reprise}),
  rejoindre:code=>ipcRenderer.send('bnw:commande','salon',{action:'rejoindre',code}),
  coop:()=>ipcRenderer.send('bnw:commande','coop'),
  importer:()=>ipcRenderer.send('bnw:commande','importer'),
  telecharger:()=>ipcRenderer.send('bnw:commande','telecharger'),
  retour:()=>ipcRenderer.send('bnw:commande','retour'),
  raccourci:()=>ipcRenderer.send('bnw:commande','raccourci'),
  archives:()=>ipcRenderer.send('bnw:commande','archives'),
  arreter:()=>ipcRenderer.send('bnw:commande','arreter')
});
