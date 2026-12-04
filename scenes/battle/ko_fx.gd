class_name KoFx
extends RefCounted
## El KO completo (OBS-052, segundo bloque; investigacion en
## docs/reference/efectos-combate.md, punto 9). Tras la pausa larga del golpe
## final (HitJuice.STOP_KO), el robot vencido cae a camara lenta mientras le
## revientan explosiones por el cuerpo, una tras otra, cada una con sus
## esquirlas; a mitad saltan los restos (WreckDebris) y al final una
## explosion grande, la camara que se acerca y una columna de humo.

## Explosiones por el cuerpo antes de la grande, y el tiempo entre ellas (en
## pasos del combate).
const BLASTS := 6
const BLAST_STEP := 0.3
## Lo que tarda en caer: mas que antes (2 pasos), a camara lenta.
const FALL_STEPS := 3.6
## Cuanto se acerca la camara.
const ZOOM := 1.12
const BLAST_COLORS: Array[Color] = [
	Color("ffd27a"), Color("ff8a3d"), Color("fff3d6"), Color("ff5a3d")
]


## Juega el KO del robot `loser`; vuelve cuando ha caido.
static func play(arena: ArenaView, loser: int, step: float) -> void:
	var view := arena.mechs[loser]
	var tree := arena.get_tree()
	var body := arena.body_rect(loser)
	var accent := ShotFx.ammo_color(view.build.paint_of("torso")) if view.build else Color.WHITE
	var away := signf(view.position.x - arena.mechs[1 - loser].position.x)
	Sfx.play("destruido")
	arena.punch_zoom(ZOOM)
	var fall := view.destroy(step * FALL_STEPS)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["ko", loser, body.position])
	for i in BLASTS:
		var at := (
			body.position
			+ Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.1, 0.8)) * body.size
		)
		var color := BLAST_COLORS[i % BLAST_COLORS.size()]
		arena.flash(at, color, 55.0 + 10.0 * i, step * 0.45)
		arena.sparks(at, color, step * 0.5)
		ElementBurst.spawn(arena.fx_layer(), at, ItemDef.Element.PHYSICAL, 0.8, away, accent, 1.0)
		arena.shake(6.0 + 2.0 * i)
		Sfx.play("impacto_grave" if i % 2 == 0 else "impacto_medio")
		if i == BLASTS / 2:
			WreckDebris.spawn(arena.fx_layer(), body, accent, view.position.y, rng.randi())
		await tree.create_timer(step * BLAST_STEP).timeout
	arena.explode(body.get_center(), step * 2.0)
	ElementBurst.spawn(arena.fx_layer(), body.get_center(), ItemDef.Element.HEAT, 1.6, away, accent)
	Sfx.play("impacto_ultimo")
	if fall.is_valid() and fall.is_running():
		await fall.finished
