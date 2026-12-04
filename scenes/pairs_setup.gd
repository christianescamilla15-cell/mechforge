class_name PairsSetup
extends RefCounted
## El combate por parejas en el hangar y al salir a pelear (OBS-059; reglas
## en TeamBench y PairsLeague). Salio aparte para no pasar MainScreen de las
## 1000 lineas.
## - Tu compañero: el primero de tus otros robots del garaje que pueda
##   pelear; si no tienes ninguno armado, te prestan un robot del Orden a tu
##   medida (el de la arena a tu poder) con tus mejoras (RivalGear.dress con
##   la parte entera de las tuyas).
## - Los rivales: dos de la racha en el paso de tus parejas ganadas seguidas
##   (PairsLeague.fight), cada uno con el equipo de su contrario.


## Tu compañero: {"items", "name", "loaned"} y, si es prestado, "enemy",
## "tier" y "level" (de que robot de la biblioteca y a que clase).
static func partner(main: MainScreen) -> Dictionary:
	var profile := main._profile
	for i in profile.mechs.size():
		if i == profile.active:
			continue
		var robot: Dictionary = profile.mechs[i]
		var items: Dictionary = robot.get("build", {})
		if items.is_empty() or not main._robot_build(items).validate(main._rules).is_empty():
			continue
		return {"items": items, "name": str(robot.get("name", "")), "loaned": false}
	var zone := mini(profile.zone, main._campaign.zone_count() - 1)
	var power := Campaign.mean_power(main._rules, profile, main._player_items())
	var gear := Campaign.loadout_of(main._player_build())
	var lent := main._campaign.arena_fight(
		zone, main._library, profile.wins, main._rules, power, gear
	)
	var name := Txt.t("pairs_loaned_name", [main._library.display_name(str(lent["enemy"]))])
	return {
		"loaned": true,
		"name": name,
		"enemy": str(lent["enemy"]),
		"tier": int(lent["tier"]),
		"level": int(lent["level"]),
		"loadout": lent.get("loadout", {}),
	}


## Los dos rivales de la pareja que toca: el primero con el equipo de tu
## robot y el segundo con el de tu compañero.
static func fights(main: MainScreen, mate: Dictionary) -> Array[Dictionary]:
	var profile := main._profile
	var zone := mini(profile.zone, main._campaign.zone_count() - 1)
	var power := Campaign.mean_power(main._rules, profile, main._player_items())
	var loadouts := [Campaign.loadout_of(main._player_build())]
	if bool(mate.get("loaned", false)):
		loadouts.append(loadouts[0])
	else:
		loadouts.append(Campaign.loadout_of(main._robot_build(mate["items"])))
	var out: Array[Dictionary] = []
	for i in 2:
		out.append(
			main._campaign.pairs.fight(
				main._campaign,
				zone,
				main._library,
				main._arena_seed + i,
				main._rules,
				power,
				loadouts[i],
				profile.pairs_streak,
				i
			)
		)
	return out


## Lo que ensena el monitor en la pestaña de parejas.
static func state(main: MainScreen) -> Dictionary:
	var mate := partner(main)
	return main._brief.pairs_state(main._profile, main._arena_seed, fights(main, mate), mate)


## Sale a pelear la pareja que toca.
static func launch(main: MainScreen) -> void:
	var mate := partner(main)
	var pair := fights(main, mate)
	var zone := mini(main._profile.zone, main._campaign.zone_count() - 1)
	var spec := main._spec_for("pairs", zone, pair[0])
	spec["field_seed"] = main._arena_seed
	spec["fight"] = pair[0]
	spec["fight2"] = pair[1]
	spec["partner"] = mate
	main._arena_seed = randi()
	main._start_battle(spec)


## Pone en el combate los que esperan de cada lado: tu compañero (tu robot
## del garaje con todo lo tuyo, o el prestado con tus mejoras) y el segundo
## rival con su kit.
static func dress_battle(main: MainScreen, spec: Dictionary, battle: BattleScreen) -> void:
	var mate: Dictionary = spec["partner"]
	var mine: MechBuild
	if bool(mate.get("loaned", false)):
		mine = main._library.make(
			mate["enemy"],
			main._catalog,
			main._rules,
			mate["tier"] as ItemDef.Tier,
			int(mate["level"]),
			main._chassis,
			{},
			mate.get("loadout", {})
		)
		var armory := main._campaign.enemy_armory(spec["zone"])
		main._rival_gear.dress(mine, main._rival_gear.kit(main._profile, 1.0, armory))
		mine.pilot = main._pilots.callsign(int(spec["seed"]) + 31)
	else:
		mine = BattleSetup.player(main, spec, mate["items"], true, false)
	var fight: Dictionary = spec["fight2"]
	var second := BattleSetup.rival(
		main,
		spec,
		str(fight["enemy"]),
		int(fight["tier"]) as ItemDef.Tier,
		int(fight["level"]),
		fight.get("loadout", {}),
		fight,
		int(spec["field_seed"]) + 1
	)
	battle.reserves = [mine, second["build"]]
	var outfit: Dictionary = second["outfit"]
	var pilot: Dictionary = outfit.get("pilot", {})
	var rival_name := main._library.display_name(str(fight["enemy"]))
	if pilot.has("name"):
		rival_name = "%s · %s" % [MissionBrief.called(pilot), rival_name]
	battle.reserve_names = [str(mate["name"]), rival_name]
