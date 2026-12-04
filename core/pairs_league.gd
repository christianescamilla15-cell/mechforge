class_name PairsLeague
extends RefCounted
## El combate por parejas (OBS-059, decidido por el usuario: los 2 contra 2
## por relevos, TeamBench). Tus dos robots contra dos rivales de la racha de
## la arena en el paso de las parejas que llevas ganadas seguidas, hasta
## max_step. Ganar paga lo de ganar en la arena por gold_mult (mas
## gold_growth por cada pareja ganada seguida) y la experiencia igual con
## xp_mult y xp_growth; perder vuelve a 0 y el record queda. Datos en
## data/campaign.json, "pairs".

var gold_mult := 1.0
var gold_growth := 0.0
var xp_mult := 1.0
var xp_growth := 0.0
var max_step := 0


static func from_dict(data: Variant) -> PairsLeague:
	var out := PairsLeague.new()
	if not data is Dictionary:
		return out
	out.gold_mult = maxf(0.0, float(data.get("gold_mult", 1.0)))
	out.gold_growth = maxf(0.0, float(data.get("gold_growth", 0.0)))
	out.xp_mult = maxf(0.0, float(data.get("xp_mult", 1.0)))
	out.xp_growth = maxf(0.0, float(data.get("xp_growth", 0.0)))
	out.max_step = maxi(0, int(data.get("max_step", 0)))
	return out


## Uno de los dos rivales (`robot`, 0 o 1): el de la racha en el paso de las
## parejas ganadas seguidas (`streak`), hasta max_step. Lleva "pairs" (las
## ganadas) para el monitor.
func fight(
	campaign: Campaign,
	zone: int,
	library: BuildLibrary,
	seed_value: int,
	rules: RulesConfig,
	power: float,
	loadout: Dictionary,
	streak: int,
	robot: int
) -> Dictionary:
	var step := mini(streak, max_step)
	var out := campaign.arena_streak_fight(
		zone, library, seed_value, rules, power, loadout, step, robot
	)
	out["pairs"] = streak
	return out


## Lo que se multiplica lo que paga ganar una pareja tras `streak` ganadas
## seguidas: celdas ("gold") y experiencia ("xp").
func boost(streak: int) -> Dictionary:
	return {
		"gold": gold_mult * (1.0 + gold_growth * streak),
		"xp": xp_mult * (1.0 + xp_growth * streak),
	}


## Una pareja: ganar paga lo de ganar en la arena por boost y suma una a las
## seguidas; perder paga lo de perder y vuelve a 0. El record queda. Anade a
## `out`: "step" (las ganadas antes de esta), "won", "streak", "best" y
## "record".
func settle(
	profile: PlayerProfile,
	shop: ArenaShop,
	won: bool,
	mult: float,
	out: Dictionary,
	bonus: Dictionary = {}
) -> Dictionary:
	var streak := profile.pairs_streak
	out["step"] = streak
	out["won"] = won
	out["record"] = false
	if won:
		var gold_bonus := 1.0 + float(bonus.get("arena_gold", 0.0))
		var gold := float(boost(streak)["gold"])
		out["gold"] = profile.earn(shop, "arena_win", mult * gold * gold_bonus)
		profile.pairs_streak = streak + 1
		out["record"] = profile.pairs_streak > profile.pairs_best
		profile.pairs_best = maxi(profile.pairs_best, profile.pairs_streak)
	else:
		out["gold"] = profile.earn(shop, "arena_loss", mult)
		profile.pairs_streak = 0
	out["streak"] = profile.pairs_streak
	out["best"] = profile.pairs_best
	return out
