class_name TeamBench
extends RefCounted
## Combate por parejas (OBS-059, punto 4, decidido por el usuario: "si,
## adelante, procede", los 2 contra 2 por relevos). Cada lado lleva dos
## robots: pelea uno (BattleEngine.mechs) y el otro espera fuera, aqui.
## - Con una accion (BattleAction.relay) entra el de reserva en la casilla del
##   que estaba, con la vida, el calor y la energia con que se fue; el que
##   sale espera en su lugar.
## - Si cae el que pelea y le queda otro, entra ese y el turno pasa.
## - En el banquillo se descansa: al empezar cada turno de su lado, el de
##   reserva se enfria y recupera energia como si enfriara (sin curarse).
## - Gana quien tumba a los dos (BattleEngine._check_winner).
## Sin banquillo (BattleEngine.bench null) el combate es el de siempre.

## Los robots que esperan de cada lado (Array[BattleMech] por lado).
var reserves: Array = [[], []]


## Pone en el banquillo de `side` un robot con ese montaje; numero de robot
## de su lado, para que la pantalla sepa cual es (BattleMech.roster).
func add(engine: BattleEngine, side: int, build: MechBuild) -> BattleMech:
	var mech := BattleMech.new(build, engine.rules, engine.mechs[side].position)
	mech.roster = 1 + (reserves[side] as Array).size()
	mech.ult_enabled = engine.ultimate != null
	(reserves[side] as Array).append(mech)
	return mech


## El primero del banquillo de `side` que aun puede pelear, o -1.
func living(side: int) -> int:
	var waiting: Array = reserves[side]
	for i in waiting.size():
		if (waiting[i] as BattleMech).health > 0:
			return i
	return -1


## Por que no se puede relevar ahora; "" si se puede.
func why_not(engine: BattleEngine) -> String:
	return "" if living(engine.turn) >= 0 else "no le queda relevo"


## Entra el de reserva de `side` en la casilla del que pelea; `ko` si el que
## sale ha caido (entonces el turno se acaba).
func relay(engine: BattleEngine, side: int, ko: bool) -> void:
	var index := living(side)
	if index < 0:
		return
	var leaving := engine.mechs[side]
	var coming: BattleMech = reserves[side][index]
	coming.position = leaving.position
	for slot: BattleMech.Slot in coming.slots.values():
		slot.used_this_turn = false
	coming.disabled_slot = ""
	coming.immobilized = false
	coming.stunned = false
	reserves[side][index] = leaving
	engine.mechs[side] = coming
	engine.note("relay", {"side": side, "ko": ko, "in": coming.roster, "out": leaving.roster})
	if ko:
		engine.actions_left = 0


## Si cae alguno de los que pelean y le queda relevo, entra el otro. Lo
## llama BattleEngine._check_winner antes de buscar ganador. Pasado el tope
## de turnos (RulesConfig.pairs_turn_limit) gana el equipo al que le queda
## mas vida: el otro cae entero.
func replace_fallen(engine: BattleEngine) -> void:
	if engine.turn_number > engine.rules.pairs_turn_limit:
		var left := [_share(engine, 0), _share(engine, 1)]
		var loser := 0 if left[0] < left[1] else 1
		engine.note("timeout", {"loser": loser})
		engine.mechs[loser].health = 0
		for mech: BattleMech in reserves[loser]:
			mech.health = 0
		return
	for side in 2:
		if engine.mechs[side].health <= 0 and living(side) >= 0:
			relay(engine, side, true)


## Al empezar el turno de `side`: los suyos que esperan descansan.
func rest(side: int) -> void:
	for mech: BattleMech in reserves[side]:
		if mech.health <= 0:
			continue
		mech.heat = maxi(0, mech.heat - mech.cooling)
		mech.energy = mini(mech.energy_cap, mech.energy + mech.energy_regen)


## El robot numero `roster` de `side`, este peleando o esperando; null si
## no esta.
func mech_of(engine: BattleEngine, side: int, roster: int) -> BattleMech:
	if engine.mechs[side].roster == roster:
		return engine.mechs[side]
	for mech: BattleMech in reserves[side]:
		if mech.roster == roster:
			return mech
	return null


## Lo que le queda a un lado entero (el que pelea y los que esperan) y su
## maximo, para la IA: relevar no cambia lo que le queda al equipo.
func team_toughness(engine: BattleEngine, side: int) -> Vector2i:
	var mech := engine.mechs[side]
	var out := Vector2i(maxi(0, mech.toughness()), mech.max_toughness())
	for waiting: BattleMech in reserves[side]:
		out += Vector2i(maxi(0, waiting.toughness()), waiting.max_toughness())
	return out


func _share(engine: BattleEngine, side: int) -> float:
	var team := team_toughness(engine, side)
	return float(team.x) / maxf(1.0, team.y)


func clone() -> TeamBench:
	var copy := TeamBench.new()
	for side in 2:
		var list: Array = []
		for mech: BattleMech in reserves[side]:
			list.append(mech.clone())
		copy.reserves[side] = list
	return copy
