extends GutTest
## El combate por parejas en la campana (OBS-059, PairsLeague): los rivales,
## lo que paga y las parejas seguidas.

var _rules := RulesConfig.new()
var _campaign: Campaign
var _library: BuildLibrary
var _shop: ArenaShop


func before_all() -> void:
	_library = BuildLibrary.load_file("res://data/builds.json")
	_campaign = Campaign.load_file("res://data/campaign.json", _library)
	_shop = ArenaShop.load_file("res://data/arena_shop.json")


func test_los_datos() -> void:
	var pairs := _campaign.pairs
	assert_gt(pairs.gold_mult, 1.0, "paga mas que un combate de arena")
	assert_gt(pairs.gold_growth, 0.0)
	assert_gt(pairs.max_step, 0)
	assert_gt(
		float(pairs.boost(3)["gold"]), float(pairs.boost(0)["gold"]), "mas cuantas mas seguidas"
	)


## Los dos rivales: los de la racha en el paso de las seguidas, distintos.
func test_los_rivales() -> void:
	var a := _campaign.pairs.fight(_campaign, 9, _library, 41, _rules, 6.0, {}, 3, 0)
	var b := _campaign.pairs.fight(_campaign, 9, _library, 42, _rules, 6.0, {}, 3, 1)
	assert_eq(int(a["streak"]), 3)
	assert_eq(int(a["pairs"]), 3)
	assert_eq([int(a["robot"]), int(b["robot"])], [0, 1])
	var far := _campaign.pairs.fight(_campaign, 9, _library, 41, _rules, 6.0, {}, 99, 0)
	assert_eq(int(far["streak"]), _campaign.pairs.max_step, "hasta max_step")


## Ganar paga y suma una seguida (y record); perder vuelve a 0 y el record
## queda. Se guarda, y una partida nueva vuelve a 0 sin borrar el record.
func test_ganar_y_perder() -> void:
	var profile := PlayerProfile.new()
	var won := _campaign.finish_fight(profile, _shop, "pairs", true)
	assert_true(won["won"])
	assert_eq([profile.pairs_streak, profile.pairs_best], [1, 1])
	assert_true(won["record"])
	var single := roundi(_shop.reward("arena_win") * _campaign.reward_mult(0))
	assert_eq(int(won["gold"]), roundi(single * _campaign.pairs.gold_mult))
	_campaign.finish_fight(profile, _shop, "pairs", true)
	var lost := _campaign.finish_fight(profile, _shop, "pairs", false)
	assert_false(lost["won"])
	assert_eq(int(lost["step"]), 2)
	assert_eq([profile.pairs_streak, profile.pairs_best], [0, 2])
	assert_eq([profile.wins, profile.losses], [2, 1])
	profile.pairs_streak = 1
	var copy := PlayerProfile.from_dict(profile.to_dict())
	assert_eq([copy.pairs_streak, copy.pairs_best], [1, 2])
	copy.end_run()
	assert_eq([copy.pairs_streak, copy.pairs_best], [0, 2])
