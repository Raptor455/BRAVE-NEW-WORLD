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

# Cours d'Europe (bloc 171), mot pour mot quand les références les comparent.
const TR_CLAUSES := "Vérifiez les clauses et les montants."
const TR_GUERRE := "Une paix doit précéder tout accord."
const TR_EMBARGO := "Un embargo est encore en vigueur."
const TR_DEJA := "Un engagement court déjà entre ces couronnes."
const TR_TRESOR := "Trésor insuffisant pour la signature."
const TR_NEUTRE_ALLIE := "Neutralité incompatible avec une alliance."
const TR_SUBSIDES := "Prévoyez au moins trois mois de subsides en caisse."
const TR_CAPITAL := "Le prêteur ne dispose pas du capital."
const TR_EMPRUNT := "Un emprunt est déjà en cours."
const TR_DEFAUT := "Crédit suspendu après un défaut de paiement."
const TR_RELATIONS := "Relations et confiance"
const TR_INTERET := "Intérêt commercial"
const TR_PORTS := "Accès réciproque aux ports"
const TR_LIBERTE := "Liberté diplomatique"
const TR_LIVRAISONS := "Priorité aux livraisons"
const TR_DON := "Don et subsides"
const TR_RISQUE := "Risque du crédit"
const TR_CHARGE := "Charge de la dette"
const TR_DISPOSITION := "Disposition de la cour"
const TR_CREDIT := "Crédit refusé. Le prêteur exige 45 de confiance, 150 or de réserve et limite le prêt à 40 % de sa caisse."
const TR_ENDETTEMENT := "La cour refuse un endettement aussi risqué."
const TR_PROMESSES := "La cour ne croit plus à vos promesses de neutralité."
const TR_REFUSE := "La cour refuse ces clauses."
const TR_AUDIENCE := "La cour ne vous recevra pas encore."
const TR_OFFRE_EN_COURS := "Une offre attend déjà sa réponse."
const TR_OFFRE_ABSENTE := "Cette offre n'est plus valable."
const TR_AUCUN := "Aucun traité en vigueur."
const TR_REMBOURSEMENT := "Remboursement impossible."
const TR_DENONCE := "Traité dénoncé"
const TR_ROMPU_GUERRE := "Accord rompu par la guerre"
const TR_TERMINE := "Accord terminé"
const TR_SUBSIDES_IMPAYES := "Subsides impayés"
const TR_DEFAUT_PAIEMENT := "Défaut de paiement"
const TR_ECHEANCE := "Échéance du traité"
const TR_SIGNE := "Traité signé entre %s et %s pour %d mois"
const TR_EMBARGO_IMPOSSIBLE := "Embargo impossible avec cette cour."
const TR_PAS_EMBARGO := "Aucun embargo à lever."
const LG_IMPOSSIBLE := "Ligue impossible avec cette cour (alliance, trêve, guerre ou neutralité)."
const LG_MENACE := "Adhésion refusée. Il faut une menace de 45."
const LG_DEJA := "Déjà membre de cette ligue."
const LG_FORMEE := "Ligue défensive contre %s : %s"
const AM_GUERRE := "Pas d'ambassade en temps de guerre."
const AM_EN_COURS := "Une ambassade est déjà en route."
const AM_OR := "Il faut 60 or pour l'ambassade."
const AM_RETOUR := "Retour de l'ambassade : %s accueille favorablement les émissaires"
const AM_INTERROMPUE := "La guerre a interrompu une ambassade"
const AP_IMPOSSIBLE := "Intervention devenue impossible."
const SV_DON := "Don et traité ratifié"
const SV_RATIFIE := "Traité ratifié"
const SV_EMBARGO := "Embargo commercial"
const SV_INTERVENTION := "Intervention dans la guerre"
const SV_DECLARATION := "Déclaration de guerre"
const SV_OFFENSIVE := "Offensive contre %s"
const SV_ALLIANCE := "Alliance conclue"
const SV_RUPTURE := "Alliance rompue"
const SV_PAIX := "Paix signée"
const SV_SECOURS := "Secours reçu"
const SV_SECOURS_REFUSE := "Secours refusé"
const SV_AMBASSADE := "Ambassade reçue"
const SV_TERME := "Accord mené à terme"
const NEUTRALITE := "Le traité de neutralité interdit la guerre et l'alliance : dénoncez-le d'abord"
const NOMS_COURTS := {"esp": "Espagne", "fra": "France", "ang": "Angleterre", "hol": "Provinces-Unies",
	"por": "Portugal", "sue": "Suède", "dan": "Danemark"}
const CEDEE := "%s passe à %s"
const INDEMNITE_VERSEE := "%s verse %d or"
const CHACUN_GARDE := "chacun garde ce qu'il tient"
const VILLES_INVALIDES := "Une ville des termes n'est pas en jeu dans cette guerre"
const PROPOSITION_ENVOYEE := "Proposition envoyée : la cour a trente jours pour répondre"
const LG_PAS_MEMBRE := "Vous n'êtes pas dans cette ligue."
const REVENDICATION := "revendication sur %s"
const REPRENDRE := "reprendre %s"
const FRONTIERE := "litige de frontière"
