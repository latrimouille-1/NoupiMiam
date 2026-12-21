extends RefCounted
## Les étapes du niveau 2 (Berlin, nuit techno). Une étape se joue à un endroit (« place » : la rue ou le club),
## près d'un point (« spot ») où l'on touche « action » pour lancer son mini-jeu ; ou c'est le combat final.

const STEPS := [
	{"id": "busker", "place": "street", "spot": "busker", "minigame": "busker", "action": "Écouter",
		"title": "Le musicien du métro",
		"goal": "Va écouter le musicien, à l'entrée du métro « U ».",
		"talk": "Le musicien : Hé, la rose ! Tu as l'oreille ? Rejoue ma mélodie et je te dis un secret sur le Bunker.",
		"done": "Le musicien : Pas mal ! Le secret : ce soir, c'est DJ Noupi qui joue. Le videur te le demandera… Et va voir le mur tagué, il manque une signature."},
	{"id": "graffiti", "place": "street", "spot": "wall", "minigame": "graffiti", "action": "Taguer",
		"title": "Le mur tagué",
		"goal": "Signe le mur tagué de la place, en rythme avec les basses du club.",
		"talk": "TOI : Il manque ma signature sur ce mur. Une bombe de peinture, la basse du club comme métronome… c'est parti !",
		"done": "TOI : Voilà, signé « NOUPI » ! Maintenant, le videur…"},
	{"id": "bouncer", "place": "street", "spot": "bouncer", "minigame": "bouncer", "action": "Tenter",
		"title": "Passer le videur",
		"goal": "Convaincs le videur du Bunker (en bas à droite, devant la porte violette).",
		"talk": "Le videur : … Heute nicht. Enfin… on verra. Montre-moi ta tenue.",
		"done": "Le videur : … Okay. Rein. (Il s'écarte. La porte d'acier s'ouvre sur un mur de basses.)"},
	{"id": "dance", "place": "club", "spot": "dancefloor", "minigame": "dance", "action": "Danser",
		"title": "La piste de danse",
		"goal": "Va danser au milieu de la piste, avec ta bande !",
		"talk": "TOI : Quelle ambiance ! Allez la bande, on danse !",
		"done": "Le DJ : Hé, toi ! Tu as le rythme dans la peau. Tu peux tenir mes platines un instant ? Je vais me chercher un Club-Mate."},
	{"id": "dj", "place": "club", "spot": "dj", "minigame": "dj", "action": "Mixer",
		"title": "Les platines",
		"goal": "Monte dans la cabine du DJ, sur la scène, et tiens les platines.",
		"talk": "Le DJ : Cale le tempo du disque de droite sur celui de gauche, puis enchaîne. Je reviens vite !",
		"done": ""},
	{"id": "cloakroom", "place": "club", "spot": "cloakroom", "minigame": "cloakroom", "action": "Se changer",
		"title": "Le vestiaire",
		"goal": "Vite, au vestiaire (à gauche) : enfile ta tenue de chasseuse de vampires !",
		"talk": "TOI : Mon manteau de cuir, mes lunettes noires et mon sabre m'attendent au vestiaire…",
		"done": "TOI : Tenue de chasseuse : OK. À nous deux, les vampires !"},
	{"id": "fight", "place": "club", "battle": true, "title": "La nuit des vampires",
		"goal": "Sauve les fêtards (un coup de sabre les guérit) et chasse les vampires !"},
]
const RATED := ["busker", "graffiti", "bouncer", "dance", "dj", "cloakroom"]


static func index_of(step_id: String) -> int:
	for i in STEPS.size():
		if STEPS[i]["id"] == step_id:
			return i
	return -1
