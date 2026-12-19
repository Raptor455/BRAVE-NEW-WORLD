extends RefCounted

# Commandes du domaine « sièges ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).
# Les quatre choix devant une place (attendre = ne rien ordonner) et le sort de la ville.

const TYPES := {
	"siege_assaut": preload("res://commandes/siege_assaut.gd"),
	"siege_travaux": preload("res://commandes/siege_travaux.gd"),
	"siege_lever": preload("res://commandes/siege_lever.gd"),
	"siege_negocier": preload("res://commandes/siege_negocier.gd"),
	"siege_sort": preload("res://commandes/siege_sort.gd"),
	"siege_sortie": preload("res://commandes/siege_sortie.gd"),
}
