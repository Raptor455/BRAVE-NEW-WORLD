extends RefCounted

# Commandes du domaine « quebec » : la partie guidée Québec 1608. Les autres
# gestes du guide (marcher, affréter le convoi, signer le traité, livrer des
# vivres) passent par les commandes ordinaires de leur domaine.

const TYPES := {
	"quebec_commencer": preload("res://commandes/quebec/commencer.gd"),
	"quebec_choisir": preload("res://commandes/quebec/choisir.gd"),
	"quebec_fonder": preload("res://commandes/quebec/fonder.gd"),
	"quebec_innus": preload("res://commandes/quebec/innus.gd"),
}
