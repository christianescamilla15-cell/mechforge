extends GutTest
## Los rivales que vuelven (OBS-058, RivalLedger): la libreta de pilotos
## rivales, cuando vuelve uno y con que.

var _rules := RulesConfig.new()
var _catalog: Catalog
var _library: BuildLibrary
var _gear: RivalGear
var _field: FieldUpgrades


func before_all() -> void:
	_catalog = Catalog.load_file("res://data/catalog.json")
	_library = BuildLibrary.load_file("res://data/builds.json")
	_gear = RivalGear.load_file("res://data/rival_gear.json")
	_gear.rules = _rules
	_gear.catalog = _catalog
	_gear.shop = ArenaShop.load_file("res://data/arena_shop.json")
	_gear.aspects = PieceAspects.load_file("res://data/aspects.json")
	_gear.prototypes = PrototypeLibrary.load_file("res://data/prototypes.json")
	_gear.gear = ArenaGear.load_file("res://data/arena_gear.json")
	_gear.tree = UpgradeTree.load_file("res://data/upgrade_tree.json")
	_gear.skill_tree = SkillTree.load_file("res://data/skills.json")
	_gear.pilots = PilotBook.load_file("res://data/pilots.json")
	_field = FieldUpgrades.load_file("res://data/field_upgrades.json")


func _ledger(chance: float = 1.0) -> RivalLedger:
	return RivalLedger.from_dict({"chance": chance, "rest": 3, "revenge_field": 1, "keep": 3})


## Un jugador con `fights` combates y Sable en la libreta, visto en el combate
## `seen`, al que gano la ultima vez si `beat`.
func _player(fights: int, seen: int, beat: bool) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.wins = fights
	profile.rivals["Sable"] = {"beaten": 2, "won": 1, "lost_last": beat, "seen": seen}
	return profile


func test_los_datos() -> void:
	assert_gt(_gear.ledger.chance, 0.0)
	assert_lt(_gear.ledger.chance, 1.0, "no siempre")
	assert_gt(_gear.ledger.revenge_field, 0)


## Cada combate apunta al piloto: quien gano, si perdio el la ultima y cuando.
func test_la_libreta_apunta() -> void:
	var ledger := _ledger()
	var profile := PlayerProfile.new()
	profile.wins = 4
	ledger.record(profile, {"name": "Brasa"}, true)
	profile.losses = 1
	ledger.record(profile, {"name": "Brasa"}, false)
	assert_eq(RivalLedger.record_of(profile, "Brasa"), {"beaten": 1, "won": 1})
	assert_false(profile.rivals["Brasa"]["lost_last"])
	assert_eq(int(profile.rivals["Brasa"]["seen"]), 5)
	ledger.record(profile, {}, true)
	assert_eq(profile.rivals.size(), 1, "sin nombre no se apunta")


func test_se_olvida_el_mas_antiguo() -> void:
	var ledger := _ledger()
	var profile := PlayerProfile.new()
	for name: String in ["A", "B", "C", "D"]:
		profile.wins += 1
		ledger.record(profile, {"name": name}, true)
	assert_eq(profile.rivals.size(), 3)
	assert_false(profile.rivals.has("A"))


## Vuelve uno que lleva `rest` combates sin salir; la misma semilla, el mismo.
func test_quien_vuelve() -> void:
	var ledger := _ledger()
	assert_eq(ledger.returning(PlayerProfile.new(), {}, 7), "", "libreta vacia")
	assert_eq(ledger.returning(_player(10, 2, true), {}, 7), "Sable")
	assert_eq(ledger.returning(_player(5, 2, true), {}, 7), "", "salio hace poco")
	var champion := {"champion": 0}
	assert_eq(ledger.returning(_player(10, 2, true), champion, 7), "", "un campeon no")
	assert_eq(_ledger(0.0).returning(_player(10, 2, true), {}, 7), "")
	# Con la probabilidad del juego, unas veces si y otras no.
	var back := 0
	for seed_value in 200:
		if _gear.ledger.returning(_player(10, 2, true), {}, seed_value) != "":
			back += 1
	assert_between(back, 20, 90)


## Si perdio la ultima vez vuelve con mejoras de campo de mas, que se ven.
func test_vuelve_con_mas() -> void:
	var fight := {"streak": 2, "robot": 0}
	var plain := _library.make("calor_horno_laser", _catalog, _rules, ItemDef.Tier.DIVINE, 30)
	plain.skills = SkillSet.new()
	var before := _gear.ledger
	_gear.ledger = _ledger()
	var dressed := _gear.outfit(plain, fight, _player(10, 2, true), 5, _field, 11)
	var pilot: Dictionary = dressed["pilot"]
	assert_eq(pilot["name"], "Sable")
	assert_true(pilot["back"])
	assert_eq(pilot["record"], {"beaten": 2, "won": 1})
	assert_eq((pilot["new"] as Array).size(), 1, "una de mas")
	assert_eq((dressed["field"] as Array).size(), _field.for_streak(2) + 1)
	var entry := {"outfit": dressed, "field_line": "Trae: algo"}
	var lines := MissionBrief.with_rival(["Rival a tu medida"] as Array[String], entry)
	assert_string_contains(lines[0], "Sable")
	assert_string_contains(lines[1], "vuelve con")
	assert_eq(lines.slice(2), ["Rival a tu medida", "Trae: algo"] as Array[String])
	# Si gano el la ultima, vuelve sin nada de mas.
	var proud := _library.make("calor_horno_laser", _catalog, _rules, ItemDef.Tier.DIVINE, 30)
	proud.skills = SkillSet.new()
	dressed = _gear.outfit(proud, fight, _player(10, 2, false), 5, _field, 11)
	assert_eq((dressed["pilot"]["new"] as Array).size(), 0)
	_gear.ledger = before


func test_se_guarda_y_se_pierde_con_la_partida() -> void:
	var profile := _player(10, 2, true)
	profile.pilot = {"name": "Halcon", "skills": {"punteria": 3}}
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(RivalLedger.record_of(copy, "Sable"), {"beaten": 2, "won": 1})
	copy.end_run()
	assert_true(copy.rivals.is_empty())
	assert_eq(copy.pilot, {"name": "Halcon"}, "el piloto conserva su nombre")
