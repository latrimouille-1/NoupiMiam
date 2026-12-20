extends RefCounted
## Données du jeu : les objets à ramasser et les étapes du méchoui de cochon de lait.
##
## Chaque étape se fait à une « station » (le chef, le feu de camp, la table ou la pince à peluches) :
## - needs    : objets à y apporter (objet -> quantité) ;
## - gestures : nombre d'appuis sur le bouton d'action une fois les objets apportés ;
## - minigame : à la place des appuis, le bouton d'action lance ce mini-jeu
##              (scripts/minigames/<minigame>.gd) ;
## - rating   : nom du mini-jeu sur l'écran de fin, s'il est noté de 1 à 3 étoiles ;
## - spawns   : objets qui apparaissent dans le pré au début de l'étape (case de la grille) ;
## - pig      : fait apparaître le cochon de lait à attraper ;
## - sound    : son joué à chaque geste (fichier assets/sounds/<sound>.wav) ;
## - product  : ce que le chef prépare avec les objets apportés (il remplace ces objets sur la table) ;
## - uses     : objets posés sur la table qu'on emporte pour cette étape (ils quittent la table une fois finie) ;
## - pops     : {indice dans spawns : objet} : en ramassant cet objet, un autre en jaillit (pièces de l'arc) ;
## - battle   : l'étape est le combat contre les pigeons pirates (scripts/battle.gd), sans bouton d'action.
## Ce qu'on apporte au chef est posé sur la table à côté de lui.
## Pour ajouter ou modifier une étape, il suffit de changer ce fichier.

const ITEMS := {
	"branche": {"name": "branche", "sprite": "branch"},
	"tige": {"name": "tige de fer", "sprite": "rod"},
	"bois": {"name": "bûche", "sprite": "log"},
	"silex": {"name": "silex", "sprite": "flint"},
	"cochon": {"name": "cochon de lait", "sprite": "pig"},
	"sel": {"name": "sel", "sprite": "jar_salt"},
	"poivre": {"name": "poivre", "sprite": "jar_pepper"},
	"ail": {"name": "poudre d'ail", "sprite": "jar_garlic"},
	"paprika": {"name": "paprika", "sprite": "jar_paprika"},
	"origan": {"name": "origan séché", "sprite": "herb_oregano"},
	"basilic": {"name": "basilic séché", "sprite": "herb_basil"},
	"thym": {"name": "thym séché", "sprite": "herb_thyme"},
	"tomate": {"name": "tomate", "sprite": "tomato"},
	"oignon": {"name": "oignon", "sprite": "onion"},
	"pain": {"name": "pain", "sprite": "bread"},
	"pomme": {"name": "pomme", "sprite": "apple"},
	# Préparés par le chef (ils ne se ramassent pas) :
	"marinade": {"name": "marinade sèche", "sprite": "bowl_marinade"},
	"farce": {"name": "farce", "sprite": "bowl_stuffing"},
	# Pour l'arc : ils sautent d'un objet ramassé (« pops »), puis on fabrique l'arc au feu de camp.
	"bois_arc": {"name": "bois d'if", "sprite": "bow_wood"},
	"corde": {"name": "corde", "sprite": "rope"},
	"fleches": {"name": "paquet de flèches", "sprite": "arrows"},
	"oeuf_or": {"name": "œuf d'or", "sprite": "golden_egg"},
}

## Flèches dans un paquet ramassé.
const ARROWS_PER_BUNDLE := 3

const STEPS := [
	{
		"id": "broche",
		"title": "Construire le tourne-broche",
		"goal": "apporte 6 branches (2 trépieds de 3 branches) et 1 tige de fer au feu de camp.",
		"station": "camp",
		"pops": {0: "fleches", 2: "bois_arc", 4: "fleches", 5: "fleches"},
		"minigame": "tripods",
		"rating": "Trépieds",
		"needs": {"branche": 6, "tige": 1},
		"action": "Construire",
		"spawns": [["branche", Vector2i(6, 20)], ["branche", Vector2i(20, 25)], ["branche", Vector2i(3, 9)],
			["branche", Vector2i(27, 15)], ["branche", Vector2i(37, 26)], ["branche", Vector2i(44, 20)], ["tige", Vector2i(41, 4)]],
		"chef": "Chef : Bonjour ! Aujourd'hui, on prépare un méchoui de cochon de lait ! D'abord, il faut un tourne-broche : deux trépieds de trois branches chacun, et une tige de fer pour la broche. Trouve six branches et la tige, et apporte-les au feu de camp.",
		"act": "Tout est là ! Plante bien les branches des deux trépieds, puis pose la broche.",
		"done": "Le tourne-broche est monté !",
	},
	{
		"id": "feu",
		"title": "Faire un feu",
		"goal": "apporte 3 bûches et 1 silex au feu de camp.",
		"station": "camp",
		"pops": {0: "fleches", 1: "corde", 3: "fleches"},
		"minigame": "fire",
		"rating": "Feu",
		"needs": {"bois": 3, "silex": 1},
		"action": "Allumer",
		"spawns": [["bois", Vector2i(30, 10)], ["bois", Vector2i(34, 23)], ["bois", Vector2i(8, 26)], ["silex", Vector2i(44, 15)]],
		"chef": "Chef : Bravo ! Maintenant, il faut un bon feu : ramasse trois bûches et un silex, et apporte-les au feu de camp.",
		"act": "Frotte le silex, puis souffle doucement sur la braise !",
		"done": "Le feu crépite !",
	},
	{
		"id": "arc",
		"title": "Fabriquer un arc",
		"goal": "apporte le bois d'if, la corde et les flèches au feu de camp.",
		"station": "camp",
		"needs": {"bois_arc": 1, "corde": 1, "fleches": 5},
		"gestures": 3,
		"action": "Fabriquer",
		"sound": "twang",
		"chef": "Chef : Le feu crépite ! Dis donc, tu as trouvé du bois d'if, une corde et des flèches en ramassant tout ça ? Avant d'aller chercher le cochon, fabrique-toi un arc au feu de camp. On ne sait jamais ce qui peut tomber du ciel…",
		"act": "Courbe le bois, tends la corde… et vérifie les flèches !",
		"done": "Ton arc est prêt, avec 15 flèches !",
	},
	{
		"id": "cochon",
		"title": "Chasser le cochon",
		"goal": "attrape le cochon de lait et ramène-le au chef.",
		"station": "chef",
		"needs": {"cochon": 1},
		"pig": true,
		"chef": "Chef : Bel arc ! Mais range-le : le cochon, on le veut entier ! Il manque le principal : un cochon de lait. Il gambade dans le pré, attrape-le et ramène-le-moi.",
		"done": "Chef : Quel beau cochon de lait !",
	},
	{
		"id": "marinade",
		"title": "La marinade",
		"goal": "rapporte au chef les épices et les herbes de la marinade.",
		"station": "chef",
		"needs": {"sel": 1, "poivre": 1, "ail": 1, "paprika": 1, "origan": 1, "basilic": 1, "thym": 1},
		"product": "marinade",
		"minigame": "dosage",
		"rating": "Marinade",
		"action": "Doser",
		"spawns": [["sel", Vector2i(4, 4)], ["poivre", Vector2i(24, 3)], ["ail", Vector2i(44, 26)], ["paprika", Vector2i(28, 27)],
			["origan", Vector2i(17, 14)], ["basilic", Vector2i(38, 12)], ["thym", Vector2i(10, 22)]],
		"chef": "Chef : Préparons la marinade sèche ! Il me faut 2 c. à soupe de sel, 2 de poivre, 2 de poudre d'ail, 1 de paprika, 1 d'origan séché, 1 de basilic séché et 1 de thym séché.",
		"act": "Chef : Tout y est ! Dose bien chaque épice, cuillère par cuillère, puis on mélange tout.",
		"done": "Chef : Parfait, la marinade est prête !",
	},
	{
		"id": "farce",
		"title": "La farce",
		"goal": "rapporte au chef les ingrédients de la farce.",
		"station": "chef",
		"minigame": "stuffing",
		"rating": "Farce",
		"needs": {"tomate": 1, "oignon": 1, "pain": 1, "pomme": 1},
		"product": "farce",
		"action": "Préparer",
		"spawns": [["tomate", Vector2i(32, 18)], ["oignon", Vector2i(42, 8)], ["pain", Vector2i(18, 26)], ["pomme", Vector2i(26, 12)]],
		"chef": "Chef : Maintenant, la farce ! Trouve-moi une tomate, un oignon, du pain et une pomme.",
		"act": "Chef : Je te montre dans quel ordre mettre les ingrédients, suis bien !",
		"done": "Chef : Voilà une bonne farce !",
	},
	{
		"id": "fourrer",
		"title": "Fourrer le cochon",
		"goal": "fourre le cochon avec la farce, sur la table à côté du chef.",
		"station": "table",
		"uses": ["cochon", "farce"],
		"minigame": "stuff_pig",
		"rating": "Fourrer",
		"action": "Fourrer",
		"chef": "Chef : Le cochon et la farce sont sur la table. Fourre-le bien, puis recouds-lui le ventre : je l'embrocherai ensuite.",
		"act": "Remplis le ventre du cochon avec la farce, cuillère par cuillère, puis recouds-le !",
		"done": "Chef : Bien farci, bien cousu ! Hop, je l'embroche au-dessus du feu.",
	},
	{
		"id": "masser",
		"title": "Masser le cochon",
		"goal": "badigeonne le cochon avec la marinade, au feu de camp.",
		"station": "camp",
		"uses": ["marinade"],
		"minigame": "basting",
		"rating": "Badigeon",
		"action": "Badigeonner",
		"chef": "Chef : Badigeonne généreusement le cochon avec la marinade, avec le balai à marinade.",
		"act": "Masse le cochon et badigeonne-le bien avec la marinade !",
		"done": "Le cochon est bien mariné.",
	},
	{
		"id": "cuire",
		"title": "Faire cuire le cochon",
		"goal": "fais dorer le cochon des deux côtés, sans le brûler.",
		"station": "camp",
		"minigame": "cooking",
		"rating": "Cuisson",
		"action": "Cuire",
		"chef": "Chef : Fais cuire le cochon en tournant la broche, doucement et régulièrement.",
		"act": "Tourne la broche et surveille le feu pour que le cochon dore de tous les côtés !",
		"done": "Le cochon est doré et croustillant !",
	},
	{
		"id": "decouper",
		"title": "Découper le cochon",
		"goal": "découpe le cochon au feu de camp.",
		"station": "camp",
		"minigame": "cutting",
		"rating": "Découpe",
		"action": "Découper",
		"chef": "Chef : Il est cuit à point ! Va le découper.",
		"act": "Découpe le méchoui en belles tranches, bien le long des pointillés !",
		"done": "Le méchoui est découpé !",
	},
	{
		"id": "table",
		"title": "Mettre la table",
		"goal": "mets la table, à côté du chef : assiettes, fourchettes, couteaux et verres.",
		"station": "table",
		"minigame": "table_setting",
		"rating": "Table",
		"action": "Mettre la table",
		"chef": "Chef : Le méchoui est découpé ! Avant de manger, il faut mettre la table, juste à côté de moi. Deux couverts : un pour toi, un pour moi.",
		"act": "Assiette au milieu, fourchette à gauche, couteau à droite, verre en haut à droite !",
		"done": "La table est mise ! Le méchoui est servi.",
	},
	{
		"id": "peluches",
		"title": "Gagner des peluches",
		"goal": "joue tes jetons à la pince à peluches, à côté du chef.",
		"station": "claw",
		"minigame": "claw",
		"action": "Jouer",
		"chef": "Chef : Bravo, la table est mise ! Le méchoui doit reposer un peu. Tes étoiles t'ont rapporté des jetons : va les jouer à la pince à peluches, juste à côté de moi. Garde bien les peluches gagnées, elles serviront pour la suite !",
		"act": "Lâche la pince pile au-dessus d'une peluche !",
		"done": "Chef : Quelles belles peluches !",
	},
	{
		# Étape cachée : seulement si l'œuf d'or a été attrapé à la pince (« requires »).
		"id": "couver",
		"requires": "golden_egg",
		"title": "Couver l'œuf d'or",
		"goal": "pose l'œuf d'or près du feu de camp pour qu'il éclose.",
		"station": "camp",
		"needs": {"oeuf_or": 1},
		"gestures": 1,
		"action": "Poser l'œuf",
		"sound": "sparkle",
		"chef": "Chef : Un œuf en or ?! Il a besoin de chaleur : pose-le près du feu de camp.",
		"act": "Pose l'œuf d'or bien au chaud, près des braises.",
		"done": "L'œuf d'or est au chaud. Il faudra un peu de temps pour qu'il éclose…",
	},
	{
		"id": "defense",
		"title": "Défendre le repas",
		"goal": "tire sur les pigeons pirates et détruis leurs nids dans les arbres !",
		"station": "table",
		"battle": true,
		"chef": "Chef : Les pigeons ! Détruis leurs nids dans les arbres !",
		"act": "Protège le méchoui !",
		"done": "Les pigeons pirates sont repartis dans l'espace !",
	},
	{
		"id": "deguster",
		"title": "Déguster",
		"goal": "à table ! On mange le méchoui… devant le grand quiz télé du soir.",
		"station": "table",
		"minigame": "quiz",
		"rating": "Quiz",
		"action": "Déguster",
		"chef": "Chef : À table ! Et pendant qu'on mange… c'est l'heure du Noupi Quizz !",
		"act": "Chef : À table ! Goûtons ce méchoui pendant le Noupi Quizz.",
		"done": "Chef : Miam ! Un délice !",
	},
]


static func item_name(item: String) -> String:
	return ITEMS[item]["name"]


static func item_texture(item: String) -> Texture2D:
	return load("res://assets/sprites/%s.png" % ITEMS[item]["sprite"])


## Liste lisible, par exemple « 2 bûches, silex ».
static func describe(items: Dictionary) -> String:
	var parts: Array[String] = []
	for item in items:
		var n: int = items[item]
		parts.append(item_name(item) if n == 1 else "%d × %s" % [n, item_name(item)])
	return ", ".join(parts)


## Ce qui est posé sur la table, dans l'ordre où c'est arrivé : [étape, objet] pour chaque objet.
## - étape en cours au chef : ce qu'on lui a déjà apporté (delivered) ;
## - étape finie au chef : son « product » s'il en a un (les ingrédients ont servi), sinon les objets apportés ;
## - un objet quitte la table quand une étape qui l'utilise (« uses ») est finie.
static func table_items(step_index: int, delivered: Dictionary) -> Array:
	var result := []
	for i in mini(step_index + 1, STEPS.size()):
		var step: Dictionary = STEPS[i]
		if step["station"] != "chef":
			continue
		var items := {}
		if i == step_index:
			items = delivered
		elif step.has("product"):
			items = {step["product"]: 1}
		else:
			items = step.get("needs", {})
		for item in items:
			if _used_before(item, i, step_index):
				continue
			for k in items[item]:
				result.append([step["id"], item])
	return result


## Vrai si une étape finie, après l'étape « from », a emporté cet objet.
static func _used_before(item: String, from: int, step_index: int) -> bool:
	for j in range(from + 1, mini(step_index, STEPS.size())):
		if item in STEPS[j].get("uses", []):
			return true
	return false
