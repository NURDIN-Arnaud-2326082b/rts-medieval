extends RefCounted
## Localisation. Le texte français sert de clé : chaque fichier de scripts/lang/
## associe une phrase française à sa traduction. Les longs textes utilisent des
## clés « @… » dont la version française est dans lang/fr.gd.
## Usage : L.t("Fin du tour"), L.t("Au tour de %s") % nom.

const LANGS := [
	["fr", "Français"], ["en", "English"], ["de", "Deutsch"], ["es", "Español"],
	["it", "Italiano"], ["pt", "Português (Brasil)"], ["pl", "Polski"], ["ru", "Русский"],
	["zh", "简体中文"], ["ja", "日本語"], ["ko", "한국어"],
]
const CFG_PATH := "user://settings.cfg"

static var lang := "fr"
static var table: Dictionary = {}
static var fr_long: Dictionary = {}


static func t(s: String) -> String:
	if table.has(s):
		return table[s]
	if fr_long.has(s):
		return fr_long[s]
	return s


static func codes() -> Array:
	var out := []
	for l in LANGS:
		out.append(l[0])
	return out


static func index() -> int:
	return maxi(0, codes().find(lang))


static func is_cjk() -> bool:
	return lang == "zh" or lang == "ja" or lang == "ko"


static func _load_table(code: String) -> Dictionary:
	var path := "res://scripts/lang/%s.gd" % code
	if not ResourceLoader.exists(path):
		return {}
	var scr: GDScript = load(path)
	return scr.get_script_constant_map().get("T", {})


static func set_lang(code: String, save := true) -> void:
	if not codes().has(code):
		code = "en"
	lang = code
	if fr_long.is_empty():
		fr_long = _load_table("fr")
	table = {} if code == "fr" else _load_table(code)
	TranslationServer.set_locale(code)
	if save:
		var cf := ConfigFile.new()
		cf.load(CFG_PATH)
		cf.set_value("general", "language", code)
		cf.save(CFG_PATH)


## Langue enregistrée, sinon celle du système, sinon l'anglais.
static func init(forced := "") -> void:
	if forced != "":
		set_lang(forced, false)
		return
	var cf := ConfigFile.new()
	if cf.load(CFG_PATH) == OK and cf.has_section_key("general", "language"):
		set_lang(str(cf.get_value("general", "language")), false)
		return
	var sys := OS.get_locale_language()
	set_lang(sys if codes().has(sys) else "en", false)
