// Uniquement sur le compte vierge des machines éphémères du workflow.
const { _electron } = require('playwright');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
async function main() {
  assert.equal(process.env.GITHUB_ACTIONS, 'true');
  assert.equal(process.env.RUNNER_ENVIRONMENT, 'github-hosted');
  const [executablePath, mode] = process.argv.slice(2);
  const backup = path.join(process.env.RUNNER_TEMP, 'campagne.json');
  const app = await _electron.launch({executablePath, timeout: 90000});
  try {
    const p = await app.firstWindow({timeout: 90000});
    p.setDefaultTimeout(90000);
    await p.waitForSelector('#chgNew');
    assert.equal(await app.evaluate(({app}) => app.getVersion()), mode==='ancien'?'233.0.5':process.env.BNW_VERSION);
    if (mode!=='ancien') {
      await p.click('#chgAbout');
      await p.waitForSelector('#bnwAbout button:first-child:enabled');
      const text = await p.inputValue('#bnwAbout textarea');
      assert.ok(text.includes(process.env.BUILD_SHA) && text.includes('correspondent') && text.includes('dernière réponse servie'));
      assert.match(text,/Canal +essai/);
      await p.keyboard.press('Escape');
    }
    const lire = () => p.evaluate(()=>JSON.parse(localStorage.getItem('bnw.monde.v1')));
    if (mode==='reprise') {
      const prev = JSON.parse(fs.readFileSync(backup,'utf8'));
      const now = await lire();
      for(const key of ['day','gold','peo','started']) assert.deepEqual(now[key],prev[key],key);
      await p.click('#chgCont');
    } else {
      await p.click('#chgNew');
      await p.click('#stPeo [data-peo=fra]');
      await p.click('#stGo');
      await p.click('#mGo');
      await p.click('#bPause');
      await p.waitForFunction(()=>JSON.parse(localStorage.getItem('bnw.monde.v1'))?.day >= 1);
      await p.click('#bPause');
    }
    await p.click('[data-g=mer]');
    await p.click('[data-nv=bAtlantique]');
    await p.waitForSelector('#atlA');
    await p.waitForFunction(()=>JSON.parse(localStorage.getItem('bnw.monde.v1'))?.started);
    const save = await lire();
    assert.ok(save.gold && Number.isFinite(save.day));
    fs.writeFileSync(backup,JSON.stringify(save));
    console.log('Campagne et Compagnie vérifiées',mode,save.day);
  } finally { await app.close(); }
}
main().catch(e=>{console.error(e);process.exitCode=1});
