'use strict';
const {ouvrir,sortie,ecrire}=require('./campagne.cjs');
const {execFileSync}=require('node:child_process');
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
async function relever(){
  const villes=['brest','larochelle','lehavre','calais','marseille','amsterdam','lisbonne','venise'];
  const groupes=[];
  for(const nom of villes){
    const n=N[NI[nom]];
    await mdEnsure(n.x-105,n.y-105,n.x+105,n.y+105);
    const points=[];
    for(let i=-24;i<=24;i++)for(let j=-24;j<=24;j++){
      const x=Math.floor((n.x+i*3.75)*2)*.5+.25,y=Math.floor((n.y+j*3.75)*2)*.5+.25;
      const [l,b]=laeaI(x,y);
      if(x>=11400||y<0)continue;
      points.push([(l-2.35)*90,(48.86-b)*111.195,mdLand(x,y),x,y]);
    }
    groupes.push({nom,points});
  }
  return groupes;
}
ouvrir(async api=>{
  await api.ev('imageCarte=()=>{};true');
  ecrire('cotes-temoin.json',await api.ev('('+relever+')()'));
}).then(()=>{
  const executable=process.env.GODOT.replace(/win64\.exe$/,'win64_console.exe');
  execFileSync(executable,['--headless','--path',path.resolve(__dirname,'..'),'--script','res://outils/cotes.gd'],
    {stdio:'inherit',timeout:120000,windowsHide:true});
  const r=JSON.parse(fs.readFileSync(path.join(sortie,'cotes-godot.json'),'utf8'));
  assert.equal(r.erreurs,0);
  assert.ok(r.maximum_km<.002);
}).catch(e=>{console.error(e);process.exitCode=1});
