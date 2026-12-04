extends GutTest
## Combate por parejas (OBS-059, punto 4: 2 contra 2 por relevos, TeamBench):
## el relevo, el que entra al caer el otro, el descanso en el banquillo y
## quien gana.


## Un combate 1 contra 1 con un robot de reserva en cada lado; el de reserva
## del lado 0 lleva `reserve` (por defecto, uno sin arma con 800 de vida).
func _pairs(reserve: MechBuild = null) -> BattleEngine:
	var e := Fx.engine(Fx.build([Fx.gun()]), Fx.build([Fx.gun()]))
	e.bench = TeamBench.new()
	var spare := reserve if reserve != null else Fx.build([], {"torso": Fx.torso({"health": 800})})
	e.bench.add(e, 0, spare)
	e.bench.add(e, 1, Fx.build([Fx.gun()]))
	return e


func _has(e: BattleEngine, event: String) -> Dictionary:
	for entry in e.events:
		if entry["event"] == event:
			return entry
	return {}


func test_sin_banquillo_no_hay_relevo() -> void:
	var e := Fx.engine(Fx.build([Fx.gun()]), Fx.build())
	assert_ne(e.apply(BattleAction.relay()), "")
	assert_false(
		e.legal_actions().any(
			func(a: BattleAction) -> bool: return a.type == BattleAction.Type.RELAY
		)
	)


## El relevo cuesta una accion; entra en la misma casilla con lo suyo y el
## que sale espera con lo que tenia.
func test_el_relevo() -> void:
	var e := _pairs()
	var first := e.mechs[0]
	first.heat = 90
	first.health = 600
	var cell := first.position
	assert_true(
		e.legal_actions().any(
			func(a: BattleAction) -> bool: return a.type == BattleAction.Type.RELAY
		)
	)
	assert_eq(e.apply(BattleAction.relay()), "")
	assert_eq(e.actions_left, 1, "cuesta una accion")
	var second := e.mechs[0]
	assert_ne(second, first)
	assert_eq(second.position, cell)
	assert_eq(second.health, 800)
	assert_eq(second.roster, 1)
	assert_eq(e.bench.reserves[0][0], first, "el que sale espera")
	assert_eq([first.health, first.heat], [600, 90])
	var relay := _has(e, "relay")
	assert_eq([relay["side"], relay["in"], relay["out"], relay["ko"]], [0, 1, 0, false])
	assert_eq(int(relay["state"][0]["roster"]), 1, "la foto ya lleva al que entra")


## En el banquillo se descansa: al empezar el turno de su lado se enfria y
## recupera energia, sin curarse.
func test_el_banquillo_descansa() -> void:
	var e := _pairs()
	var resting: BattleMech = e.bench.reserves[0][0]
	resting.heat = 120
	resting.energy = 10
	resting.health = 500
	Fx.pass_turn(e)
	assert_eq(resting.heat, 120, "en el turno del rival, no")
	Fx.pass_turn(e)
	assert_eq(resting.heat, 120 - resting.cooling)
	assert_eq(resting.energy, 10 + resting.energy_regen)
	assert_eq(resting.health, 500)


## Si cae el que pelea y le queda otro, entra el otro y el turno pasa; gana
## quien tumba a los dos.
func test_al_caer_entra_el_otro_y_gana_quien_tumba_a_los_dos() -> void:
	var e := _pairs()
	e.mechs[1].health = 50
	assert_eq(e.apply(BattleAction.weapon("side0")), "")
	assert_false(e.is_over(), "le queda el de reserva")
	var relay := _has(e, "relay")
	assert_true(relay.get("ko", false))
	assert_eq(e.mechs[1].roster, 1)
	assert_eq(e.mechs[1].health, 1000)
	assert_eq(e.turn, 1, "el turno pasa")
	assert_eq(e.bench.living(1), -1, "ya no le queda nadie")
	assert_eq(e.apply(BattleAction.relay()), "no le queda relevo")
	Fx.pass_turn(e)
	e.mechs[1].health = 50
	e.apply(BattleAction.weapon("side0"))
	assert_true(e.is_over())
	assert_eq(e.winner, 0)


func test_la_copia_de_la_ia_es_independiente() -> void:
	var e := _pairs()
	var copy := e.clone()
	copy.apply(BattleAction.relay())
	assert_eq(e.mechs[0].roster, 0, "el original no cambia")
	assert_eq((copy.bench.reserves[0][0] as BattleMech).roster, 0)
	assert_ne(copy.bench.reserves[0][0], e.bench.reserves[0][0])


## La IA ve al equipo entero: relevar no le parece curarse, y tumbar al que
## pelea vale lo que le quedaba.
func test_la_ia_valora_al_equipo() -> void:
	var e := _pairs(Fx.build([Fx.gun()]))
	var ai := BattleAI.new(BattleAI.Difficulty.HARD, 1)
	e.mechs[0].health = 300
	var hurt := ai.evaluate(e, 0)
	var swapped := e.clone(false)
	swapped.apply(BattleAction.relay())
	assert_almost_eq(ai._team_bar(swapped, 0), ai._team_bar(e, 0), 0.0001)
	assert_lt(absf(ai.evaluate(swapped, 0) - hurt), 0.5, "no es curarse")


## Un combate entero por parejas con la IA a los dos lados llega al final.
func test_un_combate_entero_por_parejas() -> void:
	var e := _pairs(Fx.build([Fx.gun()]))
	var ais: Array[BattleAI] = [
		BattleAI.new(BattleAI.Difficulty.NORMAL, 3), BattleAI.new(BattleAI.Difficulty.NORMAL, 4)
	]
	var guard := 0
	while not e.is_over() and guard < 400:
		var action := ais[e.turn].choose_action(e)
		if action == null or e.apply(action) != "":
			break
		guard += 1
	assert_true(e.is_over(), "termina")
	var loser := 1 - e.winner
	assert_lte(e.mechs[loser].health, 0)
	assert_eq(e.bench.living(loser), -1, "el que pierde, sin nadie")


## Pasado el tope de turnos, gana el equipo al que le queda mas vida: nunca
## se queda un combate por parejas sin acabar (dos robots acampando).
func test_el_tope_de_turnos() -> void:
	var e := _pairs()
	e.rules.pairs_turn_limit = 4
	e.mechs[1].health = 400
	while not e.is_over() and e.turn_number < 10:
		Fx.pass_turn(e)
	assert_true(e.is_over())
	assert_eq(e.winner, 0, "le quedaba mas vida")
	assert_false(_has(e, "timeout").is_empty())
