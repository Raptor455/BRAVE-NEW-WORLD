"""Compare un dossier préparé au dossier jeu extrait de l'ASAR, sans écriture."""
from argparse import ArgumentParser
from hashlib import sha256
from pathlib import Path
import json

def comparer(attendu, paquet):
    bilan = {}
    for nom in ('index.html', 'bataille.html', 'naval.html'):
        a, b = (d.joinpath(nom).read_bytes() for d in (attendu, paquet))
        statut = 'identique' if a == b else (
            'CRLF' if a.replace(b'\r\n', b'\n') == b.replace(b'\r\n', b'\n') else 'différent')
        bilan[nom] = dict(source=sha256(a).hexdigest(), paquet=sha256(b).hexdigest(), statut=statut)
    return bilan

if __name__ == '__main__':
    cli = ArgumentParser(description=__doc__)
    cli.add_argument('attendu', type=Path)
    cli.add_argument('paquet', type=Path)
    cli.add_argument('--strict', action='store_true', help='refuser aussi les différences CRLF')
    args = cli.parse_args()
    bilan = comparer(args.attendu, args.paquet)
    print(json.dumps(bilan, ensure_ascii=False, indent=2))
    admis = ['identique'] if args.strict else ['identique', 'CRLF']
    raise SystemExit(int(any(f['statut'] not in admis for f in bilan.values())))
