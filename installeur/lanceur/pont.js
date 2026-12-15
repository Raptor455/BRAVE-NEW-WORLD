'use strict';
const {contextBridge,ipcRenderer}=require('electron');
contextBridge.exposeInMainWorld('bnw',{
  ecouter:fn=>ipcRenderer.on('bnw:etat',(_,etat)=>fn(etat)),
  verifier:()=>ipcRenderer.send('bnw:commande','verifier'),
  annuler:()=>ipcRenderer.send('bnw:commande','annuler'),
  jouer:()=>ipcRenderer.send('bnw:commande','jouer')
});
