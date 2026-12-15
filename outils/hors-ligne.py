#!/usr/bin/env python3
"""Produit une édition navigateur de BNW jouable par ouverture de index.html.
Usage : python3 outils/hors-ligne.py DOSSIER_VENDOR NOUVEAU_DOSSIER
Même arborescence vendor que pour installeur/preparer_jeu.py.
"""
import base64
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
vendor, out = (Path(a).resolve() for a in sys.argv[1:3])
if out.exists() or not vendor.is_dir():
    sys.exit("Le dossier vendor doit exister et la destination doit être nouvelle.")

def data(file):
    return base64.b64encode(file.read_bytes()).decode('ascii')

def unique(text, old, new):
    if text.count(old) != 1:
        raise ValueError("Réviser le raccord de l'édition navigateur pour " + old[:70])
    return text.replace(old, new)

# La coquille de bureau conserve son propre protocole et ses propres empreintes.
with tempfile.TemporaryDirectory() as tmp:
    prepared = Path(tmp) / 'jeu'
    subprocess.run([sys.executable, str(ROOT/'installeur/preparer_jeu.py'), str(ROOT),
                    str(vendor), str(prepared)], check=True)
    out.mkdir(parents=True)
    shutil.copytree(prepared/'lib', out/'lib')
    for page in ('index.html','naval.html','bataille.html'):
        h = (prepared/page).read_text(encoding='utf-8')
        h = h.replace('window.BELLUM_APP=1','window.BELLUM_APP=0',1)
        if page == 'index.html':
            # Chromium protège le Canvas si l'image est lue directement en file://.
            # Les tuiles sont chargées à la demande sans serveur ni changement de sécurité.
            h = unique(h, '<head>', '<head><script src="carte/lecteur.js"></script>')
            h = unique(h, 'function mdImg(src){return new Promise((ok,ko)=>{const im=new Image();',
                       'async function mdImg(src){src=await BNWCarte.image(src);return new Promise((ok,ko)=>{const im=new Image();')
            for nom in ('monde','cotes','fleuves'):
                h = unique(h, "fetch(MD.url+'"+nom+".json').then(r=>r.json())",
                           "Promise.resolve(BNWCarte.json."+nom+")")
        if page == 'bataille.html':
            h = unique(h,"?'./':'campagne.html'", "?'index.html':'campagne.html'")
        (out/page).write_text(h, encoding='utf-8')

source = ROOT/'carte/monde'
fichiers = {n:json.loads((source/(n+'.json')).read_text(encoding='utf-8')) for n in ('monde','cotes','fleuves')}
images = 0
for image in sorted(source.rglob('*')):
    if image.suffix.lower() not in ('.png','.webp'):
        continue
    key = image.relative_to(ROOT).as_posix()
    dest = out/(key+'.js')
    dest.parent.mkdir(parents=True,exist_ok=True)
    dest.write_text('BNWCarte.recu('+json.dumps(key)+',"data:image/'+image.suffix[1:]+';base64,'+data(image)+'");\n', encoding='utf-8')
    images += 1

loader = """const BNWCarte=(()=>{
  const attente=new Map();
  function image(nom){
    if(attente.has(nom))return attente.get(nom).promise;
    const script=document.createElement('script');
    let ok,ko;
    const promise=new Promise((a,b)=>{ok=a;ko=b});
    attente.set(nom,{promise,ok});
    script.onload=script.onerror=()=>{
      script.remove();
      if(attente.get(nom)?.promise===promise){attente.delete(nom);ko(new Error('Tuile indisponible '+nom))}
    };
    script.src=nom+'.js';document.head.appendChild(script);return promise
  }
  function recu(nom,url){const a=attente.get(nom);if(a){attente.delete(nom);a.ok(url)}}
  return {image,recu,json:""" + json.dumps(fichiers,separators=(',',':')) + "}})();\n"
(out/'carte/lecteur.js').write_text(loader,encoding='utf-8')
shutil.copytree(ROOT/'carte/art',out/'carte/art')
css = out/'lib/polices.css'
texte = re.sub(r'url\(\./polices/([\w.-]+\.woff2)\)',
               lambda m:'url(data:font/woff2;base64,'+data(out/'lib/polices'/m[1])+')',
               css.read_text(encoding='utf-8'))
css.write_text(texte,encoding='utf-8')

# Reprendre les avis de licence des dépendances distribuées.
for p in vendor.glob('*/package'):
    for file in p.iterdir():
        if file.is_file() and file.name.lower().startswith(('license','licence','ofl','notice')):
            target=out/'licences'/p.parent.name/file.name
            target.parent.mkdir(parents=True,exist_ok=True)
            shutil.copy(file,target)

exercice=json.loads((ROOT/'prototypes/godot1607/exercice.json').read_text(encoding='utf-8'))
exercice['exercicePo']=True
exercice['t']=json.loads((ROOT/'outils/banc/terrains.json').read_text(encoding='utf-8'))['Pô']['t']
exercice['b'].update(desc='Rencontre fictive du 16 mars 1607.', enemy='Espagne', terrain=exercice['t']['ter'])
menu=(ROOT/'outils/exercices-1607.html').read_text(encoding='utf-8')
sites=json.loads((ROOT/'outils/banc/terroirs-1607.json').read_text(encoding='utf-8'))
menu=unique(menu,'/* TERROIRS */null',json.dumps(sites,ensure_ascii=True,separators=(',',':')).replace('<',r'\u003c'))
for vignette in ('plaine.jpg','palmanova.jpg','escadre.jpg'):
    shutil.copyfile(ROOT/'outils/illustrations'/vignette,out/'lib'/vignette)
(out/'Batailles.html').write_text(unique(menu,'/* EXERCICE_PO */null',json.dumps(exercice,ensure_ascii=True).replace('<',r'\u003c')),encoding='utf-8')

(out/'LISEZ-MOI.txt').write_text("""BRAVE NEW WORLD · Campagne 1607 · V30.10 et batailles
Ouvrir Batailles.html pour les exercices autonomes. Ils ne modifient aucune sauvegarde de campagne.
Les cinq terrains du 16 mars 1607 s'ouvrent en pause. P affiche la reconnaissance du terrain.
Survoler les parcelles pour lire la réduction de vitesse. Échap retrouve la vue de départ et × garde la vue actuelle.
Dans une bataille terrestre, sélectionner un régiment puis appuyer sur J pour le suivre et de nouveau sur J pour revenir.
Dans une bataille solo de 1607, la touche K ouvre la vue rapprochée. Les flèches gauche et droite changent de régiment.
Depuis Batailles.html, « Voir les cuirassiers du Pô en marche » prépare un déplacement. Appuyer sur Espace pour le lancer.
Échap rend la main au joueur. Les ordres et la vitesse de la bataille sont conservés.
Extraire tout le ZIP dans un nouveau dossier, puis ouvrir index.html dans Chrome ou Edge.
Dans la campagne, placez la souris sur Paris et actionnez la molette dans les deux sens.
Le repère près des boutons + et − indique la vue active (Politique, Stratégie ou Terrain).
Maintenez la molette enfoncée pour déplacer la carte et suivre vos colonnes.
Les quartiers, champs et ombres se précisent après l’arrêt de la molette.
En cas de blocage du dessin, choisissez Partie puis Relancer la carte.
L'Atelier des régiments propose les onglets Livrées et Bibliothèque.
Conserver le dossier, le profil du navigateur et le chemin pour retrouver la sauvegarde.
L'application Windows et le navigateur conservent leurs parties séparément.
La campagne solo fonctionne hors ligne. Le multijoueur requiert une connexion.
Sources et crédits du projet https://github.com/Raptor455/BRAVE-NEW-WORLD
""",encoding='utf-8')
manifest = {p.relative_to(out).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for p in sorted(out.rglob('*')) if p.is_file()}
(out/'empreintes.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(images,'images cartographiques et',len(manifest),'fichiers préparés pour le navigateur')
