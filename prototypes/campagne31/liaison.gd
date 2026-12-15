extends RefCounted

signal arrivee(requete: Dictionary, resultat: Dictionary, ms: float)
signal incident(message: String)

var processus := {}
var attente: Array[Dictionary] = []
var requete := {}
var debut := 0
var tampon := PackedByteArray()
var pret := false
var mesures := []
var marche := preload("res://deplacement.gd").new()
var verification := 0

func ouvrir(point: String):
	var node := ProjectSettings.globalize_path("res://moteur/node.exe")
	if not FileAccess.file_exists(node):
		node = OS.get_environment("BNW_NODE")
	if node.is_empty():
		incident.emit("Mode atlas • Moteur de campagne absent")
		return
	var duo := OS.get_environment("BNW_COOP") in ["hote","invite"]
	var fichier := ProjectSettings.globalize_path("res://outils/synchro.cjs" if duo else "res://outils/liaison.cjs")
	processus = OS.execute_with_pipe(node, [fichier,ProjectSettings.globalize_path(point)], false)
	if processus.is_empty():
		incident.emit("Impossible de démarrer la campagne")
		return
	ajouter({"type":"init"})

func ajouter(cmd: Dictionary):
	if not processus.is_empty():
		attente.push_back(cmd)

func libre() -> bool:
	return pret and requete.is_empty() and attente.is_empty()

func envoyer():
	if processus.is_empty():
		return
	var canal: FileAccess = processus.stdio
	if requete.is_empty() and not attente.is_empty():
		requete = attente.pop_front()
		requete.schema = 1
		debut = Time.get_ticks_usec()
		# Le tube non bloquant ne doit recevoir que des commandes courtes.
		# Le moteur lit le fichier de test convenu au lancement pour F9.
		var message := requete.duplicate()
		message.erase("etape")
		marche.preparer(message)
		var ligne := JSON.stringify(message,"",true,true)
		# Ne jamais saturer le tube non bloquant, même sur un ordre groupé.
		if message.has("deplacements53") and ligne.to_utf8_buffer().size()>3800:
			message.erase("deplacements53")
			ligne=JSON.stringify(message,"",true,true)
		canal.store_line(ligne)
		canal.flush()

func lire():
	if processus.is_empty():
		return
	var maintenant := Time.get_ticks_msec()
	if maintenant>=verification:
		verification=maintenant+500
		if not OS.is_process_running(processus.pid):
			echec("Simulation interrompue")
			return
	envoyer()
	if requete.is_empty():
		return
	var canal: FileAccess = processus.stdio
	for i in 100:
		var bloc := canal.get_buffer(65536)
		if bloc.is_empty():
			break
		tampon.append_array(bloc)
		if tampon.size()>67108864:
			echec("Réponse de campagne trop volumineuse")
			return
		if tampon[-1] == 10:
			var reponse = JSON.parse_string(tampon.get_string_from_utf8())
			tampon.clear()
			if not reponse is Dictionary or reponse.get("schema") != 1:
				if reponse is Dictionary:
					print(reponse.get("fatal","Réponse inconnue"))
				echec("La simulation est indisponible")
				return
			var duree := (Time.get_ticks_usec()-debut)*0.001
			var cmd := requete
			requete = {}
			pret = true
			if mesures.size()>=8192:
				mesures=mesures.slice(4096)
			mesures.append([cmd.type, duree, reponse.get("ms",0)])
			marche.relever(reponse)
			arrivee.emit(cmd,reponse,duree)
			return
	if Time.get_ticks_usec()-debut > 120000000:
		echec("La simulation ne répond plus")

func echec(texte: String):
	var erreur: FileAccess = processus.stderr
	print(erreur.get_buffer(4096).get_string_from_utf8())
	fermer()
	incident.emit(texte)

func fermer():
	if not processus.is_empty():
		var canal: FileAccess = processus.stdio
		if OS.is_process_running(processus.pid):
			canal.store_line('{"type":"fermer"}')
			canal.flush()
		canal.close()
		processus.clear()
	marche.segments=[]
	attente.clear()
	requete = {}
	tampon.clear()
	pret = false
