extends GutTest
## El escudo que se compra (OBS-022, del usuario: "el escudo justamente te da
## una proteccion muy casi completa al primer ataque"): una pieza de su
## hueco que para casi todo de cada golpe hasta gastar lo que aguanta (mas o
## menos un golpe fuerte de su clase), y entonces se rompe.

var _rules := RulesConfig.new()
var _catalog: Catalog


func before_all() -> void:
	_catalog = Catalog.load_file("res://data/catalog.json")


func _shield(guard: int, share: int) -> ItemDef:
	return Fx.item(ItemDef.Type.SHIELD, {"weight": 30, "guard": guard, "guard_share": share})


## El mech 0 dispara un arma de 200 fijos al mech 1, que lleva `shield`.
func _duel(shield: ItemDef, gun: Dictionary = {}, opts: Dictionary = {}) -> BattleEngine:
	var props := {"dmg_min": 200, "dmg_max": 200}
	props.merge(gun, true)
	var target := {"shield": shield}
	target.merge(opts, true)
	return Fx.engine(Fx.build([Fx.gun(props)]), Fx.build([], target), 0, opts.get("rules"))


func _last_hit(e: BattleEngine) -> Dictionary:
	for i in range(e.events.size() - 1, -1, -1):
		if e.events[i]["event"] == "weapon":
			return e.events[i]
	return {}


func test_los_escudos_del_catalogo() -> void:
	var shields := _catalog.by_type(ItemDef.Type.SHIELD)
	assert_eq(shields.size(), 3)
	var spec: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://data/validation.json")
	)
	assert_eq(CatalogValidator.validate(_catalog, _rules, spec), [] as Array[String])
	for def in shields:
		assert_between(def.guard_share, 80, 95, "casi completa")
		# Lo que aguanta crece con la clase, como el dano; lo que para, no.
		var low := ItemScaling.resolve(def, _rules, ItemDef.Tier.COMMON, 0)
		var high := ItemScaling.resolve(def, _rules, ItemDef.Tier.MYTHIC, 30)
		assert_lt(low.guard, high.guard, def.id)
		assert_eq(low.guard_share, def.guard_share)
	# Mas pesado, mas aguanta; mas ligero, para mas de cada golpe.
	var broquel := _catalog.get_item("escudo_broquel")
	var campo := _catalog.get_item("escudo_campo")
	assert_gt(broquel.weight, campo.weight)
	assert_gt(broquel.guard, campo.guard)
	assert_lt(broquel.guard_share, campo.guard_share)


func test_para_casi_todo_hasta_que_se_gasta() -> void:
	var e := _duel(_shield(300, 90))
	assert_eq(e.mechs[1].guard_left, 300)
	assert_eq(e.apply(BattleAction.weapon("side0")), "")
	assert_eq(e.mechs[1].health, 980, "200 - 90 %")
	assert_eq(e.mechs[1].guard_left, 120, "le quedan 300 - 180")
	assert_eq(int(_last_hit(e).get("guard", -1)), 180, "lo que paro")
	assert_false(_last_hit(e)["guard_broken"])
	Fx.pass_turn(e)
	Fx.pass_turn(e)
	assert_eq(e.apply(BattleAction.weapon("side0")), "", "el segundo, con lo que le queda")
	assert_eq(e.mechs[1].health, 900)
	assert_eq(e.mechs[1].guard_left, 0)
	assert_true(_last_hit(e)["guard_broken"], "y se rompe")
	Fx.pass_turn(e)
	Fx.pass_turn(e)
	assert_eq(e.apply(BattleAction.weapon("side0")), "")
	assert_eq(e.mechs[1].health, 700, "roto, el golpe entra entero")
	assert_false(_last_hit(e).has("guard"))


## Un golpe pequeno (el del asistente, que dispara solo) apenas lo gasta.
func test_un_golpe_pequeno_apenas_lo_gasta() -> void:
	var e := _duel(_shield(300, 90), {"dmg_min": 20, "dmg_max": 20})
	e.apply(BattleAction.weapon("side0"))
	assert_eq(e.mechs[1].health, 998)
	assert_eq(e.mechs[1].guard_left, 282)


func test_hasta_lo_que_aguanta() -> void:
	var e := _duel(_shield(100, 90))
	e.apply(BattleAction.weapon("side0"))
	assert_eq(e.mechs[1].health, 900, "para 100, no 180")
	assert_eq(int(_last_hit(e)["guard"]), 100)
	assert_true(_last_hit(e)["guard_broken"])


## Lo que aguanta crece con su blindaje, como su vida: la armeria que le sube
## la vida un 50 % se la sube tambien al escudo.
func test_crece_con_el_blindaje() -> void:
	var build := Fx.build([], {"shield": _shield(300, 90)})
	build.upgrades = ArenaUpgrades.new()
	build.upgrades.health = 0.5
	var mech := BattleMech.new(build, _rules)
	assert_eq(mech.max_health, 1500)
	assert_eq(mech.guard_max, 450)


## El golpe que para no hace critico ni lo empuja el impacto (como el escudo
## de energia: el empuje propio del arma, `push`, si).
func test_sin_critico_ni_impacto() -> void:
	var rules := Fx.rules({"crits_enabled": true, "impact_enabled": true})
	var props := {"weight": 50, "dmg_min": 200, "dmg_max": 200, "crit": 100}
	props["crit_effect"] = "stun"
	var cannon := Fx.item(ItemDef.Type.TOP, props)
	var attacker := Fx.build([], {"tops": [cannon]})
	# Sin escudo, el mismo golpe empuja (para que la prueba diga algo).
	var bare := Fx.engine(attacker, Fx.build(), 0, rules)
	bare.apply(BattleAction.weapon("top0"))
	assert_true(_last_hit(bare).has("knock"))
	var e := Fx.engine(attacker, Fx.build([], {"shield": _shield(300, 90)}), 0, rules)
	var where := e.mechs[1].position
	assert_eq(e.crit_chance(cannon, e.mechs[1], e.mechs[0]), 0.0)
	e.apply(BattleAction.weapon("top0"))
	var hit := _last_hit(e)
	assert_false(hit.get("crit", false))
	assert_false(e.mechs[1].stunned)
	assert_eq(e.mechs[1].position, where)
	assert_false(hit.has("knock"))


## Un escudo de energia para el golpe entero y el que se compra espera al
## siguiente; la vista previa ya cuenta con el.
func test_el_de_energia_va_antes_y_la_vista_previa_lo_cuenta() -> void:
	var e := _duel(_shield(300, 90))
	e.mechs[1].barrier = 1
	assert_eq(int(e.preview(BattleAction.weapon("side0"))["dmg_max"]), 0)
	e.apply(BattleAction.weapon("side0"))
	assert_eq(e.mechs[1].health, 1000)
	assert_eq(e.mechs[1].guard_left, 300, "sigue entero")
	Fx.pass_turn(e)
	Fx.pass_turn(e)
	assert_eq(int(e.preview(BattleAction.weapon("side0"))["dmg_max"]), 20)
	e.apply(BattleAction.weapon("side0"))
	assert_eq(e.mechs[1].health, 980)
	assert_eq(e.mechs[1].guard_left, 120)


## La IA lo valora como el escudo de energia (lo que parara del siguiente
## golpe): romperselo al rival le vale. Sus golpes, los mide sin escudos.
func test_la_ia_lo_cuenta_y_se_copia() -> void:
	var e := _duel(_shield(300, 90))
	var target := e.mechs[1]
	var ai := BattleAI.new(BattleAI.Difficulty.HARD, 1)
	var whole := ai.evaluate(e, 0)
	target.guard_left = 0
	assert_gt(ai.evaluate(e, 0), whole, "roto, mejor para quien ataca")
	target.guard_left = 300
	assert_eq(BattleAI.expected_hit(e, e.mechs[0], target, "side0"), 200.0, "sin escudos")
	assert_eq(target.guard_left, 300, "y lo deja como estaba")
	var copy := target.clone()
	assert_eq([copy.guard_left, copy.guard_max, copy.guard_share], [300, 300, 0.9])
	assert_eq(int(target.snapshot()["guard"]), 300)


## En el Exterminio el robot pasa de un combate al siguiente sin reparar,
## pero el escudo se levanta entero con cada robot: cada rival trae el suyo.
func test_en_el_exterminio_se_levanta_con_cada_robot() -> void:
	var build := Fx.build([], {"shield": _shield(300, 90)})
	var before := BattleMech.new(build, _rules)
	before.guard_left = 0
	before.health = 400
	var after := BattleMech.new(build, _rules)
	after.carry_from(before)
	assert_eq(after.health, 400, "la vida, sin reparar")
	assert_eq(after.guard_left, 300, "el escudo, entero")


func test_se_compra_y_se_monta() -> void:
	assert_eq(Garage.slot_type("shield"), ItemDef.Type.SHIELD)
	assert_true("shield" in Garage.SLOTS)
	var garage := Garage.load_file("res://data/part_shop.json")
	assert_eq(garage.errors, [] as Array[String])
	var stock := garage.stock_for(_catalog, ItemDef.Tier.COMMON)
	for id: String in ["escudo_broquel", "escudo_pantalla", "escudo_campo"]:
		assert_has(stock, id)
	var spec := {"torso": "torso_baluarte", "legs": "piernas_zancos"}
	Garage.set_slot(spec, "shield", "escudo_campo")
	assert_eq(Garage.get_slot(spec, "shield"), "escudo_campo")
	var build := _catalog.make_build(spec, _rules, ItemDef.Tier.RARE, 3)
	assert_eq(build.shield.id, "escudo_campo")
	assert_eq(build.item_at("shield"), build.shield)
	assert_has(build.all_items(), build.shield)
	assert_eq(build.total_weight(), build.torso.weight + build.legs.weight + build.shield.weight)


## El rival de la arena y del Exterminio lo lleva si el jugador lleva el suyo.
func test_el_rival_lo_lleva_si_tu_lo_llevas() -> void:
	var mine := Fx.build([Fx.gun()])
	assert_false(Campaign.loadout_of(mine)["shield"])
	mine.shield = _shield(300, 90)
	var gear := Campaign.loadout_of(mine)
	assert_true(gear["shield"])
	var library := BuildLibrary.load_file("res://data/builds.json")
	for id in library.ids():
		var items: Dictionary = library.specs[id]["items"]
		assert_true(items.has("shield"), "%s lleva escudo" % id)
		assert_eq(BuildLibrary.trim(items, gear).get("shield"), items["shield"])
		assert_false(BuildLibrary.trim(items, {"sides": 1}).has("shield"), "sin el tuyo, no")
	var rules := RulesConfig.new()
	var full := library.make("calor_horno", _catalog, rules, ItemDef.Tier.EPIC, 5)
	assert_null(full.shield, "sin equipo que copiar (combate libre), sin escudo")
	var mirrored := library.make(
		"calor_horno", _catalog, rules, ItemDef.Tier.EPIC, 5, null, {}, gear
	)
	assert_eq(mirrored.shield.id, "escudo_pantalla")
