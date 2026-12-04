class_name LiveGearTest
extends LiveHangarTest
## Pruebas en vivo de lo que se anadio despues (salieron de LiveHangarTest,
## que llego a las 1000 lineas): el escudo que se compra (OBS-022), el
## segundo bloque de efectos (OBS-052) y lo que cambia con la clase y los
## aspectos de las piernas (OBS-045). Todas sin guardar nada.


## Prueba en vivo del escudo que se compra (`--menu-shot=escudo`, con
## `--real-profile` y sin guardar; OBS-022): su soporte vacio en el robot
## desarmado, la etiqueta y el estuche para montarlo; montado un Broquel; y
## un combate de la arena en el que el rival lleva el suyo (porque tu lo
## llevas): las dos paredes levantadas y como estalla cada una con su
## primer golpe.
func shield_test() -> void:
	var profile := main._profile
	await get_tree().create_timer(0.8).timeout
	var hangar := main._menu as WorkshopScreen
	var stage := hangar._stage
	var view := stage.teardown
	await shot("soporte_vacio")
	await _click(view.rect_of("slot:shield").get_center())
	await get_tree().create_timer(0.4).timeout
	await shot("etiqueta_vacia")
	var mount: Rect2 = stage.tag._keys.get("change", Rect2())
	await _click(mount.get_center())
	await get_tree().create_timer(0.6).timeout
	print("ESCUDO estuche=%s hueco=%s" % [stage.parts_case.is_open(), stage.parts_case.key])
	await shot("estuche")
	profile.owned.append("escudo_broquel")
	profile.parts["escudo_broquel"] = {"tier": ItemDef.Tier.MYTHIC, "level": 15}
	Garage.set_slot(profile.build, "shield", "escudo_broquel")
	hangar = main.open_workshop()
	await get_tree().create_timer(0.8).timeout
	view = hangar._stage.teardown
	await _click(view.rect_of("slot:shield").get_center())
	await get_tree().create_timer(0.4).timeout
	await shot("montado")
	hangar.open_parts()
	await get_tree().create_timer(0.8).timeout
	await shot("computadora")
	hangar.close_panels()
	await get_tree().create_timer(0.4).timeout
	# Un rival de lo alto de la racha, que aguanta y devuelve los golpes.
	profile.arena_streak = 12
	main._on_arena_pressed()
	var battle := main._battle
	battle.player_ai = BattleAI.new(BattleAI.Difficulty.HARD, 7)
	battle.speed = float(main._args.get("speed", "1.5"))
	var mechs := battle.engine.mechs
	print(
		(
			"ESCUDO tuyo=%d (%.0f %%) rival=%d (%.0f %%) %s"
			% [
				mechs[0].guard_max,
				mechs[0].guard_share * 100.0,
				mechs[1].guard_max,
				mechs[1].guard_share * 100.0,
				mechs[1].build.shield.display_name if mechs[1].build.shield else "-"
			]
		)
	)
	await get_tree().create_timer(1.0).timeout
	for i in 2:
		var wall := battle._arena.mechs[i].get_node_or_null("Escudo") as GuardField
		print(
			(
				"ESCUDO pared %d: %s"
				% [
					i,
					(
						"no"
						if wall == null
						else (
							"parte=%.2f alto=%.0f escala=%s"
							% [wall.share, wall.height, wall.global_scale]
						)
					)
				]
			)
		)
	await shot("paredes")
	var seen := [false, false]
	var flashed := [false, false]
	var waited := 0.0
	while waited < 90.0 and not (seen[0] and seen[1]) and main._battle == battle:
		await get_tree().process_frame
		waited += get_process_delta_time()
		for i in 2:
			var field := battle._arena.mechs[i].get_node_or_null("Escudo") as GuardField
			if field == null:
				continue
			if not flashed[i] and field._flash > 0.5:
				flashed[i] = true
				await shot("para_%d" % i)
			if not seen[i] and field._burst > 0.0:
				seen[i] = true
				await get_tree().create_timer(0.08).timeout
				await shot("estalla_%d_a" % i)
				await get_tree().create_timer(0.18).timeout
				await shot("estalla_%d_b" % i)
	while waited < 150.0 and not battle.engine.is_over() and main._battle == battle:
		await get_tree().create_timer(0.5).timeout
		waited += 0.5
	var hits := [{}, {}]
	for entry in battle.engine.events:
		if int(entry.get("damage", 0)) > 0 and entry.has("slot"):
			var row: Array = hits[entry["actor"]].get(entry["slot"], [])
			row.append(int(entry["damage"]) + int(entry.get("guard", 0)))
			hits[entry["actor"]][entry["slot"]] = row
	print("ESCUDO golpes tuyos=%s" % [hits[0]])
	print("ESCUDO golpes rival=%s" % [hits[1]])
	print("ESCUDO vida tuya=%d rival=%d" % [mechs[0].max_health, mechs[1].max_health])
	for entry in battle.engine.events:
		if entry.has("guard"):
			print(
				(
					"ESCUDO turno=%d golpea=%d paro=%d llego=%d"
					% [entry["turn"], entry["actor"], entry["guard"], entry.get("damage", 0)]
				)
			)
	get_tree().quit(0)


## Prueba en vivo del segundo bloque de efectos (`--menu-shot=efectos`,
## OBS-052): en un combate libre parado en tu turno, un golpe de cada
## elemento (esquirlas, brasas y calima, rayos), la embestida con su estela,
## la materia oscura con el mundo a oscuras y su onda, y el KO completo.
func effects_test() -> void:
	await get_tree().create_timer(0.5).timeout
	var tier := ItemDef.Tier.EPIC
	var spec := {
		"mode": "free",
		"player": "hibrido_quimera",
		"items": main._library.specs["hibrido_quimera"]["items"].duplicate(true),
		"name": "Prueba",
		"enemy": "energia_tempestad",
		"enemy_tier": tier,
		"enemy_level": 10,
		"player_tier": tier,
		"player_level": 10,
		"difficulty": 1,
		"seed": 3,
	}
	main._start_battle(spec)
	var battle := main._battle
	battle.starter = 0
	await get_tree().create_timer(2.5).timeout
	var arena := battle._arena
	for element in 3:
		var tint := ShotFx.ammo_color(element)
		arena.mechs[1].hit(0.4, tint)
		arena.impact(1, "heavy", 0.4)
		arena.element_hit(1, 0, element, "heavy", tint)
		await get_tree().create_timer(0.1).timeout
		await shot("golpe_%d_a" % element)
		await get_tree().create_timer(0.2).timeout
		await shot("golpe_%d_b" % element)
		await get_tree().create_timer(0.9).timeout
	var mover := arena.mechs[0]
	var home := mover.position
	var near := arena.mechs[1].position + Vector2(-ArenaView.CELL_WIDTH, 0.0)
	Afterimage.trail(mover, ShotFx.ammo_color(1), 0.6, 5)
	mover.dash_to(near, 0.6)
	await get_tree().create_timer(0.5).timeout
	await shot("estela")
	await get_tree().create_timer(0.6).timeout
	mover.move_to(home, 0.3)
	await get_tree().create_timer(0.6).timeout
	arena.dark_matter(0, 1, "canon", Color("b98cff"), 0.5)
	await get_tree().create_timer(1.6).timeout
	await shot("oscura_carga")
	var shade_wait := 0.0
	while shade_wait < 3.0 and mover.z_index > 0:
		await get_tree().process_frame
		shade_wait += get_process_delta_time()
	await get_tree().create_timer(0.12).timeout
	await shot("oscura_onda")
	await get_tree().create_timer(0.25).timeout
	await shot("oscura_onda_b")
	await get_tree().create_timer(1.5).timeout
	KoFx.play(arena, 1, 0.5)
	for i in 6:
		await get_tree().create_timer(0.35).timeout
		await shot("ko_%d" % i)
	get_tree().quit(0)


## Prueba en vivo de lo que cambia de dibujo con la clase y de los aspectos
## de las piernas (OBS-045, punto 3; `--menu-shot=piernas`, con
## `--real-profile` y sin guardar): los especiales de la bandeja en su fase,
## la etiqueta de las piernas con sus aspectos, las piernas con todos a 0, 5
## y 10, y en combate con unas piernas que andan y sus brasas a 10.
func legs_test() -> void:
	var profile := main._profile
	profile.gold = maxi(profile.gold, 50_000_000)
	await get_tree().create_timer(0.8).timeout
	var workshop := main.open_workshop()
	var stage := workshop._stage
	await get_tree().create_timer(0.6).timeout
	var view := stage.teardown
	await shot("bandeja")
	await _click(view.global_position + view.rect_of("slot:legs").get_center())
	await get_tree().create_timer(0.5).timeout
	var tag := stage.tag
	print("PIERNAS tecla de aspectos=%s" % tag._keys.has("aspects"))
	if tag._keys.has("aspects"):
		await _click(tag.global_position + tag._keys["aspects"].get_center())
		await get_tree().create_timer(0.5).timeout
	await shot("aspectos")
	var legs := main._bench.resolved(profile, str(profile.build.get("legs", "")))
	print("PIERNAS %s aspectos=%s" % [legs.id, main._aspects.ids_for(legs)])
	for level: int in [5, 10]:
		var levels := {}
		for id in main._aspects.ids_for(legs):
			levels[id] = level
		profile.aspects[legs.progress_id()] = levels
		workshop.refresh()
		await get_tree().create_timer(0.9).timeout
		await shot("piernas_%02d" % level)
	# En combate, con unas piernas que andan (las pisabrasas) y todo a 10.
	profile.owned.append("piernas_pisabrasas")
	profile.parts["piernas_pisabrasas"] = {"tier": ItemDef.Tier.MYTHIC, "level": 30}
	Garage.set_slot(profile.build, "legs", "piernas_pisabrasas")
	var walking := main._catalog.get_item("piernas_pisabrasas")
	var all := {}
	for id in main._aspects.ids_for(walking):
		all[id] = 10
	profile.aspects[walking.progress_id()] = all
	main._on_arena_pressed()
	main._battle.player_ai = BattleAI.new(BattleAI.Difficulty.HARD, 3)
	await get_tree().create_timer(2.2).timeout
	await shot("combate")
	await get_tree().create_timer(1.5).timeout
	await shot("combate_b")
	get_tree().quit(0)


## Prueba en vivo de las piernas que ruedan (OBS-059, punto 3;
## `--menu-shot=ruedas`, con `--real-profile` y sin guardar): un combate de
## la arena contra un rival que rueda (la probabilidad, a 1) y los dos
## robots moviendose: el desenfoque de las ruedas u orugas y el polvo de
## detras. Dice que piernas lleva cada uno.
func rolling_test() -> void:
	await get_tree().create_timer(0.8).timeout
	main._rival_gear.rolling_chance = 1.0
	main._on_arena_pressed()
	var battle := main._battle
	var arena := battle._arena
	var mechs := battle.engine.mechs
	print("RUEDAS tuyas=%s rival=%s" % [mechs[0].build.legs.id, mechs[1].build.legs.id])
	battle.set_process(false)
	await get_tree().create_timer(1.6).timeout
	for i in 2:
		var view := arena.mechs[i]
		var home := view.position
		var away := home + Vector2(ArenaView.CELL_WIDTH * (1.0 if i == 0 else -1.0), 0.0)
		view.move_to(away, 0.9)
		await get_tree().create_timer(0.45).timeout
		await shot("rueda_%d" % i)
		await get_tree().create_timer(0.6).timeout
		view.move_to(home, 0.6)
		await get_tree().create_timer(0.8).timeout
	get_tree().quit(0)


## Prueba en vivo del rotulo para salir (OBS-050, `--menu-shot=salir`, con
## `--real-profile` y sin guardar): se abre cada cosa del hangar (el estuche
## de una pieza, la consola de mejoras, el especialista y los ajustes), se ve
## el rotulo abajo a la izquierda y se pulsa: todo tiene que cerrarse.
func exit_test() -> void:
	await get_tree().create_timer(0.8).timeout
	var workshop := main.open_workshop()
	var stage := workshop._stage
	await get_tree().create_timer(0.6).timeout
	for page: String in ["taller", "mejoras", "especialista", "ajustes"]:
		if page == "taller":
			await _click(stage.teardown.rect_of("slot:side0").get_center())
			await get_tree().create_timer(0.4).timeout
			var change: Rect2 = stage.tag._keys.get("change", Rect2())
			await _click(change.get_center())
		else:
			workshop.show_page(page)
		await get_tree().create_timer(0.7).timeout
		var sign := Rect2(workshop._exit.position, workshop._exit.size)
		print("SALIR %s: rotulo a la vista=%s" % [page, workshop._exit.visible])
		await _move(sign.get_center())
		await get_tree().create_timer(0.3).timeout
		await shot("abierto_" + page)
		var before := workshop.current_page()
		await _click(sign.get_center())
		await get_tree().create_timer(0.6).timeout
		print("SALIR %s: abierto=%s, tras el rotulo=%s" % [page, before, workshop.current_page()])
	await shot("cerrado")
	get_tree().quit(0)


## Prueba en vivo del combate por parejas (OBS-059, `--menu-shot=parejas`,
## con `--real-profile` y sin guardar): la pestaña de parejas en el monitor
## (los dos rivales y tu compañero) y un combate entero con la IA llevando
## tus robots: el banquillo de cada lado y los relevos (capturas durante
## cada uno). Dice cuantos relevos hubo, cuantos al caer y quien gano.
func pairs_test() -> void:
	await get_tree().create_timer(0.8).timeout
	var hangar := main.open_workshop()
	await get_tree().create_timer(0.5).timeout
	hangar.open_missions("pairs")
	await get_tree().create_timer(2.6).timeout
	await shot("monitor")
	var mate := PairsSetup.partner(main)
	print("PAREJAS compañero=%s prestado=%s" % [mate["name"], mate["loaned"]])
	main.start_mission("pairs")
	var battle := main._battle
	battle.player_ai = BattleAI.new(BattleAI.Difficulty.HARD, 5)
	battle.speed = float(main._args.get("speed", "1.5"))
	await get_tree().create_timer(2.0).timeout
	await shot("inicio")
	var seen := 0
	var waited := 0.0
	while waited < 240.0 and not battle.engine.is_over() and main._battle == battle:
		await get_tree().create_timer(0.1).timeout
		waited += 0.1
		var playing := battle._shown - 1
		if playing >= 0 and playing < battle.engine.events.size() and seen < 4:
			var entry: Dictionary = battle.engine.events[playing]
			if entry["event"] == "relay" and int(entry.get("_shot", 0)) == 0:
				entry["_shot"] = 1
				seen += 1
				await get_tree().create_timer(0.35).timeout
				await shot("relevo_%d" % seen)
	await get_tree().create_timer(3.0).timeout
	await shot("final")
	var relays := 0
	var falls := 0
	for entry in battle.engine.events:
		if entry["event"] == "relay":
			relays += 1
			falls += 1 if entry.get("ko", false) else 0
	var kinds := {}
	var damage := [0, 0]
	for entry in battle.engine.events.slice(battle.engine.events.size() / 2):
		var key := "%s/%d" % [entry["event"], int(entry["actor"])]
		kinds[key] = int(kinds.get(key, 0)) + 1
		damage[int(entry["actor"])] += int(entry.get("damage", 0))
	print("PAREJAS segunda mitad: %s dano=%s" % [kinds, damage])
	for side in 2:
		var mech: BattleMech = battle.engine.mechs[side]
		print(
			(
				"PAREJAS lado %d: %s vida %d/%d pos %d"
				% [side, mech.build.torso.id, mech.health, mech.max_health, mech.position]
			)
		)
	print(
		(
			"PAREJAS relevos=%d al caer=%d gana=%s turnos=%d"
			% [relays, falls, battle.engine.winner, battle.engine.turn_number]
		)
	)
	get_tree().quit(0)
