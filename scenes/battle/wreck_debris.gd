class_name WreckDebris
extends Node2D
## Lo que salta de un robot destruido (OBS-052, segundo bloque, el KO): planchas
## de blindaje con una franja del color del robot, tuercas y algun cable, que
## salen despedidas, giran, caen, rebotan en el suelo y se quedan; y una
## columna de humo con brasas que sube de los restos. Contorno de tinta, como
## todo el combate. En coordenadas del mundo (el suelo esta en y = 0); se
## borra solo.

const INK := Color("1c1a24")
const STEEL := Color("8d96a8")
const STEEL_DARK := Color("3f4757")
const SMOKE := Color(0.32, 0.31, 0.34)
const EMBER := Color("ff9a3c")
const GRAVITY := 900.0
const BOUNCE := 0.38
## Lo que dura: los restos se quedan y al final se apagan.
const LIFE := 3.2
const FADE := 0.8

## Color del robot (su pintura): una franja en cada plancha.
var accent := Color.WHITE
## Donde esta el suelo, en y del mundo.
var floor_y := 0.0

var _time := 0.0
var _pieces: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []


## Lanza los restos de un robot cuyo cuerpo ocupa `body` (en el mundo).
static func spawn(layer: Node, body: Rect2, p_accent: Color, p_floor: float, salt: int) -> void:
	var debris := WreckDebris.new()
	debris.accent = p_accent
	debris.floor_y = p_floor
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for i in 11:
		var from := body.position + Vector2(rng.randf(), rng.randf_range(0.15, 0.75)) * body.size
		var out := signf(from.x - body.get_center().x)
		var size := rng.randf_range(9.0, 22.0)
		var kind := "plate"
		if i % 5 == 3:
			kind = "nut"
		elif i % 5 == 4:
			kind = "cable"
		(
			debris
			. _pieces
			. append(
				{
					"at": from,
					"velocity":
					Vector2(out * rng.randf_range(90.0, 330.0), -rng.randf_range(260.0, 560.0)),
					"angle": rng.randf_range(0.0, TAU),
					"spin": rng.randf_range(-11.0, 11.0),
					"size": size,
					"kind": kind,
					"shape": _plate_shape(size, rng),
					"grounded": false,
				}
			)
		)
	for i in 9:
		var at := body.get_center() + Vector2(rng.randf_range(-0.3, 0.3) * body.size.x, 0.0)
		at.y = body.end.y - body.size.y * rng.randf_range(0.2, 0.5)
		(
			debris
			. _puffs
			. append(
				{
					"at": at,
					"start": 0.15 + i * 0.22,
					"rise": rng.randf_range(90.0, 160.0),
					"size": rng.randf_range(16.0, 30.0),
					"drift": rng.randf_range(-20.0, 20.0),
				}
			)
		)
	layer.add_child(debris)


static func _plate_shape(size: float, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 5:
		var angle := TAU * i / 5.0 + rng.randf_range(-0.3, 0.3)
		out.append(Vector2.from_angle(angle) * size * rng.randf_range(0.6, 1.0))
	return out


func _process(delta: float) -> void:
	_time += delta
	if _time >= LIFE:
		queue_free()
		return
	for piece in _pieces:
		if piece["grounded"]:
			continue
		var velocity: Vector2 = piece["velocity"]
		velocity.y += GRAVITY * delta
		var at: Vector2 = piece["at"] + velocity * delta
		piece["angle"] = float(piece["angle"]) + float(piece["spin"]) * delta
		var bottom := floor_y - float(piece["size"]) * 0.35
		if at.y > bottom and velocity.y > 0.0:
			at.y = bottom
			velocity = Vector2(velocity.x * 0.6, -velocity.y * BOUNCE)
			piece["spin"] = float(piece["spin"]) * 0.5
			if absf(velocity.y) < 70.0:
				piece["grounded"] = true
				velocity = Vector2.ZERO
		piece["at"] = at
		piece["velocity"] = velocity
	queue_redraw()


func _draw() -> void:
	var fade := clampf((LIFE - _time) / FADE, 0.0, 1.0)
	_draw_smoke(fade)
	for piece in _pieces:
		var at: Vector2 = piece["at"]
		var angle: float = piece["angle"]
		var size: float = piece["size"]
		match str(piece["kind"]):
			"nut":
				var outer := _turned(_ngon(size * 0.45 + 2.0, 6), at, angle)
				draw_colored_polygon(outer, Color(INK, fade))
				draw_colored_polygon(_turned(_ngon(size * 0.45, 6), at, angle), Color(STEEL, fade))
				draw_circle(at, size * 0.16, Color(INK, fade))
			"cable":
				var dir := Vector2.from_angle(angle) * size
				var mid := at + dir.orthogonal() * 0.35
				var line := PackedVector2Array([at - dir, mid, at + dir])
				draw_polyline(line, Color(INK, fade), 5.0, true)
				draw_polyline(line, Color(accent.darkened(0.2), fade), 2.5, true)
			_:
				var shape: PackedVector2Array = piece["shape"]
				var outline := _turned(shape, at, angle, 1.25)
				draw_colored_polygon(outline, Color(INK, fade))
				var plate := _turned(shape, at, angle)
				draw_colored_polygon(plate, Color(STEEL_DARK.lerp(STEEL, 0.55), fade))
				# La franja de pintura y el brillo del canto.
				draw_line(plate[0], plate[2], Color(accent, fade), maxf(2.0, size * 0.22), true)
				draw_line(plate[3], plate[4], Color(1, 1, 1, 0.55 * fade), 1.2, true)


## La columna de humo que sube de los restos, con brasas.
func _draw_smoke(fade: float) -> void:
	for puff in _puffs:
		var t := (_time - float(puff["start"])) / 1.6
		if t < 0.0 or t > 1.0:
			continue
		var at: Vector2 = puff["at"] + Vector2(float(puff["drift"]) * t, -float(puff["rise"]) * t)
		var r: float = puff["size"] * (0.6 + 0.9 * t)
		draw_circle(at, r + 2.5, Color(INK, 0.35 * (1.0 - t) * fade))
		draw_circle(at, r, Color(SMOKE.lightened(0.25 * t), 0.75 * (1.0 - t) * fade))
		if int(_time * 12.0 + float(puff["start"]) * 10.0) % 3 != 0:
			draw_circle(at + Vector2(r * 0.3, r * 0.2), 2.2, Color(EMBER, (1.0 - t) * fade))


func _ngon(radius: float, sides: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		out.append(Vector2.from_angle(TAU * i / sides) * radius)
	return out


func _turned(
	shape: PackedVector2Array, at: Vector2, angle: float, grow: float = 1.0
) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in shape:
		out.append(at + (p * grow).rotated(angle))
	return out
