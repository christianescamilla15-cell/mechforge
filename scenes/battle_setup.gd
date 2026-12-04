class_name BattleSetup
extends RefCounted
## Arma los robots de un combate (salio de MainScreen._start_battle para que
## el combate por parejas, OBS-059, arme dos de cada lado sin repetirlo): el
## del jugador con todo lo suyo y el rival con su armeria, su entrenamiento,
## su kit y su piloto.


## Un robot del jugador con las piezas `items` (formato de builds.json):
## con recompensa (`rewarded`), sus clases y niveles, su armeria, sus
## prototipos, sus armas de arena, sus aspectos y su arbol; en el combate
## libre, a la clase del combate. Siempre, sus habilidades, las de su tipo y
## su piloto. Pone en `spec` "enemy_extra" y "enemy_edge" a 0 (el rival lleva
## su kit, OBS-057).
static func player(
	main: MainScreen, spec: Dictionary, items: Dictionary, rewarded: bool, boss: bool
) -> MechBuild:
	var profile := main._profile
	var build: MechBuild
	if rewarded:
		build = main._catalog.make_build(items, main._rules, ItemDef.Tier.COMMON, 0, profile.parts)
		main._progression.apply_locks(build, main._player_level())
	else:
		var tier: ItemDef.Tier = spec["player_tier"]
		build = main._catalog.make_build(items, main._rules, tier, spec["player_level"])
		# Y su nucleo ampliado, que es parte del robot: sin el, el arma de
		# pecho lo sobrecargaria.
		build.upgrades = ArenaUpgrades.new()
		build.upgrades.core = main._shop.upgrades_for(profile.shop_levels).core
	# Tambien en el combate libre el mech lleva las habilidades del jugador y
	# lo que da su tipo de robot.
	build.skills = main._skills.effects_for(profile.skills)
	main._styles.add_effects(profile.style, build.skills)
	# Las mejoras de la armeria y los prototipos del especialista solo cuentan
	# para el mech del jugador.
	if rewarded:
		build.upgrades = main._shop.upgrades_for(profile.shop_levels)
		main._prototypes.apply(build, profile)
		main._gear.apply_build(build, profile, main._tree.effects_for(profile.tree))
		main._aspects.apply_build(build, profile.aspects)
		var titan := boss or int(spec.get("streak", -1)) >= MainScreen.TITAN_STEP
		main._apply_tree(build, titan)
		# El rival lleva su kit (OBS-057), no un plus: ni el de antes ni A6.
		spec["enemy_extra"] = 0.0
		if spec.has("fight"):
			spec["enemy_edge"] = 0.0
		# Las mejoras de campo que eligio en la oleada (OBS-057).
		if spec["mode"] == "exterminio":
			main._field.apply(build, profile.exterminio_field)
		elif spec["mode"] == "arena":
			main._field.apply(build, profile.arena_field)
	# El piloto (OBS-024): lo que dan sus habilidades y su nombre.
	build.skills.add(main._pilots.effects(PilotBook.levels(profile)))
	build.pilot = main._pilots.name_of(profile)
	return build


## Un rival: `enemy` de la biblioteca a su clase y nivel, con su equipo
## (`loadout`, el del jugador en la arena); en la campana y la arena, la
## armeria del Orden y su entrenamiento, su cuerpo y sus habilidades; con
## `fight` (racha, Exterminio, parejas), su kit, sus mejoras de campo y su
## piloto (RivalGear.outfit, con `field_seed`). {"build", "outfit"}.
static func rival(
	main: MainScreen,
	spec: Dictionary,
	enemy: String,
	tier: ItemDef.Tier,
	level: int,
	loadout: Dictionary,
	fight: Dictionary,
	field_seed: int
) -> Dictionary:
	var build := main._library.make(
		enemy, main._catalog, main._rules, tier, level, main._chassis, {}, loadout
	)
	# En la campana y la arena los rivales llevan la armeria del Orden.
	if spec.has("zone"):
		var edge := float(spec.get("enemy_edge", 0.0))
		var extra := float(spec.get("enemy_extra", 0.0))
		build.upgrades = main._campaign.fight_upgrades(spec["zone"], main._shop, edge, extra)
	# Los jefes del Orden llevan su entrenamiento (GDD 9.3).
	build.skills = main._skills.effects_for(main._skills.spread(int(spec.get("enemy_skills", 0))))
	# Su cuerpo propio, si su combate se lo da (OBS-011).
	build.body = str(spec.get("enemy_body", ""))
	# Y los rivales normales, sus habilidades (el escudo, la reparacion).
	build.skills.add(spec.get("enemy_kits", {}))
	# El de la racha y el Exterminio, su kit y sus mejoras de campo (OBS-057).
	var outfit := {}
	if not fight.is_empty():
		var armory := main._campaign.enemy_armory(spec["zone"])
		outfit = main._rival_gear.outfit(
			build, fight, main._profile, armory, main._field, field_seed
		)
	var pilot: Dictionary = outfit.get("pilot", {})
	build.pilot = str(pilot.get("name", main._pilots.callsign(int(spec["seed"]) + field_seed)))
	return {"build": build, "outfit": outfit}
