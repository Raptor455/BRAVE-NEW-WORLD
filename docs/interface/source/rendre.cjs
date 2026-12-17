// Rend les maquettes en JPEG, sous les noms du cahier :
// node docs/interface/source/rendre.cjs docs/interface
const { chromium } = require('playwright');
const path = require('path');
const sortie = process.argv[2] || '/tmp/maquettes';
require('fs').mkdirSync(sortie, { recursive: true });
const page = 'file://' + path.join(__dirname, 'maquette.html');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1600, height: 900 }, deviceScaleFactor: 1 });
  const noms = { carte: 'maquette-carte-comptee', gouv: 'maquette-gouvernement', diplo: 'maquette-diplomatie' };
  for (const e of Object.keys(noms)) for (const a of ['1']) {
    await p.goto(page + '?ecran=' + e + (a ? '&annote=1' : ''));
    await p.waitForTimeout(300);
    await p.screenshot({ path: `${sortie}/${noms[e]}.jpg`, type: 'jpeg', quality: 80 });
  }
  await b.close();
})();
