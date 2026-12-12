const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const diagnostic = require('../../installeur/diagnostic');

function fixture(t, version='1.2.3') {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'bnw-'));
  t.after(() => fs.rmSync(root,{recursive:true,force:true}));
  const build = {version, revision:'a'.repeat(40), canal:'stable', pages:{}};
  for (const name of ['index.html','bataille.html','naval.html']) {
    const data = name+'\r\n';
    fs.writeFileSync(path.join(root,name), data);
    build.pages[name] = crypto.createHash('sha256').update(data).digest('hex');
  }
  fs.writeFileSync(path.join(root,'build.json'),JSON.stringify(build));
  return {root, diag:diagnostic(root,'1.2.3')};
}
test('réponse servie intacte et deux pages sur disque',async t=>{
  const {diag,root}=fixture(t);
  const res=diag.observe('index.html',new Response('index.html\r\n'));
  assert.equal(await res.text(),'index.html\r\n');
  const r=await diag.report();
  assert.deepEqual(r.files.map(f=>f.loaded),[true,false,false]);
  assert.deepEqual(r.issues,[]);
  assert.ok(!JSON.stringify(r).includes(root));
});
test('réponse périmée malgré un paquet intact, puis rechargement',async t=>{
  const {diag}=fixture(t);
  diag.observe('index.html',new Response('index.html\n'));
  assert.deepEqual((await diag.report()).issues,['index.html différent']);
  diag.observe('index.html',new Response('index.html\r\n'));
  assert.deepEqual((await diag.report()).issues,[]);
});
test('version du lanceur distincte et page absente',async t=>{
  const {diag,root}=fixture(t,'1.2.2');
  fs.unlinkSync(path.join(root,'naval.html'));
  assert.deepEqual((await diag.report()).issues,['Versions différentes','naval.html illisible']);
});
test('manifeste absent ou illisible',async t=>{
  const {diag,root}=fixture(t);
  const p=path.join(root,'build.json');
  fs.unlinkSync(p);
  assert.equal((await diag.report()).issues.length,4);
  fs.writeFileSync(p,'{');
  assert.equal((await diag.report()).issues.length,4);
});
