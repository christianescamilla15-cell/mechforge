class_name PilotBook
extends RefCounted
## Los pilotos (OBS-024, del usuario: "dentro de los robots hay personas";
## la habilidad del piloto "mejora el ataque, la defensa y demas"). El del
## jugador tiene nombre y cuatro habilidades (punteria, mecanica, reflejos y
## temple) que sube con puntos que gana con su nivel; los rivales llevan la
## parte que diga su kit (RivalGear) y un nombre de guerra. Lo que da cada
## nivel son efectos de SkillSet, asi que se suman al robot como el arbol o
## el entrenamiento. Los numeros, en data/pilots.json.

const SKILLS: Array[String] = ["punteria", "mecanica", "reflejos", "temple"]

var levels_per_point: int = 2
var max_level: int = 10
var default_name: String = "As"
## Por habilidad: {efecto de SkillSet: lo que da cada nivel}.
var effects_per_level: Dictionary = {}
var callsigns: Array[String] = []
var errors: Array[String] = []


static func load_file(path: String) -> PilotBook:
	var book := PilotBook.new()
	if not FileAccess.file_exists(path):
		book.errors.append("no existe %s" % path)
		return book
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary:
		book.errors.append("%s no es un objeto JSON" % path)
		return book
	book.levels_per_point = maxi(1, int(data.get("levels_per_point", 2)))
	book.max_level = maxi(1, int(data.get("max_level", 10)))
	book.default_name = str(data.get("default_name", "As"))
	var skills: Dictionary = data.get("skills", {})
	for skill: String in SKILLS:
		if not skills.has(skill):
			book.errors.append("falta la habilidad de piloto %s" % skill)
			continue
		book.effects_per_level[skill] = (skills[skill] as Dictionary).get("effects", {})
	for name: Variant in data.get("callsigns", []):
		book.callsigns.append(str(name))
	return book


## Los puntos de piloto que da el nivel del jugador.
func points_for(player_level: int) -> int:
	return maxi(0, player_level) / levels_per_point


## Los que le quedan por poner.
func points_left(profile: PlayerProfile, player_level: int) -> int:
	var spent := 0
	for skill in SKILLS:
		spent += level_of(profile, skill)
	return points_for(player_level) - spent


static func level_of(profile: PlayerProfile, skill: String) -> int:
	return int((profile.pilot.get("skills", {}) as Dictionary).get(skill, 0))


func name_of(profile: PlayerProfile) -> String:
	var name := str(profile.pilot.get("name", ""))
	return name if name != "" else default_name


## "" si puede subir esa habilidad; si no, por que.
func why_cant_raise(profile: PlayerProfile, skill: String, player_level: int) -> String:
	if not skill in SKILLS:
		return "no es una habilidad de piloto"
	if level_of(profile, skill) >= max_level:
		return "al maximo"
	if points_left(profile, player_level) <= 0:
		return "sin puntos de piloto"
	return ""


func raise(profile: PlayerProfile, skill: String, player_level: int) -> String:
	var reason := why_cant_raise(profile, skill, player_level)
	if reason != "":
		return reason
	var skills: Dictionary = profile.pilot.get("skills", {})
	skills[skill] = level_of(profile, skill) + 1
	profile.pilot["skills"] = skills
	return ""


## Lo que dan unas habilidades ({habilidad: nivel}) en efectos de SkillSet.
func effects(levels: Dictionary) -> Dictionary:
	var out := {}
	for skill: String in levels:
		var per: Dictionary = effects_per_level.get(skill, {})
		for effect: String in per:
			out[effect] = float(out.get(effect, 0.0)) + float(per[effect]) * int(levels[skill])
	return out


## Las habilidades del piloto del jugador, {habilidad: nivel}.
static func levels(profile: PlayerProfile) -> Dictionary:
	var out := {}
	for skill in SKILLS:
		out[skill] = level_of(profile, skill)
	return out


## Un nombre de guerra para un piloto rival, siempre el mismo con la misma
## semilla.
func callsign(seed_value: int) -> String:
	if callsigns.is_empty():
		return "?"
	return callsigns[absi(hash([seed_value, "piloto"])) % callsigns.size()]


## Probabilidad de que el jugador empiece el combate con esos reflejos: la
## mitad de siempre, mas lo que de su iniciativa.
static func starts_first(initiative: float) -> float:
	return clampf(0.5 + initiative, 0.0, 0.95)
