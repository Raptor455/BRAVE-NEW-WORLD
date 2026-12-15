// Une instance par session. Ne conserve ni chemin local, ni URL, ni sauvegarde.
const fs = require('node:fs/promises');
const path = require('node:path');
const { createHash } = require('node:crypto');
const pages = ['index.html', 'bataille.html', 'naval.html'];
const sha = bytes => createHash('sha256').update(bytes).digest('hex');

module.exports = function diagnostic(root, launcher, contenu = launcher) {
  const served = new Map();
  return {
    observe(name, response) {
      // Ne jamais bloquer la navigation si la lecture de contrôle échoue.
      if (pages.includes(name) && response.status === 200) {
        try {
          served.set(name, response.clone().arrayBuffer().then(b => sha(Buffer.from(b))).catch(() => null));
        } catch { served.set(name, null); }
      }
      return response;
    },
    async report() {
      let build;
      try { build = JSON.parse(await fs.readFile(path.join(root, 'build.json'), 'utf8')); } catch {}
      const issues = [];
      if (!build?.version || !build.revision || !build.canal) issues.push('Identification incomplète');
      else if (contenu !== build.version) issues.push('Versions différentes');
      const files = await Promise.all(pages.map(async name => {
        const expected = build?.pages?.[name] || null;
        const loaded = served.has(name);
        const actual = loaded ? await served.get(name) : await fs.readFile(path.join(root, name)).then(sha, () => null);
        const ok = !!actual && actual === expected;
        if (!ok) issues.push(name + (!actual ? ' illisible' : !expected ? ' sans référence' : ' différent'));
        return {name, loaded, expected, actual, ok};
      }));
      return {launcher, version: build?.version, revision: build?.revision, canal: build?.canal, issues, files};
    }
  };
};
