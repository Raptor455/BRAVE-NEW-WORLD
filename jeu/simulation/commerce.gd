extends RefCounted

# Domaine « commerce » de la simulation. Réservé pour la vague 3 : ce fichier
# appartient au chantier du même nom (voir STUDIO/CHANTIERS.md).
# Son état vit dans monde.etat["commerce"] (dictionnaire sauvegardé avec la partie).
# Contrat appelé par monde.gd :
#   preparer(monde)  état de départ, au lancement d'une partie neuve
#   pas(monde)       un pas de temps, dans l'ordre de Monde.DOMAINES

static func preparer(monde) -> void:
	monde.etat["commerce"] = {}

static func pas(_monde) -> void:
	pass
