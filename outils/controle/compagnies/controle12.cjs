const {chromium}=require('playwright'),path=require('path'),assert=require('node:assert/strict'),fs=require('fs');
(async()=>{
const br=await chromium.launch({executablePath:process.env.CHROME||undefined,headless:true,args:['--enable-unsafe-swiftshader','--disable-accelerated-2d-canvas']});
const errors=[];
try{
 const c=await br.newContext({offline:true,viewport:{width:1600,height:960}});
 const p=await c.newPage();p.setDefaultTimeout(50000);
 p.on('pageerror',e=>{if(errors.length>=4)return;console.log('page',e.stack.slice(0,530));errors.push(e.message)});
 p.on('console',m=>{if(m.type()==='error'&&errors.length<10){console.log(m.text().slice(0,450));errors.push(m.text())}});
 p.on('requestfailed',r=>{if(errors.length<8)console.log(r.url().slice(0,140));errors.push(r.url().slice(0,100))});
 await p.addInitScript(()=>{let n=146;Math.random=()=>((n=n*16807%2147483647)/2147483647)});
 const album=process.env.ALBUM||'../rapport/compagnies';fs.mkdirSync(path.join(__dirname,album),{recursive:true});
 const pause=n=>p.waitForTimeout(n),snap=async name=>{await pause(650);await p.screenshot({timeout:105000,path:path.join(__dirname,album,path.basename(name)+'.jpg'),quality:91})};
 const click=async sel=>{await p.locator(sel).first().click({timeout:sel==='#chgNew'?300000:65000});if(sel==='#cfGo'||sel==='#stGo'||sel==='#chgCont')await p.waitForSelector('#chg',{state:'hidden',timeout:240000})};
 const info=async()=>console.log(await p.evaluate(()=>[document.body.innerText.slice(0,760),[...document.querySelectorAll('#top button')].map(b=>[b.id,b.textContent.slice(0,10)]),window.__camp?.S?.day,window.__camp?.S?.hum]));
 try{
 console.log("Chargement",process.argv[2],process.env.JEU);await p.goto(require('url').pathToFileURL(path.resolve(process.env.JEU||'portable/index.html')).href,{timeout:300000});
 console.log('Page chargée',await p.title());await p.waitForSelector('#chgNew',{timeout:300000});await pause(1100);
 console.log('Menu de départ');await click('#chgNew');await pause(450);
 const cas=process.argv.slice(2);if(!cas.length)cas.push('colonie','delegation','nationalisation','conciliation','retrait','inspection','tutelle','nation');let erreurs=[];
 for(const [i,scenario] of cas.entries()){
  console.log("Début",scenario);
  if(i){if(await p.isVisible('#cfClose'))await click('#cfClose');await p.evaluate(()=>document.getElementById('bMenu').click());await click('#mNew');await pause(700)}
  try{
   await require('./parcours12.cjs')({p,pause,snap,click,assert,scenario});console.log('Parcours terminé',scenario)
  }catch(e){console.error(scenario,e);await snap('saison12/erreur-'+scenario);erreurs.push(scenario)}
 }
 assert.deepEqual(erreurs,[]);

 assert.equal(errors.length,0);
 }catch(e){console.log(e);await info();await snap('saison12/erreur-suite');throw e}
}finally{await br.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
