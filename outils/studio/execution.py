"""Exécution isolée, mesures et construction Windows."""
import base64
from contextlib import nullcontext
import html
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time
from atelier import ROOT, GAME, branche, charge, commun, git, lire, maintenant


def environnement():
    env = os.environ.copy()
    base = commun().parent.parent/".verification"
    d = base/"godot31"
    defaults = {"BNW_MONDE": d/"monde", "GODOT": d/"Godot_v4.7.2-stable_win64.exe",
                "BNW_NODE": d/"node-v22.24.0-win-x64/node.exe", "NODE_PATH": base/"node_modules",
                "CONTROLE_LIB": base/"vendor-terroirs", "PLAYWRIGHT_BROWSERS_PATH": d/"chromium"}
    for k, p in defaults.items():
        if p.exists():
            env.setdefault(k, str(p))
    if "BNW_NODE" not in env and shutil.which("node"):
        env["BNW_NODE"] = shutil.which("node")
    if "NODE_PATH" not in env:
        env["NODE_PATH"] = str(ROOT/"outils/controle/node_modules")
    chemins = [str(Path(sys.executable).parent), env["PATH"]]
    if "BNW_NODE" in env:
        chemins.insert(0, str(Path(env["BNW_NODE"]).parent))
    env["PATH"] = os.pathsep.join(chemins)
    return env


def besoin(env, *noms):
    for k in noms:
        if not env.get(k) or not Path(env[k]).exists():
            raise ValueError(f"Configurer {k} selon STUDIO/PROTOCOLE.md")


def isoler(env, dossier):
    e = env.copy()
    for k in ("BNW_COOP","BNW_COOP_CANAL","BNW_COOP_CLE","BNW_CONTROLE_40","BNW_TEST_COMPLET","NODE_OPTIONS"):
        e.pop(k, None)
    for k in ("APPDATA","LOCALAPPDATA","XDG_DATA_HOME","XDG_CONFIG_HOME","XDG_CACHE_HOME","BNW_ARCHIVES_TEST"):
        p = dossier/k
        p.mkdir(parents=True)
        e[k] = str(p)
    e.update(BNW_MESURES=str(dossier), BNW_PROFIL_ISOLE="oui", PYTHONUTF8="1")
    return e


def commandes(cmd, env, dossier):
    if cmd[0] == "studio-check":
        return [[sys.executable, "-B", "outils/studio/bnw.py", "audit"]]
    if cmd[0] == "godot-test":
        besoin(env,"GODOT","BNW_NODE","BNW_MONDE","NODE_PATH","PLAYWRIGHT_BROWSERS_PATH")
        return [[env["GODOT"], "--path", str(GAME), "--resolution","1600x900","--position","-30000,-30000",
                 "--audio-driver","Dummy","--single-window","--disable-crash-handler","--max-fps","200",
                 "--log-file",str(dossier/"godot.log"),"--script",f"res://outils/{cmd[1]}.gd"]]
    if cmd[0] == "portable":
        if os.name != "nt":
            raise ValueError("Construction Windows requise")
        besoin(env,"GODOT","BNW_NODE","BNW_MONDE","NODE_PATH","PLAYWRIGHT_BROWSERS_PATH")
        env.update(BNW_CONTROLE_40="1", BNW_TEST_COMPLET="1")
        dest = dossier/"portable"
        return [[sys.executable,"-B",str(GAME/"outils/portable.py"),"--destination",str(dest),
                 "--monde",env["BNW_MONDE"],"--node",env["BNW_NODE"],"--modules",env["NODE_PATH"],
                 "--godot",env["GODOT"],"--licences",str(Path(env["GODOT"]).parent),
                 "--chromium",env["PLAYWRIGHT_BROWSERS_PATH"]],
                [sys.executable,"-B","installeur/paquet-godot.py",str(dest),str(dossier/"candidat")],
                ["cmd.exe","/d","/c","Jouer.cmd"]]
    if cmd[0] == "node":
        besoin(env,"BNW_NODE")
        return [ [env["BNW_NODE"], *cmd[1:]] ]
    return [cmd]


def lancer(cmd, env, dossier):
    for args in commandes(cmd, env, dossier):
        wd = ROOT
        if args[0] == "cmd.exe":
            wd = dossier/"portable"
            env.pop("BNW_MONDE",None)
        flags = 0
        if os.name == "nt":
            flags = subprocess.CREATE_NO_WINDOW
            if env.get("BNW_STUDIO_PRIORITE") != "normale":
                flags |= subprocess.BELOW_NORMAL_PRIORITY_CLASS
        with (dossier/"sortie.log").open("ab") as f:
            r = subprocess.run(args, cwd=wd, env=env, stdout=f, stderr=subprocess.STDOUT,
                               creationflags=flags, timeout=3600)
        if r.returncode:
            print((dossier/"sortie.log").read_text(encoding="utf8", errors="replace")[-1600:])
            raise ValueError(f"Code {r.returncode} dans {dossier}")
        if args[0] == "cmd.exe":
            log = (dossier/"portable.log").read_text(encoding="utf8",errors="replace")
            if "Fin du contrôle []" not in log or "SCRIPT ERROR:" in log:
                raise ValueError("Essai portable non confirmé")
            (dossier/"candidat").rename(dossier/"zip")
    log = dossier/"godot.log"
    if log.exists() and "SCRIPT ERROR:" in log.read_text(encoding="utf8",errors="replace"):
        raise ValueError("Erreur de script Godot")


def comparer(apres, avant=None):
    def vues(d):
        m = lire(d/"mesures.json")
        if m["erreurs"] or len(m["vues"]) != 7:
            raise ValueError("Capture incomplète")
        return {v["nom"]: v for v in m["vues"]}
    nouveau = vues(apres)
    ancien = vues(avant) if avant else {}
    page = ['<!doctype html><meta charset="utf-8"><title>BNW · 1607</title>',
            '<style>body{background:#16212b;color:#f6deaa;font:18px system-ui}img{width:49%}</style>',
            '<h1>1607 · ' + ('Avant / Après' if avant else 'Relevé') + '</h1>']
    for nom in ("paris","brest","europe","detail","region","madrid","flandres"):
        v = nouveau[nom]
        page.append("<h2>"+html.escape(f"{nom} · {v['date']} · ×{v['zoom']}")+"</h2>")
        taille = None
        for d in ([avant, apres] if avant else [apres]):
            if avant and any(ancien[nom][k] != v[k] for k in ("date","jour","chef","zoom","centre")):
                raise ValueError("Cadrage ou partie différente " + nom)
            contenu = (d/(nom+".png")).read_bytes()
            if not contenu.startswith(b"\x89PNG\r\n\x1a\n") or (taille and taille != contenu[16:24]):
                raise ValueError("Image incompatible " + nom)
            taille = contenu[16:24]
            page.append('<img alt="'+nom+'" src="data:image/png;base64,'+base64.b64encode(contenu).decode()+'">')
    (apres/"vues.html").write_text("\n".join(page), encoding="utf8")


def executer(plan, a):
    if a.plan:
        for cmd in plan:
            print(*cmd)
        return
    base = ROOT/".bnw-studio/rapports"
    base.mkdir(parents=True, exist_ok=True)
    rep = Path(tempfile.mkdtemp(prefix=time.strftime("%Y%m%d-%H%M%S-"),dir=base))
    print(rep, flush=True)
    rapport = {"date": maintenant(),"branche": branche(),"head": git("rev-parse","HEAD"),
               "modifications":git("status","--short"),"resultats":[]}
    lourd = a.action != "test" or a.niveau != "rapide"
    with charge() if lourd else nullcontext():
        for i,cmd in enumerate(plan,1):
            dossier = rep/str(i)
            print(i, *cmd, flush=True)
            t = time.monotonic()
            ligne = {"commande":cmd,"succes":False}
            try:
                lancer(cmd, isoler(environnement(),dossier), dossier)
                if a.action == "capture":
                    comparer(dossier,a.avant)
                if a.action == "balance":
                    m = lire(dossier/(("temoin-" if a.temoin else "suivi-")+a.pays+".json"))
                    p = m["partie"]
                    if m["erreurs"] or not (p["fin"] or p["jour"] == a.ans*360):
                        raise ValueError("Simulation incomplète ou erreurs console")
                    print(a.pays, "jour",p["jour"],"relevés",len(p["releves"]))
                ligne["succes"] = True
            finally:
                ligne["secondes"] = round(time.monotonic()-t,2)
                rapport["resultats"].append(ligne)
                (rep/"rapport.json").write_text(json.dumps(rapport,indent=2),encoding="utf8")
    print("Réussi",len(plan),"contrôles",rep)
