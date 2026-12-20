extends RefCounted
## Les peluches à gagner à la pince, après le méchoui (dessinées d'après de vraies peluches).

const PLUSHIES := {
	"panda": {"name": "Panda", "sprite": "plush_panda"},
	"nounours": {"name": "Vieux nounours", "sprite": "plush_nounours"},
	"pyjama": {"name": "Ourson en pyjama", "sprite": "plush_pyjama"},
}
const ORDER := ["panda", "nounours", "pyjama"]


static func plush_name(id: String) -> String:
	return PLUSHIES[id]["name"]


static func texture(id: String) -> Texture2D:
	return load("res://assets/sprites/%s.png" % PLUSHIES[id]["sprite"])


## Jetons gagnés pour un méchoui réussi : 2, plus 1 toutes les 6 étoiles (6 pour un sans-faute sur 24).
static func tokens_for(total_stars: int) -> int:
	return 2 + total_stars / 6
