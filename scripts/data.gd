extends RefCounted
## Données de jeu : unités, bâtiments, technologies, constantes.
## Les textes sont en français ; ils sont traduits à l'affichage par i18n.gd.

const L = preload("res://scripts/i18n.gd")

const N := 96
const HW := 32.0
const HH := 16.0
const RES := ["food", "wood", "gold", "stone"]
const RES_NAME := {"food": "Nourriture", "wood": "Bois", "gold": "Or", "stone": "Pierre"}
const AGE_NAMES := ["Âge sombre", "Âge féodal", "Âge des châteaux"]
const PCOLORS := [Color(0.16, 0.42, 0.9), Color(0.86, 0.2, 0.16), Color(0.16, 0.66, 0.27), Color(0.93, 0.72, 0.13)]
const PCOLOR_NAMES := ["Bleu", "Rouge", "Vert", "Jaune"]
const STARTS := [Vector2i(19, 19), Vector2i(76, 76), Vector2i(76, 19), Vector2i(19, 76)]
const HOTKEYS := ["Q", "W", "E", "R", "T", "A", "S", "D", "F", "G", "Z", "X", "C", "V", "B"]
const KEYCODES := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B]

const GATHER := {"tree": 0.8, "berries": 0.68, "farm": 0.62, "gold": 0.72, "stone": 0.68}
const RES_OF := {"tree": "wood", "berries": "food", "farm": "food", "gold": "gold", "stone": "stone"}
const RES_AMOUNT := {"tree": 125.0, "berries": 175.0, "gold": 800.0, "stone": 350.0}
const RES_LABEL := {"tree": "Arbre", "berries": "Buisson de baies", "gold": "Mine d'or", "stone": "Carrière de pierre"}

const UNITS := {
	"villager": {"name": "Villageois", "cost": {"food": 50}, "time": 15.0, "hp": 25.0, "atk": 3.0, "am": 0.0, "ap": 0.0,
		"range": 0.0, "rof": 2.0, "speed": 1.45, "los": 5, "cls": ["villager"], "dmg": "m", "proj": "", "age": 0,
		"radius": 0.22, "bonus": {"building": 1.0}, "desc": "Récolte les ressources, construit et répare les bâtiments."},
	"militia": {"name": "Homme d'armes", "cost": {"food": 60, "gold": 20}, "time": 18.0, "hp": 45.0, "atk": 6.0, "am": 0.0, "ap": 1.0,
		"range": 0.0, "rof": 2.0, "speed": 1.25, "los": 5, "cls": ["infantry"], "dmg": "m", "proj": "", "age": 0,
		"radius": 0.25, "bonus": {"building": 3.0}, "desc": "Fantassin polyvalent, efficace contre l'infanterie et les bâtiments."},
	"spearman": {"name": "Piquier", "cost": {"food": 35, "wood": 25}, "time": 16.0, "hp": 45.0, "atk": 3.0, "am": 0.0, "ap": 0.0,
		"range": 0.0, "rof": 3.0, "speed": 1.3, "los": 5, "cls": ["infantry", "spear"], "dmg": "m", "proj": "", "age": 1,
		"radius": 0.25, "bonus": {"cavalry": 15.0}, "desc": "Bon marché et redoutable contre la cavalerie."},
	"archer": {"name": "Archer", "cost": {"wood": 25, "gold": 45}, "time": 22.0, "hp": 30.0, "atk": 4.0, "am": 0.0, "ap": 0.0,
		"range": 5.0, "rof": 2.0, "speed": 1.3, "los": 7, "cls": ["archer"], "dmg": "p", "proj": "arrow", "age": 1,
		"radius": 0.24, "bonus": {"spear": 3.0, "infantry": 1.0}, "desc": "Tireur à distance. Fort contre l'infanterie, vulnérable à la cavalerie."},
	"scout": {"name": "Éclaireur", "cost": {"food": 80}, "time": 20.0, "hp": 45.0, "atk": 3.0, "am": 0.0, "ap": 2.0,
		"range": 0.0, "rof": 2.0, "speed": 2.4, "los": 8, "cls": ["cavalry"], "dmg": "m", "proj": "", "age": 1,
		"radius": 0.32, "bonus": {"archer": 3.0}, "desc": "Cavalier rapide, idéal pour explorer et harceler."},
	"knight": {"name": "Chevalier", "cost": {"food": 60, "gold": 75}, "time": 28.0, "hp": 100.0, "atk": 10.0, "am": 2.0, "ap": 2.0,
		"range": 0.0, "rof": 1.8, "speed": 2.0, "los": 5, "cls": ["cavalry"], "dmg": "m", "proj": "", "age": 2,
		"radius": 0.34, "bonus": {"archer": 4.0}, "desc": "Cavalerie lourde puissante. Craint les piquiers."},
	"guard": {"name": "Garde royale", "cost": {"food": 70, "gold": 45}, "time": 20.0, "hp": 80.0, "atk": 11.0, "am": 2.0, "ap": 3.0,
		"range": 0.0, "rof": 1.8, "speed": 1.3, "los": 6, "cls": ["infantry"], "dmg": "m", "proj": "", "age": 2,
		"radius": 0.27, "bonus": {"building": 4.0, "cavalry": 4.0}, "desc": "Infanterie d'élite entraînée au château."},
	"ram": {"name": "Bélier", "cost": {"wood": 160, "gold": 75}, "time": 32.0, "hp": 180.0, "atk": 2.0, "am": -3.0, "ap": 150.0,
		"range": 0.0, "rof": 4.0, "speed": 0.8, "los": 4, "cls": ["siege"], "dmg": "m", "proj": "", "age": 2,
		"radius": 0.42, "bonus": {"building": 120.0}, "only_buildings": true, "desc": "Engin de siège dévastateur contre les bâtiments. Insensible aux flèches."},
	"mangonel": {"name": "Mangonneau", "cost": {"wood": 160, "gold": 135}, "time": 40.0, "hp": 50.0, "atk": 30.0, "am": 0.0, "ap": 6.0,
		"range": 7.0, "min_range": 2.5, "rof": 6.0, "speed": 0.8, "los": 8, "cls": ["siege"], "dmg": "m", "proj": "stone", "splash": 0.9, "age": 2,
		"radius": 0.42, "bonus": {"building": 20.0}, "desc": "Catapulte à dégâts de zone. Efficace contre les groupes."},
}

const BUILDINGS := {
	"towncenter": {"name": "Hôtel de ville", "size": 4, "cost": {"wood": 275, "stone": 100}, "time": 120.0, "hp": 2400.0, "am": 3.0, "ap": 5.0,
		"los": 8, "pop": 5, "drop": ["food", "wood", "gold", "stone"], "trains": ["villager"], "research": ["loom", "feudal", "wheelbarrow", "castle"],
		"age": 1, "atk": 5.0, "range": 6.0, "rof": 2.0, "arrows": 1, "garrison": 10, "desc": "Cœur de la cité : forme les villageois, accepte toutes les ressources et fait passer les âges."},
	"house": {"name": "Maison", "size": 2, "cost": {"wood": 30}, "time": 25.0, "hp": 550.0, "am": 0.0, "ap": 7.0, "los": 2, "pop": 5, "age": 0,
		"desc": "Augmente la population maximale de 5."},
	"mill": {"name": "Moulin", "size": 2, "cost": {"wood": 100}, "time": 35.0, "hp": 600.0, "am": 0.0, "ap": 7.0, "los": 4, "drop": ["food"],
		"research": ["horsecollar"], "age": 0, "desc": "Dépôt de nourriture. Nécessaire pour construire des fermes."},
	"lumbercamp": {"name": "Camp de bûcherons", "size": 2, "cost": {"wood": 100}, "time": 35.0, "hp": 600.0, "am": 0.0, "ap": 7.0, "los": 4,
		"drop": ["wood"], "research": ["doublebit", "bowsaw"], "age": 0, "desc": "Dépôt de bois. À placer près d'une forêt."},
	"miningcamp": {"name": "Camp de mineurs", "size": 2, "cost": {"wood": 100}, "time": 35.0, "hp": 600.0, "am": 0.0, "ap": 7.0, "los": 4,
		"drop": ["gold", "stone"], "research": ["goldmining", "stonemining"], "age": 0, "desc": "Dépôt d'or et de pierre. À placer près d'une mine."},
	"farm": {"name": "Ferme", "size": 3, "cost": {"wood": 60}, "time": 15.0, "hp": 480.0, "am": 0.0, "ap": 0.0, "los": 1, "walk": true, "age": 0,
		"req": "mill", "desc": "Source de nourriture renouvelable. Un villageois y travaille."},
	"barracks": {"name": "Caserne", "size": 3, "cost": {"wood": 175}, "time": 50.0, "hp": 1200.0, "am": 1.0, "ap": 6.0, "los": 5,
		"trains": ["militia", "spearman"], "age": 0, "desc": "Entraîne l'infanterie."},
	"archery": {"name": "Camp de tir à l'arc", "size": 3, "cost": {"wood": 175}, "time": 50.0, "hp": 1200.0, "am": 1.0, "ap": 6.0, "los": 5,
		"trains": ["archer"], "age": 1, "req": "barracks", "desc": "Entraîne les archers."},
	"stable": {"name": "Écurie", "size": 3, "cost": {"wood": 175}, "time": 50.0, "hp": 1200.0, "am": 1.0, "ap": 6.0, "los": 5,
		"trains": ["scout", "knight"], "age": 1, "req": "barracks", "desc": "Entraîne la cavalerie."},
	"blacksmith": {"name": "Forge", "size": 3, "cost": {"wood": 150}, "time": 45.0, "hp": 1200.0, "am": 1.0, "ap": 6.0, "los": 5,
		"research": ["forging", "scalemail", "fletching", "barding"], "age": 1, "desc": "Améliore l'attaque et l'armure de vos troupes."},
	"palisade": {"name": "Palissade", "size": 1, "cost": {"wood": 3}, "time": 6.0, "hp": 300.0, "am": 2.0, "ap": 5.0, "los": 1, "age": 0,
		"desc": "Mur de bois bon marché. Maintenez Maj pour en poser plusieurs."},
	"tower": {"name": "Tour de guet", "size": 1, "cost": {"wood": 25, "stone": 125}, "time": 60.0, "hp": 1000.0, "am": 1.0, "ap": 7.0, "los": 9,
		"atk": 5.0, "range": 7.0, "rof": 2.0, "arrows": 1, "garrison": 5, "age": 1, "desc": "Tour défensive qui tire sur les ennemis proches."},
	"siegeworkshop": {"name": "Atelier de siège", "size": 3, "cost": {"wood": 200}, "time": 50.0, "hp": 1500.0, "am": 1.0, "ap": 6.0, "los": 5,
		"trains": ["ram", "mangonel"], "age": 2, "req": "blacksmith", "desc": "Construit les engins de siège."},
	"castle": {"name": "Château", "size": 4, "cost": {"stone": 650}, "time": 180.0, "hp": 4800.0, "am": 8.0, "ap": 10.0, "los": 10, "pop": 20,
		"atk": 11.0, "range": 8.0, "rof": 2.0, "arrows": 3, "garrison": 20, "trains": ["guard"], "age": 2, "desc": "Forteresse imprenable. Entraîne la Garde royale."},
}

## Cartes : identifiant, nom, description. La graine fixe rend chaque carte identique d'une partie à l'autre.
const MAPS := [
	["valley", "Vallée des Quatre Couronnes", "Un lac central, des forêts éparses et de l'or autour du lac."],
	["plains", "Plaines Dorées", "Terrain ouvert, peu de bois, beaucoup d'or au centre : parties rapides et agressives."],
	["forest", "Bois Profonds", "Forêt dense percée de chemins : bases faciles à défendre, parties longues."],
	["river", "Les Deux Rives", "Une rivière coupe la carte en deux ; trois gués permettent de la traverser."],
]
const MAP_SEED := 4242

const BUILD_ECO := ["house", "mill", "lumbercamp", "miningcamp", "farm", "towncenter"]
const BUILD_MIL := ["barracks", "archery", "stable", "blacksmith", "palisade", "tower", "siegeworkshop", "castle"]

const TECHS := {
	"feudal": {"name": "Passer à l'Âge féodal", "cost": {"food": 500}, "time": 60.0, "age": 0, "desc": "Débloque de nouveaux bâtiments, unités et technologies."},
	"castle": {"name": "Passer à l'Âge des châteaux", "cost": {"food": 800, "gold": 200}, "time": 90.0, "age": 1, "req": "feudal", "desc": "Débloque chevaliers, engins de siège et châteaux."},
	"loom": {"name": "Métier à tisser", "cost": {"gold": 50}, "time": 15.0, "age": 0, "desc": "Villageois : +15 PV, +1/+2 armure."},
	"wheelbarrow": {"name": "Brouette", "cost": {"food": 175, "wood": 50}, "time": 30.0, "age": 1, "desc": "Villageois : +10% vitesse, +5 capacité de transport."},
	"doublebit": {"name": "Hache à double tranchant", "cost": {"food": 100, "wood": 50}, "time": 20.0, "age": 1, "desc": "Bûcherons : +20% de vitesse de récolte."},
	"bowsaw": {"name": "Scie à archet", "cost": {"food": 150, "wood": 100}, "time": 30.0, "age": 2, "desc": "Bûcherons : +20% de vitesse de récolte."},
	"horsecollar": {"name": "Collier de cheval", "cost": {"food": 75, "wood": 75}, "time": 20.0, "age": 1, "desc": "Nouvelles fermes : +100 nourriture."},
	"goldmining": {"name": "Extraction de l'or", "cost": {"food": 100, "wood": 75}, "time": 25.0, "age": 1, "desc": "Mineurs d'or : +15% de vitesse."},
	"stonemining": {"name": "Extraction de la pierre", "cost": {"food": 100, "wood": 75}, "time": 25.0, "age": 1, "desc": "Mineurs de pierre : +15% de vitesse."},
	"forging": {"name": "Forge des lames", "cost": {"food": 150}, "time": 30.0, "age": 1, "desc": "Infanterie et cavalerie : +1 attaque."},
	"scalemail": {"name": "Armure d'écailles", "cost": {"food": 100}, "time": 30.0, "age": 1, "desc": "Infanterie : +1/+1 armure."},
	"fletching": {"name": "Empennage", "cost": {"food": 100, "gold": 50}, "time": 30.0, "age": 1, "desc": "Archers, tours, hôtels de ville et châteaux : +1 attaque, +1 portée."},
	"barding": {"name": "Barde d'écailles", "cost": {"food": 150}, "time": 30.0, "age": 1, "desc": "Cavalerie : +1/+1 armure."},
}


static func iso(t: Vector2) -> Vector2:
	return Vector2((t.x - t.y) * HW, (t.x + t.y) * HH)


static func to_tile(w: Vector2) -> Vector2:
	return Vector2((w.x / HW + w.y / HH) * 0.5, (w.y / HH - w.x / HW) * 0.5)


static func cost_text(c: Dictionary) -> String:
	var parts := []
	for k in RES:
		if c.has(k) and c[k] > 0:
			parts.append("%d %s" % [c[k], res_name(k)])
	return ", ".join(parts) if parts.size() > 0 else L.t("Gratuit")


static func ent_name(e) -> String:
	if e.kind == "unit":
		return L.t(UNITS[e.type]["name"])
	if e.kind == "building":
		return L.t(BUILDINGS[e.type]["name"])
	return L.t(RES_LABEL.get(e.type, e.type))


static func res_name(r: String) -> String:
	return L.t(RES_NAME[r])


static func age_name(a: int) -> String:
	return L.t(AGE_NAMES[a])


## « Nécessite l'Âge féodal » (l'élision dépend de la langue : phrase entière traduite).
static func age_req(a: int) -> String:
	return L.t(["Nécessite l'Âge sombre", "Nécessite l'Âge féodal", "Nécessite l'Âge des châteaux"][a])
