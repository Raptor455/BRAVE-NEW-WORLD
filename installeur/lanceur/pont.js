'use strict';
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('bnw',{
  ecouter:fn=>ipcRenderer.on('bnw:etat',(_,etat)=>fn(etat)),
  verifier:()=>ipcRenderer.send('bnw:commande','verifier'),
  godot:()=>ipcRenderer.send('bnw:commande','godot'),
  coop:()=>ipcRenderer.send('bnw:commande','coop'),
  importer:()=>ipcRenderer.send('bnw:commande','importer'),
  telecharger:()=>ipcRenderer.send('bnw:commande','telecharger'),
  retour:()=>ipcRenderer.send('bnw:commande','retour'),
  raccourci:()=>ipcRenderer.send('bnw:commande','raccourci'),
  archives:()=>ipcRenderer.send('bnw:commande','archives'),
  arreter:()=>ipcRenderer.send('bnw:commande','arreter')
});
