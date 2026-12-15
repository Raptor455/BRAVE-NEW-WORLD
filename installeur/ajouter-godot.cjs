'use strict';
// Les fichiers de Playwright, les licences et les marqueurs .gdignore font partie
// du lot scellé. Les recopier ensemble après les filtres propres à Electron.
const fs=require('node:fs/promises');
const path=require('node:path');
const {verifier}=require('./godot');
module.exports=async ({appOutDir})=>{
  const cible=path.join(appOutDir,'resources','BNW-Godot');
  const edition=require('./lanceur/edition.json');
  await fs.cp(path.join(__dirname,'godot-inclus'),cible,{recursive:true,errorOnExist:true,force:false});
  await verifier(cible,AbortSignal.timeout(180000),()=>{},edition.godot);
};
