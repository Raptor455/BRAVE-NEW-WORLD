extends RefCounted

# Textes du domaine « diplomatie », regroupés pour la traduction.
# Ceux qui viennent du bloc 166 sont gardés mot pour mot : les références les comparent.

const SAISONS := ["au printemps", "à l'été", "à l'automne", "à l'hiver"]
# le, à, de (DE_NOM du bloc 166) ; les États neutres en plus.
const NOMS := {
	"esp": ["l'Espagne", "à l'Espagne", "de l'Espagne"], "fra": ["la France", "à la France", "de la France"],
	"ang": ["l'Angleterre", "à l'Angleterre", "de l'Angleterre"], "hol": ["les Provinces-Unies", "aux Provinces-Unies", "des Provinces-Unies"],
	"por": ["le Portugal", "au Portugal", "du Portugal"], "sue": ["la Suède", "à la Suède", "de la Suède"],
	"dan": ["le Danemark", "au Danemark", "du Danemark"], "emp": ["l'Empereur", "à l'Empereur", "de l'Empereur"],
	"sav": ["la Savoie", "à la Savoie", "de la Savoie"],
}

const TREVE := "trêve"
const ATTAQUE_ALLIE := "vous attaquez un allié"
const TREVE_ROMPUE := "vous rompez la %s, jurée jusqu'%s"
const MOTIF_RECONNU := "motif reconnu, "
const MOTIF_FAIBLE := "motif faible, "
const SANS_MOTIF := "aucun motif ni frontière commune"
const VILLE_RENDUE := "%s leur revient"
const VILLE_CEDEE := "Ils cèdent %s"
const OR_VERSE := "%s or que vous leur versez"
const OR_RECU := "%s or qu'ils vous versent"
const LASSITUDE := "Lassitude de la guerre"
const PLUS_FORTS_QUE_EUX := "Vos forces dépassent les leurs"
const SE_CROIENT_FORTS := "Ils se croient les plus forts"
const AUTRES_ENNEMIS := "Ils ont d'autres ennemis"
const BUTS_ATTEINTS := "Ils obtiennent ce qu'ils voulaient"
const VEULENT_ENCORE := "Ils veulent encore %s"
const SANS_RAISON := "On ne traite pas sans raison"
const EN_GUERRE := "En guerre"
const ALLIEE := "Alliée"
const ALARMEE := "Alarmée"
const HOSTILE := "Hostile"
const FAVORABLE := "Favorable"
const MEFIANTE := "Méfiante"
const OUVERTE := "Ouverte"

const DEJA_EN_GUERRE := "Déjà en guerre"
const MEME_ROI := "Les deux couronnes ont le même roi : ni guerre ni rupture tant que l'union tient"
const MEME_COURONNE := "%s partage la couronne %s"
const SECOURIR := "secourir %s"
const ALLIANCE_REFUSEE := "Refus : la cour (%s) se dit %s envers vous, pas assez pour s'allier"
const PAIX_ENTRE := "Paix entre %s et %s"
const RAMENER := "ramener %s sous la couronne"
const FIN_UNION := "Fin de l'%s : %s reprend son indépendance"

const NIVEAUX_FAVEUR := {"hostile": "Hostile", "mefiante": "Méfiante", "neutre": "Neutre", "estimee": "Estimée", "favorite": "Favorite"}

# Refus des commandes.
const MAL_FORMEE := "Commande mal formée"
const PAS_VOTRE_COURONNE := "Vous ne parlez pas au nom de cette couronne"
const COURONNE_INCONNUE := "Couronne inconnue"
const PAS_EN_GUERRE := "Pas en guerre avec cette couronne"
const ATTENDRE := "Une démarche par mois : attendez encore"
const DEJA_ALLIES := "Déjà alliés"
const PAS_ALLIES := "Pas d'alliance à rompre"
const EN_GUERRE_AVEC := "Faites d'abord la paix"
const INDEMNITE_INVALIDE := "L'indemnité doit être un nombre entier, de −1 000 à 1 000"
const MEME_ROI_RUPTURE := "Les deux couronnes ont le même roi : pas de rupture tant que l'union tient"

static func le(s: String) -> String:
	return NOMS[s][0] if NOMS.has(s) else s

static func de(s: String) -> String:
	return NOMS[s][2] if NOMS.has(s) else "de " + s
