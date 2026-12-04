class_name RelayFx
extends RefCounted
## El relevo del combate por parejas en la pantalla (OBS-059, TeamBench). El
## que sale, si ha caido, revienta y se desploma; si no, se desvanece dejando
## su estela. El que entra aparece en su casilla con un destello y su
## nombre. Salio de BattleScreen para que no pasara de las 1000 lineas.


## Juega un evento "relay" de `screen` (con "side", "in", "out" y "ko").
static func play(screen: BattleScreen, entry: Dictionary, step: float) -> void:
	var side := int(entry["side"])
	var arena := screen._arena
	var view := arena.mechs[side]
	var tree := screen.get_tree()
	var trail := ShotFx.ammo_color(view.build.paint_of("torso")) if view.build else Color.WHITE
	if bool(entry.get("ko", false)):
		Sfx.play("destruido")
		arena.explode(view.hit_point(), step)
		await view.destroy(step * 1.4).finished
	else:
		Sfx.play("propulsor")
		Afterimage.leave(view, trail, step)
		var out := view.create_tween()
		out.tween_property(view, "modulate:a", 0.0, step * 0.35)
		await out.finished
	var coming := screen.engine.bench.mech_of(screen.engine, side, int(entry["in"]))
	if coming == null:
		return
	# Lo del que se fue (su escudo, su manto) no es del que entra.
	for child in view.get_children():
		if child is GuardField or child is PlasmaMantle:
			child.queue_free()
	view.setup(coming.build, view.facing)
	view.stand_up()
	view.modulate = Color(1, 1, 1, 0)
	Sfx.play("despliegue")
	var into := view.create_tween()
	into.tween_property(view, "modulate:a", 1.0, step * 0.35)
	view.hit(step * 0.6, trail.lightened(0.4))
	arena.flash(view.hit_point(), trail.lightened(0.3), 110.0, step * 0.5)
	var name := screen.reserve_name(side, int(entry["in"]))
	arena.float_text(
		int(entry["state"][side]["pos"]), Txt.t("relay_in", [name]), trail.lightened(0.4)
	)
	if side == screen.player:
		screen._hud.build_for(screen.engine.mechs[side], screen.engine.bench)
	await into.finished
	await tree.create_timer(step * 0.3).timeout
