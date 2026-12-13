// Contrôle de l'identité 1607 (ticket 24) : aucune tournure de l'Antiquité ne doit s'afficher dans une partie de 1607.
//
//   node outils/controle/identite1607.js            (France)
//   node outils/controle/identite1607.js esp 120    (Espagne, 120 jours de jeu ; puissances : fra ang esp hol por)
//
// Le contrôle sert le dépôt sur un serveur local, lance une campagne de 1607 et relève tout ce qu'un joueur peut lire :
//   1. l'écran de titre et l'écran de départ (textes et infobulles) ; les infobulles de la barre du haut, bouton par bouton ;
//   2. chaque fenêtre ouverte par un bouton de l'interface, les panneaux d'une ville, d'une armée, d'une flotte et d'une
//      garnison neutre, et les fenêtres ouvertes par leur fonction (commerce de mer, partie test, à plusieurs…) ;
//   3. les tables de libellés (motions et crises du Conseil, formations, missions des agents, difficulté, bâtiments) ;
//   4. le journal et les fenêtres surgies pendant N jours de jeu, la puissance étant mise en guerre contre deux voisines ;
//   5. les types de régiments de toutes les armées, les noms d'armées et de flottes, l'escadre votée par le Conseil.
// Chaque ligne qui contient un mot de la liste ANTIQUE est un échec. « Rome » (la ville du pape) et Carthagène ne comptent pas.
// Limite : il ne voit que ce qui s'affiche pendant ce parcours ; le siège, le déploiement et la bataille restent à couvrir.
// Reproductible : Math.random est remplacé par un générateur à graine fixe (1607 ; IDENTITE_GRAINE=n pour une autre partie).
// Hors ligne : CONTROLE_LIB comme pour controle.js. Autonome : il n'est pas appelé par controle.js.
const { chromium } = require('playwright');
const http = require('http'), fs = require('fs'), path = require('path');
const DEPOT = path.resolve(__dirname, '..', '..'), BOUCLE = '/* ================= BOUCLE', LIB = process.env.CONTROLE_LIB;
const PK = (process.argv[2] || 'fra'), JOURS = +(process.argv[3] || 90), GRAINE = +(process.env.IDENTITE_GRAINE || 1607);
const ANTIQUE = /Carthag(?!ène)|Alliés de Rome|Hannibal|Scipion|Barcide|\bBarca\b|[Ss]énat|[Cc]onsul(?!t)|[Ll]égion|[Éé]léphant|[Rr]omaine?s?\b|[Pp]unique|av\. J\.-C\.|citoyenne|[Cc]itoyens?\b|pleins pouvoirs|colonie latine|allié italien|[Gg]alères?\b|[Tt]rières?\b|[Qq]uinquérème|[Vv]élite|[Hh]oplite|[Pp]halang|[Tt]ribuns?\b|[Dd]ictateur|[Hh]astat|[Tt]riaire|[Ff]rondeur|[Jj]avelot|[Ss]arisse|\b[Gg]laive|[Pp]ilum|Roma [Dd]elenda|\b[Bb]ellum\b|[Mm]acédo|Syracuse|[Nn]umid|[Gg]aulois/;
function libFile(u) { if (!LIB) return null; const dirs = fs.readdirSync(LIB);
  const find = (pkg, rel) => { const d = dirs.find(x => x.startsWith(pkg) && fs.statSync(path.join(LIB, x)).isDirectory()); return d && path.join(LIB, d, 'package', rel); };
  const T = [[/d3-delaunay/, find('d3-delaunay', 'dist/d3-delaunay.min.js')], [/three\.min\.js/, find('three', 'build/three.min.js')], [/GLTFLoader/, find('three', 'examples/js/loaders/GLTFLoader.js')],
    [/FBXLoader/, find('three', 'examples/js/loaders/FBXLoader.js')], [/fflate/, find('three', 'examples/js/libs/fflate.min.js')], [/peerjs/, find('peerjs', 'dist/peerjs.min.js')]];
  for (const [r, f] of T) if (r.test(u) && f && fs.existsSync(f)) return f; return null; }
function serveur() { const srv = http.createServer((q, r) => {
    let p = decodeURIComponent(q.url.split('?')[0].split('#')[0]); if (p === '/') p = '/index.html';
    const f = path.join(DEPOT, path.normalize(p).replace(/^([/\\])+/, ''));
    if (!f.startsWith(DEPOT) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { r.writeHead(404); r.end(); return; }
    let corps = fs.readFileSync(f);
    if (p === '/index.html') { const t = corps.toString('utf8'), i = t.lastIndexOf(BOUCLE); if (i > 0) corps = Buffer.from(t.slice(0, i) + 'window.__ev=c=>eval(c);\n' + t.slice(i), 'utf8'); }
    r.writeHead(200, { 'content-type': p.endsWith('.html') ? 'text/html; charset=utf-8' : 'application/octet-stream' }); r.end(corps); });
  return new Promise(ok => srv.listen(0, () => ok(srv))); }
// tout le texte visible, plus les infobulles et libellés des éléments visibles
const TEXTE = `(()=>{const o=[];const w=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT);let n;while(n=w.nextNode()){const e=n.parentElement;if(!e||/SCRIPT|STYLE/.test(e.tagName))continue;const t=n.nodeValue.trim();if(t&&e.offsetParent!==null)o.push(t)}
 document.querySelectorAll('[title],[data-tt],[placeholder],[aria-label]').forEach(e=>{if(e.offsetParent===null)return;for(const a of ['title','data-tt','placeholder','aria-label']){const v=e.getAttribute(a);if(v)o.push('['+a+'] '+v)}});return o})()`;

(async () => {
  const srv = await serveur(), br = await chromium.launch(), ctx = await br.newContext({ viewport: { width: 1600, height: 900 } });
  if (LIB) await ctx.route(/^https?:\/\/(?!localhost)/, rt => { const u = rt.request().url(), f = libFile(u);
    if (f) return rt.fulfill({ body: fs.readFileSync(f), contentType: 'application/javascript' }); if (/fonts/.test(u)) return rt.fulfill({ body: '', contentType: 'text/css' }); return rt.abort(); });
  // hasard fixé : la même graine donne la même partie (nations, levées, événements), donc le même relevé d'une fois sur l'autre
  await ctx.addInitScript(g => { let a = g >>> 0; Math.random = () => { a = (a + 0x6D2B79F5) >>> 0; let t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }, GRAINE);
  const p = await ctx.newPage(), errs = []; p.on('pageerror', e => errs.push(String(e.message).slice(0, 300)));
  // une correction du bloc 164 qui échoue s'écrit dans la console (« [identité 1607] … ») sans arrêter le jeu : c'est un échec du contrôle
  p.on('console', m => { if (m.type() === 'error' && m.text().includes('[identité 1607]')) errs.push('console · ' + m.text().slice(0, 300)); });
  const releve = new Map(); // ligne -> où elle a été lue
  const note = (ou, L) => { for (const l of L) if (l && !releve.has(l)) releve.set(l, ou); };
  const ev = c => p.evaluate(c => window.__ev(c), c);
  await p.goto(`http://localhost:${srv.address().port}/index.html`); await p.waitForSelector('#chgNew', { state: 'visible', timeout: 120000 }); await p.waitForTimeout(1500);
  note('écran de titre', await p.evaluate(TEXTE));
  await p.click('#chgNew'); await p.waitForTimeout(600);
  for (const k of ['fra', 'ang', 'esp', 'hol', 'por'].filter(k => k !== PK).concat(PK)) { await p.evaluate(k => document.querySelector(`#stPeo [data-peo="${k}"]`).click(), k); await p.waitForTimeout(150); note('écran de départ · ' + k, await p.evaluate(TEXTE)); }
  await p.evaluate(() => document.getElementById('stGo').click());
  await p.waitForFunction(() => typeof window.__ev === 'function' && !(document.querySelector('#chgNew') || {}).offsetParent && document.getElementById('mGo'), null, { timeout: 90000 }).catch(() => {});
  await p.waitForTimeout(2500); note('présentation de la campagne', await p.evaluate(TEXTE));
  await p.evaluate(() => { const b = document.getElementById('mGo'); if (b) b.click(); }); await p.waitForTimeout(1200);
  // 2. chaque bouton visible de l'interface
  const B = await p.evaluate(() => [...document.querySelectorAll('button')].filter(b => b.offsetParent && !/^(×|Pause)/.test(b.innerText.trim())).map((b, i) => { b.setAttribute('data-id1607', i); return [i, b.id || b.innerText.trim().split('\n')[0]]; }));
  for (const [i, nom] of B) { await p.evaluate(i => { const b = document.querySelector(`[data-id1607="${i}"]`); if (b) b.click(); }, i); await p.waitForTimeout(600);
    note('bouton ' + nom, await p.evaluate(TEXTE)); await ev(`(()=>{try{closeModal()}catch(e){}})()`); await p.keyboard.press('Escape'); await p.waitForTimeout(150); }
  await ev(`(()=>{try{closeModal()}catch(e){}})()`);
  // infobulles de la barre du haut (bloc 059) : elles ne s'affichent qu'au survol, on survole donc chaque bouton, menus repliés compris
  note('infobulle de la barre du haut', await p.evaluate(() => { const o = []; for (const e of document.querySelectorAll('#top button, #top [data-tt], #top [title]')) {
    e.dispatchEvent(new MouseEvent('mouseover', { bubbles: true })); const t = document.querySelector('.ui-tt.on'); if (t) o.push('[infobulle] ' + t.textContent.trim());
    e.dispatchEvent(new MouseEvent('mouseout', { bubbles: true })); } return o; }));
  // 2 bis. panneaux d'une ville, d'une armée et d'une flotte du joueur (onglets cachés compris), puis fenêtres ouvertes par leur fonction
  const TOUT = `(()=>{const o=[];for(const id of ['side','mcard']){const r=document.getElementById(id);if(!r)continue;const w=document.createTreeWalker(r,NodeFilter.SHOW_TEXT);let n;while(n=w.nextNode()){const t=n.nodeValue.trim();if(t)o.push(t)}
    r.querySelectorAll('[title],[data-tt],[aria-label]').forEach(e=>{for(const a of ['title','data-tt','aria-label']){const v=e.getAttribute(a);if(v)o.push('['+a+'] '+v)}})}return o})()`;
  const panneau = async (nom, code) => { const r = await ev(`(()=>{try{${code};renderAll();return 1}catch(e){return String(e&&e.message||e)}})()`); await p.waitForTimeout(400); note(nom + (r === 1 ? '' : ' (non ouvert : ' + r + ')'), await p.evaluate(TOUT)); };
  await panneau('panneau de ville', `const me=ME(),n=N[capOf(me)]||N.find(n=>ownerN(n.i)===me);sel={n:n.i}`);
  await panneau('panneau d’armée', `const a=S.armies.find(a=>a.side===ME()&&!a.g&&!a.dead);sel={a}`);
  await panneau('panneau de flotte', `const f=S.fleets.find(f=>f.side===ME());sel={f}`);
  await panneau('panneau de garnison neutre', `const a=S.armies.find(a=>a.g&&!a.dead&&S.fac&&S.fac[a.side]);sel={a}`);
  for (const fn of ['openTrade', 'openMP', 'openChron', 'openGens', 'openEco', 'openDip', 'openAgents', 'openJournal', 'openScen', 'openMenu'])
    { await panneau('fenêtre ' + fn, `sel=null;if(typeof ${fn}!=='function')throw new Error('absente');${fn}()`); await ev(`(()=>{try{closeModal()}catch(e){}})()`); }
  await ev(`(()=>{sel=null;try{closeModal()}catch(e){};renderAll()})()`);
  // 3. tables de libellés, lues comme le jeu les affiche (bnwTxt)
  note('tables de libellés', await ev(`(()=>{const o=[],f=v=>{try{return bnwTxt(String(typeof v==='function'?v({nm:'X'}):v))}catch(e){return ''}};
    try{for(const m of senList()){o.push(f(m.n));o.push(f(m.d))}}catch(e){}
    try{for(const k in SEN_O){o.push(f(SEN_O[k].n));o.push(f(SEN_O[k].d))}}catch(e){}
    try{for(const k in SEN_C){const C=SEN_C[k];o.push(f(C.t));o.push(f(C.d));for(const x of C.o)o.push(f(x[0]))}}catch(e){}
    try{for(const k in FORM){o.push(f(FORM[k].n));o.push(f(FORM[k].d));o.push(f(QUOTE[k]))}}catch(e){}
    try{for(const k of Object.keys(MISS)){o.push(f(MISS[k].n));o.push(f(MISS[k].txt))}}catch(e){}
    try{for(const k in DIFF){o.push(f(DIFF[k].n));o.push(f(DIFF[k].d))}}catch(e){}
    try{for(const k in BLD){o.push(f(BLD[k].n));o.push(f(BLD[k].txt))}}catch(e){}
    try{for(const k in TT){o.push(f(TT[k][0]));o.push(f(TT[k][1]))}}catch(e){}
    return o})()`));
  // 4. journal et fenêtres pendant JOURS jours, en guerre
  await ev(`(()=>{window.__id1607=[];const strip=h=>{const d=document.createElement('div');d.innerHTML=String(h).replace(/<(\\/?)(p|div|h\\d|li|td|th|tr|br|button|span|b|i)\\b/g,' <$1$2');const o=[(d.textContent||'')];d.querySelectorAll('[title],[data-tt]').forEach(e=>{for(const a of['title','data-tt']){const v=e.getAttribute(a);if(v)o.push('['+a+'] '+v)}});return o.join(' ¶ ')};
    const _l=log;log=function(t){try{__id1607.push(bnwTxt(String(t)).replace(/<[^>]+>/g,''))}catch(e){}return _l.apply(this,arguments)};
    const _m=modal;modal=function(h){try{__id1607.push(bnwTxt(strip(h)))}catch(e){}return _m.apply(this,arguments)};
    const me=ME();for(const o of sidesList().filter(s=>s!==me).slice(0,2)){try{setRel(me,o,'war')}catch(e){}}S.gold[me]=(S.gold[me]||0)+3000;return 1})()`);
  let fin = {};
  for (let j = 0; j < JOURS; j += 30) fin = await ev(`(()=>{const err=[];for(let i=0;i<120;i++){if(S.over)break;try{S.paused=false;tick(.25)}catch(e){err.push(String(e&&e.message||e).slice(0,160))}
      const md=document.getElementById('modal');if(md&&!md.hidden){try{closeModal()}catch(e){}}if(S.cur){try{applyResult(S.cur,autoResolve(S.cur))}catch(e){}S.cur=null}}
      return JSON.stringify({jour:Math.round(S.day),fin:S.over||0,err:[...new Set(err)].slice(0,3)})})()`).then(JSON.parse);
  note('journal et fenêtres en ' + JOURS + ' jours', await ev(`[...new Set(__id1607)]`));
  // 5. régiments, armées et flottes : plus aucun type de régiment antique, plus de nom « du Sénat » ; la motion « Armer une escadre »
  //    donne des navires de 1607 sous un nom de 1607
  const reg = await ev(`(()=>{const ANT=['lib','iber','gaul','sling','hcav','ncav','eleph','legion','velites','rcav','acav','phalange','hypasp','peltaste','cretois','compagnons','thessal','athoplites','thureo','athpelt','hippeis','scythes'];
    let esc='';try{if(senPortI()>=0){SEN_M.flotte.run();const f=S.fleets[S.fleets.length-1];esc=f.name+' : '+Object.keys(f.ships).filter(k=>f.ships[k]).join('+')}}catch(e){esc='erreur '+e.message}
    return JSON.stringify({ant:S.armies.filter(a=>!a.dead).flatMap(a=>a.units.filter(u=>ANT.includes(u.t)).map(u=>a.name+' : '+u.t)).slice(0,8),
      noms:S.armies.map(a=>a.name).concat(S.fleets.map(f=>f.name)).filter(n=>/Sénat|Carthage|Hannibal/.test(n)).slice(0,8),esc})})()`).then(JSON.parse);
  note('régiments antiques', reg.ant.map(x => 'régiment antique · ' + x + ' (éléphant, légion ou autre type de la Méditerranée)'));
  note('noms d’armées et de flottes', reg.noms.map(x => 'nom antique · ' + x));
  if (/quin|tri\b|trans|Sénat|erreur/.test(reg.esc)) note('motion Armer une escadre', ['galère ou Sénat dans l’escadre votée · ' + reg.esc]);
  await p.waitForTimeout(300); note('interface en fin de parcours', await p.evaluate(TEXTE));
  await br.close(); srv.close();
  const restes = [...releve].filter(([l]) => ANTIQUE.test(l));
  console.log(`Identité 1607 · ${PK} · graine ${GRAINE} · ${releve.size} lignes lues, ${JOURS} jours joués (jour ${fin.jour}) · escadre votée : ${reg.esc || 'aucun port'}`);
  if (process.env.IDENTITE_LISTE) for (const [l, ou] of releve) if (ou.includes(process.env.IDENTITE_LISTE)) console.log(`LU     [${ou}] ${l.slice(0, 200)}`);
  for (const [l, ou] of restes) console.log(`RESTE  [${ou}] ${l.slice(0, 300)}`);
  if (errs.length || (fin.err || []).length) console.log('ERREURS de la page : ' + JSON.stringify(errs.slice(0, 3).concat(fin.err || [])));
  const ok = !restes.length && !errs.length && !(fin.err || []).length;
  console.log(ok ? 'OK    aucune tournure antique affichée' : `ÉCHEC ${restes.length} tournure(s) antique(s) affichée(s)`);
  process.exit(ok ? 0 : 1);
})().catch(e => { console.error(e); process.exit(2); });
