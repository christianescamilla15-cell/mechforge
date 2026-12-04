class_name GuardField
extends Node2D
## El escudo que se compra (OBS-022, del usuario: "te da una proteccion muy
## casi completa al primer ataque"): mientras aguanta, una pared curva de
## celdas hexagonales de luz delante del robot, del color de su escudo, con
## un brillo que la recorre. Cada golpe que para la hace destellar y la
## apaga un poco (lo que le queda); el que la gasta la raja y la hace
## estallar en esquirlas. Cuelga del MechView, con sus pies en el origen y
## mirando hacia +x (el MechView ya se voltea al mirar al otro lado); solo
## dibuja.

const POINTS := 24
const ROWS := 7
const BURST_SECONDS := 0.75
const SHARDS := 18
const FLASH_SECONDS := 0.4

## Lo que le queda, de 0 (roto o sin escudo) a 1.
var share := 0.0:
	set(value):
		share = clampf(value, 0.0, 1.0)
		queue_redraw()
## Alto del cuerpo que cubre, en unidades del robot.
var height := 220.0:
	set(value):
		height = maxf(value, 40.0)
		queue_redraw()
## El color del escudo (el de su elemento o su pintura).
var color := Color("7fe8ff")

var _time := 0.0
var _burst := 0.0
var _flash := 0.0
var _shards: Array[Dictionary] = []


func _process(delta: float) -> void:
	_time += delta
	if share > 0.0 or _burst > 0.0:
		queue_redraw()


## Para un golpe y aguanta: un destello que se apaga.
func flash() -> void:
	var tween := create_tween()
	tween.tween_property(self, "_flash", 0.0, FLASH_SECONDS).from(1.0)


## Se rompe con el golpe: un destello, grietas y esquirlas que salen
## despedidas y se apagan.
func burst() -> void:
	share = 0.0
	_shards.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["escudo", height])
	for i in SHARDS:
		var t := rng.randf()
		var at := _front(t)
		var out := Vector2(rng.randf_range(0.3, 1.0), rng.randf_range(-0.8, 0.5))
		(
			_shards
			. append(
				{
					"at": at,
					"velocity": out.normalized() * height * rng.randf_range(0.5, 1.2),
					"spin": rng.randf_range(-6.0, 6.0),
					"size": height * rng.randf_range(0.025, 0.05),
				}
			)
		)
	var tween := create_tween()
	tween.tween_property(self, "_burst", 0.0, BURST_SECONDS).from(1.0)


## Un punto de la pared, de arriba (t = 0) abajo (t = 1): curva hacia delante
## en medio, como una lente.
func _front(t: float, depth: float = 0.0) -> Vector2:
	var y := -height * lerpf(0.98, 0.04, t)
	var bulge := sin(t * PI) * height * 0.12
	return Vector2(height * 0.5 + bulge + depth, y)


func _draw() -> void:
	if share > 0.0:
		_draw_wall(0.35 + 0.65 * share + 0.8 * _flash)
	if _burst > 0.0:
		_draw_break()


func _draw_wall(strength: float) -> void:
	# El cuerpo de la pared: una franja tenue entre dos curvas.
	var band := PackedVector2Array()
	var back := PackedVector2Array()
	for i in POINTS + 1:
		var t := float(i) / POINTS
		band.append(_front(t, height * 0.03))
		back.append(_front(t, -height * 0.1))
	var body := band.duplicate()
	for i in range(back.size() - 1, -1, -1):
		body.append(back[i])
	var pulse := 0.5 + 0.5 * sin(_time * 2.6)
	draw_colored_polygon(body, Color(color, (0.1 + 0.06 * pulse) * strength))
	# Un nucleo mas claro pegado al borde de delante: la pared tiene grosor.
	var core := band.duplicate()
	for i in range(band.size() - 1, -1, -1):
		core.append(_front(float(i) / POINTS, -height * 0.015))
	draw_colored_polygon(core, Color(color.lightened(0.3), 0.12 * strength))
	# Las celdas: hexagonos en filas que siguen la curva.
	var cell := height * 0.07
	for row in ROWS:
		var t := (row + 0.5) / ROWS
		var center := _front(t, -height * 0.01)
		var shimmer := 0.5 + 0.5 * sin(_time * 3.0 - t * 6.0)
		var alpha := (0.22 + 0.35 * shimmer) * strength
		_hexagon(center, cell, Color(color.lightened(0.2), alpha))
		_hexagon(center + Vector2(-cell * 0.9, cell * 0.52), cell * 0.8, Color(color, alpha * 0.6))
	# El borde de delante, brillante, y la veta de luz que lo recorre.
	draw_polyline(band, Color(color.lightened(0.45), (0.6 + 0.3 * pulse) * strength), 2.6, true)
	draw_polyline(back, Color(color, 0.25 * strength), 1.0, true)
	var sweep := fposmod(_time * 0.7, 1.0)
	var streak := PackedVector2Array()
	for i in 6:
		streak.append(_front(clampf(sweep + i * 0.025, 0.0, 1.0), height * 0.02))
	draw_polyline(streak, Color(1, 1, 1, 0.55 * strength), 3.0, true)


func _hexagon(center: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 7:
		var angle := TAU * i / 6.0 + PI / 6.0
		points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_polyline(points, tint, 1.2, true)


## La rotura: la pared se apaga rajada y las esquirlas salen despedidas.
func _draw_break() -> void:
	var gone := 1.0 - _burst
	if _burst > 0.6:
		_draw_wall((_burst - 0.6) / 0.4)
		# Grietas que salen del centro del golpe.
		var hit := _front(0.45)
		for i in 7:
			var angle := TAU * i / 7.0 + 0.4
			var reach := height * (0.12 + 0.05 * (i % 3)) * (1.0 - _burst) * 2.5
			var bend := hit + Vector2(cos(angle), sin(angle)) * reach * 0.55
			var end := bend + Vector2(cos(angle + 0.4), sin(angle + 0.4)) * reach * 0.45
			draw_polyline(PackedVector2Array([hit, bend, end]), Color(1, 1, 1, _burst), 2.0, true)
		draw_circle(hit, height * 0.08 * (1.0 + gone), Color(color.lightened(0.6), _burst * 0.7))
	for shard in _shards:
		var at: Vector2 = shard["at"] + shard["velocity"] * gone
		at.y += height * 0.6 * gone * gone
		var angle: float = shard["spin"] * gone
		var r: float = shard["size"]
		var points := PackedVector2Array()
		for k in 3:
			var a := angle + TAU * k / 3.0
			points.append(at + Vector2(cos(a), sin(a) * 0.6) * r)
		draw_colored_polygon(points, Color(color.lightened(0.3), _burst))


## La pared de un robot de la pantalla de combate (la crea la primera vez),
## del color de su escudo, con su vista (MechView) como padre; null si no
## lleva. Salio de BattleScreen.
static func of(screen: BattleScreen, index: int) -> GuardField:
	if int(screen._state[index].get("guard_max", 0)) <= 0:
		return null
	var view := screen._arena.mechs[index]
	var field := view.get_node_or_null("Escudo") as GuardField
	if field == null:
		field = GuardField.new()
		field.name = "Escudo"
		var build := view.build if view.build != null else screen.engine.mechs[index].build
		field.color = ShotFx.ammo_color(build.paint_of("shield"))
		view.add_child(field)
	field.height = view.body_height() / maxf(absf(view.scale.y), 0.01)
	return field


## El escudo para un golpe (el evento `entry` sobre el robot `target`): lo
## que paro, en su color, y la pared que tiembla; si se rompe, estalla.
static func on_hit(screen: BattleScreen, entry: Dictionary, target: int) -> void:
	Sfx.play("escudo")
	var field := of(screen, target)
	var tint := field.color if field != null else BattleScreen.COLOR_COOL
	var cell: int = screen._state[target]["pos"]
	screen._arena.float_text(cell, Txt.t("guard_hit", [int(entry["guard"])]), tint)
	if field == null:
		return
	if entry.get("guard_broken", false):
		field.burst()
	else:
		field.flash()
