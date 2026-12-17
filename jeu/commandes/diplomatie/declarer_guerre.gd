extends RefCounted

# « par » déclare la guerre à « contre ». Toujours possible hors union, mais une
# guerre sans motif reconnu coûte de la réputation et la méfiance des cours.

const C = preload("res://commandes/diplomatie/commun.gd")
const D = preload("res://simulation/diplomatie.gd")
const T = preload("res://simulation/diplomatie_textes.gd")

static func refus(monde, c):
	var r := C.refus(monde, c, "contre")
	if r != "":
		return r
	var e: Dictionary = monde.etat.diplomatie
	if D.en_guerre(e, c.donnees.par, c.donnees.contre):
		return T.DEJA_EN_GUERRE
	if e.unions.has(D.cle(c.donnees.par, c.donnees.contre)):
		return T.MEME_ROI
	return ""

# Motifs connus du domaine : les motifs datés (Restauration…). Les revendications,
# villes perdues et frontières viendront des domaines IA et sièges (temps 2).
static func motifs(e: Dictionary, s: String, o: String) -> Array:
	var L := []
	for m in e.motifs:
		if m.s == s and m.o == o and m.fin > e.jour:
			L.append({"fort": true, "texte": m.texte})
	for x in D.allies(e, s):
		if x != o and D.en_guerre(e, x, o):
			L.append({"fort": true, "texte": T.SECOURIR % T.le(x)})
	return L

static func executer(monde, c) -> void:
	var e: Dictionary = monde.etat.diplomatie
	var a: String = c.donnees.par
	var b: String = c.donnees.contre
	var k := D.cle(a, b)
	var cout := D.cout_guerre(D.relation(e, a, b), D.treve(e, a, b), e.noms_treves.get(k, ""), motifs(e, a, b))
	e.reputation[a] = maxi(0, e.reputation.get(a, D.REPUTATION) - cout.reputation)
	if cout.mefiance:
		e.mefiance[a] = maxi(e.mefiance.get(a, 0), e.jour + cout.mefiance)
	D.declarer(e, a, b, cout.texte)
