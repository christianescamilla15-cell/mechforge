extends GutTest
## Los pilotos (OBS-024, PilotBook): habilidades que se suben con puntos que
## da el nivel, sus efectos en el robot y los pilotos rivales.

var _book := PilotBook.load_file("res://data/pilots.json")


func test_los_datos() -> void:
	assert_eq(_book.errors, [] as Array[String])
	for skill in PilotBook.SKILLS:
		assert_true(_book.effects_per_level.has(skill), skill)
	assert_gt(_book.callsigns.size(), 10)


## Un punto cada dos niveles; se gastan al subir y cada habilidad tiene tope.
func test_puntos_y_tope() -> void:
	var profile := PlayerProfile.new()
	assert_eq(_book.points_for(50), 25)
	assert_eq(_book.points_left(profile, 50), 25)
	for i in _book.max_level:
		assert_eq(_book.raise(profile, "punteria", 50), "")
	assert_eq(PilotBook.level_of(profile, "punteria"), _book.max_level)
	assert_eq(_book.why_cant_raise(profile, "punteria", 50), "al maximo")
	assert_eq(_book.points_left(profile, 50), 25 - _book.max_level)
	var poor := PlayerProfile.new()
	assert_eq(_book.why_cant_raise(poor, "temple", 1), "sin puntos de piloto")
	assert_eq(_book.why_cant_raise(poor, "volar", 50), "no es una habilidad de piloto")


func test_lo_que_dan_sus_niveles() -> void:
	var fx := _book.effects({"punteria": 3, "temple": 2})
	assert_almost_eq(float(fx["damage"]), 0.06, 0.0001)
	assert_almost_eq(float(fx["crit"]), 0.03, 0.0001)
	assert_almost_eq(float(fx["ult_gain"]), 0.1, 0.0001)
	var skills := SkillSet.new()
	skills.add(fx)
	assert_almost_eq(skills.damage, 0.06, 0.0001, "se suman al robot como el resto")
	assert_almost_eq(skills.ult_gain, 0.1, 0.0001)


func test_se_guarda_con_la_partida() -> void:
	var profile := PlayerProfile.new()
	profile.pilot["name"] = "Halcon"
	_book.raise(profile, "mecanica", 20)
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq(_book.name_of(copy), "Halcon")
	assert_eq(PilotBook.level_of(copy, "mecanica"), 1)
	assert_eq(_book.name_of(PlayerProfile.new()), _book.default_name)


## El rival lleva la parte de las habilidades del piloto que diga su kit, y
## un nombre de guerra que no cambia con la misma semilla.
func test_el_piloto_rival() -> void:
	var profile := PlayerProfile.new()
	for i in 10:
		_book.raise(profile, "punteria", 50)
	var part := RivalGear._pilot_part(profile, 0.5)
	assert_eq(int(part["punteria"]), 5)
	assert_eq(int(part["temple"]), 0)
	assert_eq(_book.callsign(77), _book.callsign(77))
	assert_true(_book.callsign(77) in _book.callsigns)


## El temple llena mas el medidor de definitiva.
func test_el_temple_llena_la_definitiva() -> void:
	var ult := UltimateConfig.from_dict({"deal": 1.0, "take": 1.0, "modes": ["arena"]})
	var calm := Fx.build([Fx.gun()])
	calm.skills = SkillSet.new()
	calm.skills.ult_gain = 0.5
	var e := Fx.engine(calm, Fx.build([Fx.gun()]))
	e.fixed_roll = 0.0
	e.set_ultimate(ult)
	e.apply(BattleAction.weapon("side0"))
	var share := 100.0 / e.mechs[1].max_health
	assert_almost_eq(e.mechs[0].ult, share * 1.5, 0.0001)


func test_los_reflejos_y_quien_empieza() -> void:
	assert_almost_eq(PilotBook.starts_first(0.0), 0.5, 0.0001)
	assert_almost_eq(PilotBook.starts_first(0.2), 0.7, 0.0001)
	assert_lte(PilotBook.starts_first(5.0), 0.95, "nunca seguro")
	assert_almost_eq(PilotBook.starts_first(-0.2), 0.3, 0.0001)
