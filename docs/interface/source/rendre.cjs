// Rend les maquettes : node docs/interface/source/rendre.cjs <dossier de sortie>
const { chromium } = require('playwright');
const path = require('path');
const sortie = process.argv[2] || '/tmp/maquettes';
require('fs').mkdirSync(sortie, { recursive: true });
const page = 'file://' + path.join(__dirname, 'maquette.html');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage({ viewport: { width: 1600, height: 900 }, deviceScaleFactor: 1 });
  for (const e of ['carte', 'gouv', 'diplo']) for (const a of ['', '1']) {
    await p.goto(page + '?ecran=' + e + (a ? '&annote=1' : ''));
    await p.waitForTimeout(300);
    await p.screenshot({ path: `${sortie}/${e}${a ? '-comptee' : ''}.png` });
  }
  await b.close();
})();
