'use strict';
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('bnw',{
  ecouter:fn=>ipcRenderer.on('bnw:etat',(_,etat)=>fn(etat)),
  verifier:()=>ipcRenderer.send('bnw:commande','verifier'),
  annuler:()=>ipcRenderer.send('bnw:commande','annuler'),
  jouer:()=>ipcRenderer.send('bnw:commande','jouer'),
  godot:()=>ipcRenderer.send('bnw:commande','godot'),
  coop:()=>ipcRenderer.send('bnw:commande','coop'),
  importer:()=>ipcRenderer.send('bnw:commande','importer'),
  telecharger:()=>ipcRenderer.send('bnw:commande','telecharger'),
  archives:()=>ipcRenderer.send('bnw:commande','archives'),
  arreter:()=>ipcRenderer.send('bnw:commande','arreter')
});
