class_name BattleAction
extends RefCounted
## Una accion de combate. Es serializable para poder repetir combates.

## SHIELD, REPAIR y DARK_MATTER son habilidades del arbol (SkillTree).
## ULTIMATE es la andanada del medidor de definitiva (UltimateConfig, OBS-055).
## RELAY, el relevo del combate por parejas (TeamBench, OBS-059).
enum Type {
	WALK, STOMP, WEAPON, COOL, CHARGE, TELEPORT, HOOK, SHIELD, REPAIR, DARK_MATTER, ULTIMATE, RELAY
}

var type: Type
## Hueco del arma para WEAPON ("side0", "side1", "top0"...).
var slot: String = ""
## Casilla destino para WALK y TELEPORT.
var position: int = -1


func _init(p_type: Type, p_slot: String = "", p_position: int = -1) -> void:
	type = p_type
	slot = p_slot
	position = p_position


static func walk(to: int) -> BattleAction:
	return BattleAction.new(Type.WALK, "", to)


static func stomp() -> BattleAction:
	return BattleAction.new(Type.STOMP)


static func weapon(slot_key: String) -> BattleAction:
	return BattleAction.new(Type.WEAPON, slot_key)


static func cool() -> BattleAction:
	return BattleAction.new(Type.COOL)


static func charge() -> BattleAction:
	return BattleAction.new(Type.CHARGE)


static func teleport(to: int) -> BattleAction:
	return BattleAction.new(Type.TELEPORT, "", to)


static func hook() -> BattleAction:
	return BattleAction.new(Type.HOOK)


## Relevo (combate por parejas): entra el robot que espera.
static func relay() -> BattleAction:
	return BattleAction.new(Type.RELAY)


## Escudo de energia: absorbe el siguiente golpe.
static func shield() -> BattleAction:
	return BattleAction.new(Type.SHIELD)


## Kit de reparacion: recupera parte de la vida.
static func repair() -> BattleAction:
	return BattleAction.new(Type.REPAIR)


## Materia oscura: el disparo del arma de pecho que casi aniquila.
static func dark_matter() -> BattleAction:
	return BattleAction.new(Type.DARK_MATTER, "chest")


## Definitiva: la andanada, con el medidor lleno.
static func ultimate() -> BattleAction:
	return BattleAction.new(Type.ULTIMATE)


func to_dict() -> Dictionary:
	return {"type": type, "slot": slot, "position": position}
