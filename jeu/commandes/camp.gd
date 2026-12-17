extends RefCounted

# Commandes du domaine « camp ». Fichier tenu par le chantier du même nom :
# chaque type pointe vers un script qui déclare refus(monde, c) et executer(monde, c).
# Temps 1 : règles pures seulement. Les commandes installer_camp, demenager_camp,
# construire et designer_heritier arrivent au temps 2 (docs/regles/camp.md).

const TYPES := {}
