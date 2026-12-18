extends RefCounted

# Textes de la courbe du trésor (Caisse de la compagnie, Trésor du Gouvernement).
const T := {
	"titre": "Trésor à 90 jours",
	"actuel": "Aujourd'hui",
	"jalon": "J + %d",
	"or_court": "%s",
	"par_mois": "Solde par mois : %+d or",
	"tient": "La caisse tient au-delà de 90 jours.",
	"sous_zero": "Caisse vide dans %d jours si rien ne change.",
	"vide": "Caisse à sec : rien ne couvre la dépense.",
	"paie_manque": "La paie manquera dans %d jours si rien ne change.",
	"note_compagnie": "Solde reconduite, hors primes de contrat et butin.",
	"note_couronne": "Solde reconduit, hors achats et événements.",
}
