extends RefCounted

# Commandes du domaine « camp ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).

const TYPES := {
	"installer_camp": preload("res://commandes/camp/installer.gd"),
	"demenager_camp": preload("res://commandes/camp/demenager.gd"),
	"construire": preload("res://commandes/camp/construire.gd"),
	"designer_heritier": preload("res://commandes/camp/designer_heritier.gd"),
}
