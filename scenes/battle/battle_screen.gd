class_name BattleScreen
extends Control
## Pantalla de combate. Lee el estado del motor y le envia acciones; nunca
## cambia el estado por su cuenta. Reproduce los eventos del motor uno a uno
## usando la foto de estado que trae cada evento.

signal event_played(entry: Dictionary)
signal finished(player_won: bool)
signal rematch_requested
signal menu_requested
## Eligio una de las mejoras de campo del panel (OBS-057).
signal pick_chosen(index: int)
## Se mostro la prevision de una accion (lo usa la prueba en vivo).
signal preview_shown

const STEP_SECONDS := 0.42
const COLOR_BACKGROUND := Color("0b1017")
const COLOR_WALK := Color("1f5f3a")
const COLOR_TELEPORT := Color("4b2f7a")
const COLOR_DAMAGE := Color("ffe9e0")
const COLOR_HEAT := Color("ff8a3d")
const COLOR_COOL := Color("9fd8ff")
const COLOR_DROP := Color("ffe27a")
const COLOR_REPAIR := Color("7dff9b")
const COLOR_DARK_MATTER := Color("b07bff")
const COLOR_CRIT := Color("ffd23d")
const COLOR_WARNING := Color("ff9a7d")
## Lo que devuelven el reflejo y el contraataque del arbol de mejoras.
const COLOR_REFLECT := Color("8ff0ff")
## Parte de la vida del rival desde la que un golpe es un impacto medio y no
## ligero.
const MEDIUM_IMPACT_SHARE := 0.07
## Desde esta parte de la vida maxima, un golpe es grave (OBS-052: antes solo
## el arma de pecho lo era, y casi todos los golpes contaban como ligeros).
const HEAVY_IMPACT_SHARE := 0.16

var rules: RulesConfig
var engine: BattleEngine
## Indice del mech que controla el jugador.
var player: int = 0
var enemy_ai: BattleAI
## El terreno de la arena (OBS-055, TerrainConfig); null si el modo no lo lleva.
var terrain: TerrainConfig
## Exterminio (OBS-056): las bonificaciones del jugador no se gastan con los
## turnos y pasan al robot siguiente de la oleada.
var keep_buffs := false
## Los estados (OBS-055, StateConfig); null si el modo no los lleva.
var states: StateConfig
## El medidor de definitiva (OBS-055, UltimateConfig); null si no lo lleva.
var ultimate: UltimateConfig
## Quien empieza (0 el jugador, 1 el rival); -1, el de la semilla.
var starter := -1
## Si no es null, la IA juega tambien por el jugador (pruebas automaticas).
var player_ai: BattleAI
## Si no es null, elige las jugadas del jugador pero las ejecuta a traves de
## los mismos controles que usaria una persona (pasar el raton, pulsar, elegir
## casilla). Sirve para probar la interfaz en vivo.
var ui_driver: BattleAI
## Multiplicador de velocidad de las animaciones.
var speed: float = 1.0
## Escenario del combate (data/stages.json); vacio = el de por defecto.
var stage: Dictionary = {}
var names: Array[String] = [Txt.t("you"), Txt.t("rival")]
## Combate por parejas (OBS-059, TeamBench): el robot que espera de cada lado
## (null, sin el) y su nombre. Se ponen antes de start.
var reserves: Array[MechBuild] = [null, null]
var reserve_names: Array[String] = ["", ""]
## Si al terminar se ofrece repetir el combate, y con que texto ("" = revancha).
var allow_rematch: bool = true
var rematch_text: String = ""
## Cuanto tardo la IA en decidir cada accion, en ms (para tools/fps.ps1).
var ai_think_ms: PackedFloat32Array = []
## Ajustes del jugador: con ellos la pausa deja abrirlos y la velocidad los
## sigue. Sin ellos (pruebas en vivo) la pausa no los ensena.
var settings: GameSettings
## Donde se guardan los ajustes; vacio = no se guardan.
var settings_path: String = ""
## Rendirse contra un jefe acaba la partida: la pausa lo avisa.
var surrender_ends_run: bool = false
## Las tarjetas y los motivos del abanico de acciones (ActionCards).
var _cards := ActionCards.new()
## Tarea del WorkerThreadPool en la que piensa la IA; -1 si no hay ninguna.
var _ai_task: int = -1
var _pause: Control
var _pause_resume: Button
var _pause_settings: Button
var _surrender_button: Button
var _paused: bool = false
## Primer clic en Rendirse: pide confirmacion.
var _surrender_armed: bool = false
var _surrendered: bool = false

var _arena: ArenaView
## Lo unico que hay encima de la arena: las armas en el robot, sus rayitas
## de vida, calor y energia y el rotulo del turno (BattleHud).
var _hud: BattleHud
## De quien era el turno la ultima vez que se anuncio, y lo que ensena el
## HUD de turno y acciones (va por detras del motor mientras se anima).
var _announced: int = -1
var _hud_turn: int = -1
var _hud_actions: int = 0
var _result: PanelContainer
## Las mejoras de campo para elegir (set_result_picks).
var _picks: VBoxContainer
var _result_label: Label
var _result_note: Label
var _rematch_button: Button
var _menu_button: Button

var _shown: int = 0
var _busy: bool = true
var _teleport_mode: bool = false
## Lo ultimo que se mostro de cada mech, para dibujar entre eventos.
var _state: Array[Dictionary] = []


func _ready() -> void:
	_build_ui()


## Empieza un combate nuevo. Llamar despues de anadir la pantalla al arbol.
func start(
	p_rules: RulesConfig,
	build_player: MechBuild,
	build_enemy: MechBuild,
	seed_value: int,
	difficulty: BattleAI.Difficulty,
	temper: AIConfig = null,
	carry: BattleMech = null
) -> void:
	rules = p_rules
	# Con su caracter, si el rival lo tiene (TemperLibrary).
	enemy_ai = BattleAI.new(difficulty, seed_value + 1, temper)
	var first := starter if starter >= 0 else seed_value % 2
	engine = BattleEngine.new(rules, build_player, build_enemy, seed_value, first)
	# Los robots seguidos del Exterminio (OBS-055): el jugador sigue como
	# acabo el combate anterior, sin reparar.
	if carry != null:
		engine.mechs[0].carry_from(carry)
	# Y sus bonificaciones le duran la oleada (OBS-056).
	engine.mechs[0].keep_buffs = keep_buffs
	# Y el terreno de la arena y los estados, si el modo los lleva (OBS-055).
	engine.set_terrain(terrain, seed_value)
	if states != null:
		engine.extra_rules.append(states)
	engine.set_ultimate(ultimate)
	if reserves[0] != null or reserves[1] != null:
		engine.bench = TeamBench.new()
		for side in 2:
			if reserves[side] != null:
				engine.bench.add(engine, side, reserves[side])
	_arena.set_terrain(engine.terrain)
	_shown = 0
	_busy = true
	_teleport_mode = false
	_surrendered = false
	_paused = false
	Engine.time_scale = 1.0
	_pause.hide()
	_result.hide()
	set_result_note("")
	_arena.cells = rules.arena_size
	for i in 2:
		_arena.mechs[i].setup(engine.mechs[i].build, 1 if i == 0 else -1)
	_hud.player = player
	_hud.build_for(engine.mechs[player], engine.bench)
	_announced = -1
	_hud_turn = -1
	# Espera a que el contenedor tenga tamano antes de colocar los mechs.
	await get_tree().process_frame
	await get_tree().process_frame
	_state = [_live_state(0), _live_state(1)]
	# Los eventos previos a la primera accion (por ejemplo, una regeneracion)
	# se dan por mostrados: el estado inicial ya los incluye.
	_shown = engine.events.size()
	_place_mechs()
	_show_state()
	# El combate empieza con su rotulo, y el del primer turno llega despues.
	_hud.announce(Txt.t("battle_start"), BattleHud.GOLD, names[1 - player])
	await get_tree().create_timer(0.9 / speed).timeout
	_advance()


# --- Flujo del combate -------------------------------------------------------


func _advance() -> void:
	if _surrendered:
		return
	_busy = false
	_hud_turn = engine.turn
	_hud_actions = engine.actions_left
	_refresh()
	if engine.is_over():
		_show_result()
		return
	var ai := enemy_ai if engine.turn != player else player_ai
	if ai == null:
		if ui_driver != null:
			_drive_ui()
		return  # Turno del jugador: espera a que pulse algo.
	_busy = true
	_refresh()
	var action := await _think(ai)
	if action != null and not _surrendered:
		_perform(action)


## La IA piensa en un hilo aparte, sobre su propia copia del combate, para
## que la imagen no se congele: contra un jefe una decision tarda hasta unos
## 150 ms. Empieza a pensar durante la pausa de siempre antes de actuar, asi
## que casi nunca se espera de mas. Da la misma accion que pensar aqui.
func _think(ai: BattleAI) -> BattleAction:
	var copy := engine.clone(false)
	var result: Array = [null, 0.0]
	_ai_task = WorkerThreadPool.add_task(
		func() -> void:
			var started := Time.get_ticks_usec()
			result[0] = ai.choose_action(copy)
			result[1] = (Time.get_ticks_usec() - started) / 1000.0
	)
	await get_tree().create_timer(0.3 / speed).timeout
	while not WorkerThreadPool.is_task_completed(_ai_task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(_ai_task)
	_ai_task = -1
	ai_think_ms.append(result[1])
	return result[0]


## Si se cierra la pantalla mientras la IA piensa, se espera a que acabe; y
## si estaba en pausa, el tiempo vuelve a correr.
func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if _ai_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_ai_task)
		_ai_task = -1


func _perform(action: BattleAction) -> void:
	_busy = true
	_teleport_mode = false
	_refresh()
	var reason := engine.apply(action)
	if reason != "":
		push_warning("accion rechazada: %s" % reason)
	await _play_new_events()
	_advance.call_deferred()


func _play_new_events() -> void:
	while _shown < engine.events.size():
		var entry := engine.events[_shown]
		_shown += 1
		await _play_event(entry)
		event_played.emit(entry)


func _play_event(entry: Dictionary) -> void:
	var actor: int = entry["actor"]
	var target := 1 - actor
	var snapshot: Array = entry["state"]
	var event: String = entry["event"]
	var step := STEP_SECONDS / speed
	if entry.get("shielded", false):
		Sfx.play("escudo")

	match event:
		"weapon", "stomp", "charge", "hook", "teleport", "drone":
			_event_sound(event)
			# Primero se mueve quien ataca (embestida, salto, espada).
			var attacker_cell: int = snapshot[actor]["pos"]
			if attacker_cell != _state[actor]["pos"]:
				await _approach(event, entry, actor, _arena.cell_point(attacker_cell), step)
				_arena.update_facing()
			if event == "hook":
				_arena.cable(actor, target, step * 1.6)
			var shot_color := _shot_color(entry, actor)
			var def := _event_def(entry, actor)
			var fx := def.fx if def != null else ""
			# La potencia de disparo de sus aspectos agranda el disparo (OBS-051).
			_arena.shot_power = AspectLook.shot_scale(def)
			if event == "drone":
				var drone_slot: String = entry.get("slot", "drone")
				await _arena.fire_between(actor, target, fx, shot_color, step, true, drone_slot)
			elif _is_ranged(entry, actor):
				var slot: String = entry.get("slot", "")
				await _arena.fire_between(actor, target, fx, shot_color, step, false, slot)
			else:
				var blade := str(entry.get("slot", ""))
				await _arena.strike(actor, target, fx, shot_color, step, blade)
			var damage: int = entry.get("damage", 0)
			if entry.get("shielded", false):
				_arena.float_text(_state[target]["pos"], Txt.t("shield_hit"), COLOR_COOL)
			RuleFx.hit_texts(_arena, entry, _state[target]["pos"])
			var crit: bool = entry.get("crit", false)
			if entry.has("guard"):
				GuardField.on_hit(self, entry, target)
			if damage > 0:
				_arena.mechs[target].hit(step, shot_color)
				var tier := _impact_tier(def, damage, target)
				_arena.impact(target, tier, step)
				# Lo que hace segun su elemento (OBS-052, segundo bloque).
				var element := def.element if def != null else ItemDef.Element.PHYSICAL
				_arena.element_hit(target, actor, element, tier, shot_color, speed)
				_float_damage(entry, target, damage)
				_float_answer(entry, actor, target, step)
			if crit:
				# Critico (GDD 2.9): aviso, lo que le hace al rival y su "super
				# flash" (OBS-052).
				Sfx.play("critico")
				_arena.shake(12.0)
				_arena.super_flash(_arena.mechs[target].hit_point(), COLOR_CRIT, speed)
				var cell: int = _state[target]["pos"]
				_arena.float_text(cell, Txt.t("crit_hit"), COLOR_CRIT)
				_arena.float_text(cell, Txt.t(_crit_key(entry)), COLOR_CRIT)
			if damage > 0:
				# Pausa al golpear (OBS-052): mas larga cuanto mas quita.
				var share := float(damage) / float(maxi(engine.mechs[target].max_health, 1))
				await _arena.hitstop(actor, HitJuice.stop_frames(share, crit), speed)
			var heat_gain: int = snapshot[target]["heat"] - _state[target]["heat"]
			if heat_gain > 0:
				_arena.float_text(_state[target]["pos"], "+%d" % heat_gain, COLOR_HEAT)
			await get_tree().create_timer(step).timeout
			# Despues, empujes, jalones y retrocesos.
			for i in 2:
				var cell: int = snapshot[i]["pos"]
				if cell != _state[i]["pos"] or _arena.mechs[i].position != _arena.cell_point(cell):
					# Al rival lo empujan o lo arrastran; quien dispara retrocede.
					if i == target:
						# Un impacto grave lo arrastra mas lejos: tarda mas.
						var knock: int = entry.get("knock", 1)
						var slide := step * (0.9 + 0.25 * maxi(0, knock - 1))
						_arena.mechs[i].knockback_to(_arena.cell_point(cell), slide)
					else:
						_arena.mechs[i].hop_back(_arena.cell_point(cell), step * 0.9)
			var sliding: int = entry.get("knock", 1)
			await get_tree().create_timer(step * (0.9 + 0.25 * maxi(0, sliding - 1))).timeout
		"walk":
			var destination := _arena.cell_point(entry["to"])
			if _is_jump(entry, actor):
				Sfx.play("propulsor")
				Afterimage.trail(_arena.mechs[actor], _trail_color(actor), step * 0.8, 3)
				await _arena.mechs[actor].jump_to(destination, step).finished
				_arena.dust(destination, step * 0.6)
			else:
				_move_sound(actor, step)
				await _arena.mechs[actor].move_to(destination, step).finished
		"cool", "forced_cool", "shutdown":
			var amount: int = entry.get("amount", 0)
			_arena.float_text(_state[actor]["pos"], "-%d" % amount, COLOR_COOL)
			_arena.steam(actor, step)
			Sfx.play("apagado" if event == "shutdown" else "enfriar")
			if event == "shutdown":
				_arena.mechs[actor].set_heat(1.0, true)
				await get_tree().create_timer(step * 2.0).timeout
			else:
				await get_tree().create_timer(step).timeout
		"regen":
			pass
		"repair":
			Sfx.play("reparar")
			_arena.float_text(_state[actor]["pos"], "+%d" % entry["amount"], COLOR_REPAIR)
			await get_tree().create_timer(step).timeout
		"evade":
			var who: int = entry["who"]
			Sfx.play("esquiva")
			await _arena.mechs[who].blink_to(_arena.cell_point(entry["to"]), step).finished
		"drop_spawn":
			Sfx.play("nave")
			await _arena.ship_drop(entry["drop"], step * 1.6)
		"barrier":
			Sfx.play("escudo")
			_arena.float_text(_state[actor]["pos"], Txt.t("shield_hit"), COLOR_COOL)
			_arena.flash(_arena.mechs[actor].hit_point(), COLOR_COOL, 90.0, step)
			await get_tree().create_timer(step).timeout
		"repair_kit":
			Sfx.play("reparar")
			var healed := "+%d" % entry["amount"]
			_arena.float_text(_state[actor]["pos"], healed, COLOR_REPAIR)
			await get_tree().create_timer(step).timeout
		"dark_matter":
			# La ultima arma (GDD 2.10): secuencia propia segun el tipo del arma
			# de pecho, y el rival sale despedido hasta el borde.
			var chest_type := ""
			if engine.mechs[actor].slots.has("chest"):
				chest_type = engine.mechs[actor].slots["chest"].def.weapon_type
			await _arena.dark_matter(actor, target, chest_type, COLOR_DARK_MATTER, step)
			_arena.mechs[target].hit(step, COLOR_DARK_MATTER)
			_arena.super_flash(_arena.mechs[target].hit_point(), COLOR_DARK_MATTER, speed)
			await _arena.hitstop(actor, HitJuice.STOP_KO, speed)
			var cell: int = _state[target]["pos"]
			_arena.float_text(cell, "-%d" % entry["damage"], COLOR_DARK_MATTER)
			if entry.get("crit", false):
				Sfx.play("critico")
				_arena.float_text(cell, Txt.t("crit_hit"), COLOR_CRIT)
				_arena.float_text(cell, Txt.t(_crit_key(entry)), COLOR_CRIT)
			await get_tree().create_timer(step).timeout
			var edge: int = snapshot[target]["pos"]
			if edge != cell:
				var away := _arena.cell_point(edge)
				await _arena.mechs[target].knockback_to(away, step * 2.6).finished
				_arena.dust(away, step)
			await get_tree().create_timer(step * 0.8).timeout
		"lava", "terrain_repair", "trap", "burn", "burn_out", "ultimate":
			await RuleFx.play(_arena, entry, snapshot, step)
		"drop_taken":
			Sfx.play("bonificacion")
			var percent := roundi(float(entry["amount"]) * 100.0)
			var label := "+%d %% %s" % [percent, Txt.t("drop_%s_short" % entry["kind"])]
			_arena.float_text(snapshot[entry["who"]]["pos"], label, COLOR_DROP)
			await get_tree().create_timer(step).timeout
		"relay":
			await RelayFx.play(self, entry, step)
		"timeout":
			_hud.announce(Txt.t("pairs_timeout"), BattleHud.GOLD)
		"win":
			var loser := 1 - int(entry["winner"])
			# El golpe final se congela mas y el KO completo (OBS-052).
			await _arena.hitstop(1 - loser, HitJuice.STOP_KO, speed)
			await KoFx.play(_arena, loser, step)

	_state = [snapshot[0], snapshot[1]]
	# Cada evento trae la bonificacion que queda en la arena tras el.
	_arena.set_drop(entry.get("drop", {}))
	_arena.update_facing()
	_show_state()


## Como llega el atacante junto al rival antes de golpear, segun la jugada:
## el teletransporte aparece, la embestida arranca de golpe y la espada salta.
## Las armas que retroceden o avanzan se mueven despues del disparo.
func _approach(event: String, entry: Dictionary, actor: int, point: Vector2, step: float) -> void:
	var mover := _arena.mechs[actor]
	# Estelas fantasma (OBS-052, segundo bloque) del color de su elemento.
	var trail := _trail_color(actor)
	match event:
		"teleport":
			Afterimage.leave(mover, trail, step)
			await mover.blink_to(point, step).finished
			Afterimage.leave(mover, trail, step)
		"charge":
			Afterimage.trail(mover, trail, step * 0.6, 5)
			await mover.dash_to(point, step * 0.6).finished
		"weapon":
			var def := _event_def(entry, actor)
			if def != null and def.has_tag(ItemDef.TAG_SWORD):
				Afterimage.trail(mover, trail, step * 0.7, 3)
				await mover.jump_to(point, step * 0.8).finished
				_arena.dust(point, step * 0.5)
		_:
			await mover.move_to(point, step).finished


## Los que esperan de cada lado para la esquina del HUD (combate por
## parejas); vacio sin el.
func _bench_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = [{}, {}]
	for side in 2 if engine.bench != null else 0:
		for mech: BattleMech in engine.bench.reserves[side]:
			rows[side] = {
				"name": reserve_name(side, mech.roster),
				"health": float(mech.health) / maxf(1.0, mech.max_health),
				"heat": float(mech.heat) / maxf(1.0, mech.heat_cap),
				"energy": float(mech.energy) / maxf(1.0, mech.energy_cap),
			}
	return rows


## El nombre del robot `roster` de `side` (combate por parejas): el que
## empieza lleva el del lado; el que espera, el suyo.
func reserve_name(side: int, roster: int) -> String:
	return names[side] if roster == 0 or reserve_names[side] == "" else reserve_names[side]


## Lo que suena al moverse segun sus piernas (OBS-059, punto 3): pasos, el
## zumbido de las ruedas, el traqueteo de las orugas o el de levitar.
func _move_sound(index: int, step: float) -> void:
	var legs := engine.mechs[index].build.legs
	match MechView.locomotion_of(legs):
		"roll":
			Sfx.play("rodar_orugas" if legs.has_tag(ItemDef.TAG_TRACKS) else "rodar_ruedas")
		"hover":
			Sfx.play("levitar")
		_:
			Sfx.play("paso")
			Sfx.play("paso", step * 0.5)


## El color de las estelas de un robot: el de su torso (su pintura).
func _trail_color(index: int) -> Color:
	var build := engine.mechs[index].build
	return ShotFx.ammo_color(build.paint_of("torso")) if build != null else Color.WHITE


## Un movimiento es un salto si va mas lejos de lo que el mech anda o si
## pasa por encima del rival (reglas del original).
func _is_jump(entry: Dictionary, actor: int) -> bool:
	var from: int = entry["from"]
	var to: int = entry["to"]
	var rival: int = _state[1 - actor]["pos"]
	var mech := engine.mechs[actor]
	var walk: int = mech.slots["legs"].def.walk + int(mech.skill("mobility"))
	return absi(to - from) > walk or (from - rival) * (to - rival) < 0


## Pieza con la que se hizo la jugada de un evento, o null.
func _event_def(entry: Dictionary, actor: int) -> ItemDef:
	var slot: String = entry.get("slot", "")
	if slot != "" and engine.mechs[actor].slots.has(slot):
		return engine.mechs[actor].slots[slot].def
	return null


## Tramo del impacto de un golpe (GDD 2.10): las armas de brazo (y las
## piernas y el asistente) ligero; las de hombro de ligero a medio segun el
## dano que hacen frente a la vida del rival; las de pecho grave.
func _impact_tier(def: ItemDef, damage: int, target: int) -> String:
	if def == null:
		return "light"
	if def.type == ItemDef.Type.CHEST:
		return "heavy"
	var share := float(damage) / float(maxi(engine.mechs[target].max_health, 1))
	if share >= HEAVY_IMPACT_SHARE:
		return "heavy"
	return "medium" if share >= MEDIUM_IMPACT_SHARE else "light"


## Las armas que no son cuerpo a cuerpo disparan un proyectil.
func _is_ranged(entry: Dictionary, actor: int) -> bool:
	var def := _event_def(entry, actor)
	return entry["event"] == "weapon" and def != null and not def.has_tag(ItemDef.TAG_MELEE)


func _shot_color(entry: Dictionary, actor: int) -> Color:
	var def := _event_def(entry, actor)
	return ShotFx.ammo_color(def.element) if def != null else Color.WHITE


## Juega el turno del jugador usando los controles de la interfaz.
func _drive_ui() -> void:
	var pause := 0.5 / speed
	await get_tree().create_timer(pause).timeout
	var action := ui_driver.choose_action(engine)
	if action == null or not _can_act():
		return
	match action.type:
		BattleAction.Type.WALK:
			preview_shown.emit()
			await get_tree().create_timer(pause).timeout
			_on_cell_clicked(action.position)
		BattleAction.Type.TELEPORT:
			_on_teleport_requested()
			preview_shown.emit()
			await get_tree().create_timer(pause).timeout
			_on_cell_clicked(action.position)
		_:
			# "Pasa el raton" por la accion: el abanico se abre con su tarjeta.
			_hud.demo(action)
			preview_shown.emit()
			await get_tree().create_timer(pause).timeout
			_on_action_chosen(action)


# --- Entrada del jugador -----------------------------------------------------


func _on_action_chosen(action: BattleAction) -> void:
	if _can_act() and engine.why_illegal(action) == "":
		_perform(action)


func _on_teleport_requested() -> void:
	if not _can_act():
		return
	_teleport_mode = not _teleport_mode
	_refresh()


func _on_cell_clicked(cell: int) -> void:
	if not _can_act():
		return
	if _teleport_mode:
		if cell in engine.teleportable_positions():
			_perform(BattleAction.teleport(cell))
	elif cell in engine.walkable_positions():
		_perform(BattleAction.walk(cell))


func _can_act() -> bool:
	return (
		not _busy
		and not _paused
		and not _surrendered
		and not engine.is_over()
		and engine.turn == player
		and player_ai == null
	)


# --- Dibujo ------------------------------------------------------------------


func _refresh() -> void:
	if engine == null:
		return
	var can_act := _can_act()
	# Con la baliza en la mano se ve la arena entera, para saltar a donde sea
	# (OBS-035): el rival elige entre todas las casillas, y el jugador tambien.
	_arena.overview = _teleport_mode and can_act
	_hud.refresh(can_act, _cards.reason_for, _cards.uses_left_for)
	if engine.turn != _announced and not engine.is_over() and not _surrendered:
		# El turno no esta fijo en pantalla: se anuncia al cambiar y se va.
		_announced = engine.turn
		var mine := engine.turn == player
		var words := Txt.t("your_turn" if mine else "rival_turn").to_upper()
		_hud.announce(words, BattleHud.GOLD if mine else COLOR_WARNING)
	var highlights := {}
	if can_act:
		var tint := COLOR_TELEPORT if _teleport_mode else COLOR_WALK
		var cells := (
			engine.teleportable_positions() if _teleport_mode else engine.walkable_positions()
		)
		for cell in cells:
			highlights[cell] = tint
	_arena.set_highlights(highlights)
	_show_state()


## El dano de un golpe: lo que paro el manto de plasma, en cian, y lo que
## llego a la vida (OBS-041); si el manto se rompe, estalla.
func _float_damage(entry: Dictionary, target: int, damage: int) -> void:
	var cell: int = _state[target]["pos"]
	var soaked: int = entry.get("layer", 0)
	if soaked > 0:
		_arena.float_text(cell, "-%d" % soaked, PlasmaMantle.COLOR)
	if damage - soaked > 0:
		_arena.float_text(cell, "-%d" % (damage - soaked), COLOR_DAMAGE)
	if entry.get("layer_broken", false):
		Sfx.play("escudo")
		_arena.float_text(cell, Txt.t("layer_broken"), PlasmaMantle.EDGE)
		var mantle := _mantle(target)
		if mantle != null:
			mantle.burst()


## Lo que hacen las especializaciones del robot golpeado (arbol de mejoras,
## OBS-051): el bastion que paro parte, el reflejo y el contraataque que le
## llegan a quien pego, y la energia que absorbio.
func _float_answer(entry: Dictionary, actor: int, target: int, step: float) -> void:
	var cell: int = _state[target]["pos"]
	if entry.get("bastion", false):
		_arena.float_text(cell, Txt.t("fx_bastion"), COLOR_COOL)
	var back := int(entry.get("reflected", 0)) + int(entry.get("countered", 0))
	if back > 0:
		var said := "fx_counter" if entry.has("countered") else "fx_reflect"
		_arena.float_text(cell, Txt.t(said), COLOR_REFLECT)
		_arena.mechs[actor].hit(step, COLOR_REFLECT)
		_arena.float_text(_state[actor]["pos"], "-%d" % back, COLOR_REFLECT)
	if entry.has("absorbed"):
		_arena.float_text(cell, Txt.t("fx_absorb", [int(entry["absorbed"])]), COLOR_COOL)


## El manto de plasma de un robot (lo crea la primera vez); null si no lleva.
func _mantle(index: int) -> PlasmaMantle:
	if int(_state[index].get("layer_max", 0)) <= 0:
		return null
	var view := _arena.mechs[index]
	var mantle := view.get_node_or_null("Manto") as PlasmaMantle
	if mantle == null:
		mantle = PlasmaMantle.new()
		mantle.name = "Manto"
		view.add_child(mantle)
	mantle.height = view.body_height() / maxf(absf(view.scale.y), 0.01)
	return mantle


func _show_state() -> void:
	var vitals: Array[Dictionary] = []
	for i in 2:
		var state := _state[i]
		var top := int(state.get("max_health", engine.mechs[i].max_health))
		var health := float(state["health"]) / float(maxi(top, 1))
		var energy := float(state["energy"]) / float(maxi(state["energy_cap"], 1))
		var stuck: bool = state.get("immobilized", false)
		var disabled: String = state.get("disabled", "")
		_arena.mechs[i].set_condition(health, energy, stuck, disabled, state.get("stunned", false))
		var ratio := float(state["heat"]) / float(maxi(state["heat_cap"], 1))
		_arena.mechs[i].set_heat(ratio)
		var layer_max: int = state.get("layer_max", 0)
		var layer := float(state.get("layer", 0)) / float(maxi(layer_max, 1))
		var mantle := _mantle(i)
		if mantle != null:
			mantle.share = layer
		var field := GuardField.of(self, i)
		if field != null:
			field.share = float(state.get("guard", 0)) / maxf(1.0, float(state["guard_max"]))
		(
			vitals
			. append(
				{
					"health": health,
					"heat": ratio,
					"energy": energy,
					"over": ratio > 1.0,
					"layer": layer if layer_max > 0 else -1.0,
					"states": state.get("states", {}),
					"ult": float(state.get("ult", 0.0)) if engine.mechs[i].ult_enabled else -1.0,
				}
			)
		)
	_hud.show_state(vitals, _hud_turn, _hud_actions)
	_hud.bench = _bench_rows()


func _place_mechs() -> void:
	for i in 2:
		_arena.mechs[i].place(_arena.cell_point(_state[i]["pos"]))
	_arena.update_facing()


func _show_result() -> void:
	_show_outcome(engine.winner == player)


func _show_outcome(won: bool) -> void:
	Sfx.jingle("victoria" if won else "derrota")
	_result_label.text = Txt.t("victory") if won else Txt.t("defeat")
	_result_label.add_theme_color_override(
		"font_color", Color("7dff9b") if won else Color("ff7d7d")
	)
	_result.show()
	finished.emit(won)


## Linea bajo el resultado: lo que el jugador cobra o pierde con el combate.
## Las teclas del resultado: la de otro combate (su texto y si se ve) y la de
## volver (en la racha de la arena, "Cobrar"; OBS-049).
func set_result_choices(again: String, show_again: bool, back: String) -> void:
	if _rematch_button != null:
		_rematch_button.text = again
		_rematch_button.visible = show_again and allow_rematch
	if _menu_button != null:
		_menu_button.text = back


## Las mejoras de campo para elegir entre robots del Exterminio (OBS-057):
## un boton por cada una, y mientras estan, no hay tecla de revancha.
func set_result_picks(labels: Array[String]) -> void:
	for child in _picks.get_children():
		child.queue_free()
	for i in labels.size():
		var button := Button.new()
		button.text = labels[i]
		button.custom_minimum_size = Vector2(420, 40)
		button.pressed.connect(func() -> void: pick_chosen.emit(i))
		_picks.add_child(button)
	_picks.visible = not labels.is_empty()
	if _rematch_button != null and not labels.is_empty():
		_rematch_button.visible = false


func set_result_note(text: String) -> void:
	if _surrendered:
		text = Txt.t("surrendered") + (String.chr(10) + text if text != "" else "")
	_result_note.text = text
	_result_note.visible = text != ""


func _live_state(index: int) -> Dictionary:
	var m := engine.mechs[index]
	return {
		"pos": m.position,
		"health": m.health,
		"heat": m.heat,
		"energy": m.energy,
		"heat_cap": m.heat_cap,
		"energy_cap": m.energy_cap,
		"cooling": m.cooling,
		"regen": m.energy_regen,
		"res": m.res.duplicate(),
		"max_health": m.max_health,
		"roster": m.roster,
		"guard": m.guard_left,
		"guard_max": m.guard_max,
	}


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = COLOR_BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	# Toda la pantalla es el juego: la arena la ocupa entera y encima solo
	# va el HUD, que no tiene barras ni botones.
	_arena = ArenaView.new()
	_arena.set_stage(stage)
	_arena.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arena.cell_clicked.connect(_on_cell_clicked)
	add_child(_arena)
	_hud = BattleHud.new()
	_hud.arena = _arena
	_cards.screen = self
	_hud.card_for = _cards.card_for
	_hud.action_chosen.connect(_on_action_chosen)
	_hud.teleport_requested.connect(_on_teleport_requested)
	add_child(_hud)

	# Resultado, centrado sobre la arena.
	_result = PanelContainer.new()
	_result.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result.custom_minimum_size = Vector2(360, 170)
	var result_style := StyleBoxFlat.new()
	result_style.bg_color = Color("141c27")
	result_style.border_color = Color("5a6f88")
	result_style.set_border_width_all(2)
	result_style.set_corner_radius_all(8)
	result_style.set_content_margin_all(18)
	_result.add_theme_stylebox_override("panel", result_style)
	_result.position -= _result.custom_minimum_size / 2.0
	add_child(_result)
	var result_box := VBoxContainer.new()
	result_box.alignment = BoxContainer.ALIGNMENT_CENTER
	result_box.add_theme_constant_override("separation", 14)
	_result.add_child(result_box)
	_result_label = _label(result_box, 44)
	_result_note = _label(result_box, 18)
	_result_note.hide()
	_picks = VBoxContainer.new()
	_picks.add_theme_constant_override("separation", 8)
	_picks.hide()
	result_box.add_child(_picks)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	result_box.add_child(buttons)
	var rematch := Button.new()
	_rematch_button = rematch
	rematch.text = rematch_text if rematch_text != "" else Txt.t("rematch")
	rematch.visible = allow_rematch
	rematch.custom_minimum_size = Vector2(130, 42)
	rematch.pressed.connect(func() -> void: rematch_requested.emit())
	buttons.add_child(rematch)
	var menu := Button.new()
	_menu_button = menu
	menu.text = Txt.t("menu")
	menu.custom_minimum_size = Vector2(130, 42)
	menu.pressed.connect(func() -> void: menu_requested.emit())
	buttons.add_child(menu)
	_result.hide()
	_build_pause()


## Lo que suena al empezar una jugada (los disparos suenan desde ShotFx).
func _event_sound(event: String) -> void:
	match event:
		"stomp":
			Sfx.play("pisoton")
		"charge":
			Sfx.play("propulsor")
		"hook":
			Sfx.play("arpon")
		"teleport":
			Sfx.play("salto")


# --- Pausa -------------------------------------------------------------------


## Pausa (Esc): congela el combate por encima de todo, con Continuar, Ajustes
## y Rendirse.
func _build_pause() -> void:
	_pause = Control.new()
	_pause.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_pause)
	var dim := ColorRect.new()
	dim.color = SettingsPanel.COLOR_DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 0)
	panel.add_theme_stylebox_override("panel", SettingsPanel.frame_style())
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_label(box, 40).text = Txt.t("pause_title")
	var hint := _label(box, 15)
	hint.text = Txt.t("pause_hint")
	hint.add_theme_color_override("font_color", SettingsPanel.COLOR_MUTED)
	_pause_resume = _pause_button(box, Txt.t("pause_resume"), set_paused.bind(false))
	_pause_settings = _pause_button(box, Txt.t("settings_open"), open_settings)
	_surrender_button = _pause_button(box, Txt.t("surrender"), surrender)
	_pause.hide()


func _pause_button(box: VBoxContainer, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 44)
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	box.add_child(button)
	return button


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if engine == null or _result.visible or _surrendered:
		return
	get_viewport().set_input_as_handled()
	set_paused(not _paused)


func is_paused() -> bool:
	return _paused


## Congela o suelta el combate: con la escala de tiempo a 0 se paran las
## animaciones, los temporizadores y la pausa antes de cada accion de la IA.
func set_paused(on: bool) -> void:
	if on and (_surrendered or _result.visible):
		return
	if on != _paused:
		Sfx.play("ui_abrir" if on else "ui_cerrar")
	_paused = on
	Engine.time_scale = 0.0 if on else 1.0
	_pause.visible = on
	_pause_settings.visible = settings != null
	_surrender_armed = false
	_surrender_button.text = Txt.t("surrender")
	_surrender_button.remove_theme_color_override("font_color")
	if on:
		_pause_resume.grab_focus()
	if engine != null:
		_refresh()


## Abre los ajustes encima de la pausa; la velocidad del combate los sigue.
func open_settings() -> void:
	if settings == null:
		return
	var panel := SettingsPanel.open(self, settings, settings_path)
	panel.changed.connect(func() -> void: speed = settings.speed())


## Rendirse cuenta como derrota. El primer clic pide confirmacion (contra un
## jefe avisa de que se acaba la partida); el segundo termina el combate.
## El motor no cambia: el combate se deja sin terminar y se da por perdido.
func surrender() -> void:
	if _surrendered or _result.visible:
		return
	if not _surrender_armed:
		_surrender_armed = true
		_surrender_button.text = Txt.t(
			"surrender_confirm_boss" if surrender_ends_run else "surrender_confirm"
		)
		_surrender_button.add_theme_color_override("font_color", COLOR_WARNING)
		return
	_surrendered = true
	set_paused(false)
	_busy = true
	_refresh()
	set_result_note("")
	_show_outcome(false)


func _label(parent: Node, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


## El rotulo del efecto de un critico; con M7, una sobrecarga que no entra
## porque el rival acaba de perder una accion por otra.
static func _crit_key(entry: Dictionary) -> String:
	if entry.get("stun_resisted", false):
		return "crit_stun_resisted"
	return "crit_" + str(entry["crit_effect"])
