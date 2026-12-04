class_name RivalLedger
extends RefCounted
## Los rivales que vuelven (OBS-058, punto 3, acordado con el usuario como
## "los mas pesados" junto a los pilotos). Cada piloto rival de la racha y
## del Exterminio queda apuntado en la libreta del jugador
## (PlayerProfile.rivals) con cuantas veces le gano el jugador y cuantas le
## gano el; mas tarde puede volver. Lo que vuelve es el piloto (su nombre y
## sus colores, PilotSprite), en el robot que toque en ese combate; si la
## ultima vez perdio, trae mejoras de campo de mas, y se anuncia. Los
## campeones del Exterminio no se cambian. Los numeros, en el bloque
## "returning" de data/rival_gear.json.

## Probabilidad de que el rival de un combate sea uno que vuelve (si hay).
var chance: float = 0.0
## Combates que tienen que pasar antes de que vuelva el mismo.
var rest: int = 3
## Mejoras de campo de mas que trae si la ultima vez perdio.
var revenge_field: int = 1
## Cuantos pilotos recuerda la libreta (se olvida el que hace mas que no sale).
var keep: int = 12


static func from_dict(data: Dictionary) -> RivalLedger:
	var out := RivalLedger.new()
	out.chance = clampf(float(data.get("chance", 0.0)), 0.0, 1.0)
	out.rest = maxi(0, int(data.get("rest", 3)))
	out.revenge_field = maxi(0, int(data.get("revenge_field", 1)))
	out.keep = maxi(1, int(data.get("keep", 12)))
	return out


## El reloj de la libreta: los combates que lleva el jugador en la partida.
static func clock(profile: PlayerProfile) -> int:
	return profile.wins + profile.losses


## El piloto que vuelve en este combate (`fight`, de Campaign), o "": uno de
## la libreta que lleve `rest` combates sin salir, con probabilidad `chance`.
## La misma semilla da el mismo (el monitor ensena el que sale).
func returning(profile: PlayerProfile, fight: Dictionary, seed_value: int) -> String:
	if chance <= 0.0 or int(fight.get("champion", -1)) >= 0:
		return ""
	var now := clock(profile)
	var ready: Array[String] = []
	for name: String in profile.rivals:
		if now - int(profile.rivals[name].get("seen", 0)) > rest:
			ready.append(name)
	if ready.is_empty():
		return ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, int(fight.get("robot", 0)), "vuelve"])
	if rng.randf() >= chance:
		return ""
	return ready[rng.randi_range(0, ready.size() - 1)]


## Las mejoras de campo de mas que trae `name` al volver: si perdio la ultima.
func revenge(profile: PlayerProfile, name: String) -> int:
	var entry: Dictionary = profile.rivals.get(name, {})
	return revenge_field if bool(entry.get("lost_last", false)) else 0


## Lo que lleva contra el jugador: {"beaten" (las que le gano el jugador),
## "won" (las que gano el)}.
static func record_of(profile: PlayerProfile, name: String) -> Dictionary:
	var entry: Dictionary = profile.rivals.get(name, {})
	return {"beaten": int(entry.get("beaten", 0)), "won": int(entry.get("won", 0))}


## Apunta como acabo un combate contra un piloto (`pilot`, el que da
## RivalGear.outfit; sin nombre, nada). Se llama despues de contar el
## combate en el perfil.
func record(profile: PlayerProfile, pilot: Dictionary, player_won: bool) -> void:
	var name := str(pilot.get("name", ""))
	if name == "":
		return
	var entry: Dictionary = profile.rivals.get(name, {"beaten": 0, "won": 0})
	var key := "beaten" if player_won else "won"
	entry[key] = int(entry.get(key, 0)) + 1
	entry["lost_last"] = player_won
	entry["seen"] = clock(profile)
	profile.rivals[name] = entry
	while profile.rivals.size() > keep:
		var oldest := ""
		for other: String in profile.rivals:
			var seen := int(profile.rivals[other].get("seen", 0))
			if oldest == "" or seen < int(profile.rivals[oldest].get("seen", 0)):
				oldest = other
		profile.rivals.erase(oldest)
