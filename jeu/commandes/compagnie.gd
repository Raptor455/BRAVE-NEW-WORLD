extends RefCounted

# Commandes du domaine « compagnie ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"creer_compagnie": preload("res://commandes/creer_compagnie.gd"),
	"signer_contrat": preload("res://commandes/signer_contrat.gd"),
	"rompre_contrat": preload("res://commandes/rompre_contrat.gd"),
	"recruter": preload("res://commandes/recruter.gd"),
	"engager_officier": preload("res://commandes/engager_officier.gd"),
	"rallier": preload("res://commandes/rallier.gd"),
	"acheter_vivres": preload("res://commandes/acheter_vivres.gd"),
	"apprendre_talent": preload("res://commandes/apprendre_talent.gd"),
}
