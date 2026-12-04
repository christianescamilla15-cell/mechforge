class_name ElementBurst
extends Node2D
## El golpe segun su elemento (OBS-052, segundo bloque; investigacion en
## docs/reference/efectos-combate.md, punto 6). El impacto de cada disparo
## (ShotFx) sale del arma; este sale de lo que recibe el golpe:
## - el fisico arranca esquirlas de blindaje y alguna tuerca, que caen y
##   giran, y abolla la chapa (una media luna blanca hacia quien pega);
## - el calor suelta brasas que suben parpadeando, un resplandor y una
##   calima que ondula lo que hay detras (heat_haze.gdshader);
## - la energia, rayos dentados que saltan del golpe y se redibujan a saltos,
##   con un destello azul.
## Todo a cuadros, como un dibujo animado, con contorno de tinta, y mas grande
## cuanto mas fuerte el golpe. Cuelga de la capa de efectos de la arena, en
## coordenadas del mundo, y se borra solo al acabar.

const FPS := 24.0
const BOLT_FPS := 15.0
const INK := Color("1c1a24")
const STEEL := Color("9aa3b5")
const STEEL_DARK := Color("4a5263")
const EMBER := Color("ff8a2a")
const EMBER_CORE := Color("fff0b0")
const BOLT_CORE := Color("f4fbff")
const GRAVITY := 620.0
const HAZE := preload("res://scenes/battle/heat_haze.gdshader")
## Lo que dura cada uno, en segundos a velocidad 1.
const LIFE: Array[float] = [0.75, 0.95, 0.5]

static var _white: ImageTexture

## ItemDef.Element del golpe.
var element: int = ItemDef.Element.PHYSICAL
## Fuerza del golpe: 0.6 (ligero) a 1.6 (el de la materia oscura).
var strength := 1.0
## Hacia donde salen despedidas las esquirlas: +1 a la derecha, -1 a la
## izquierda (lejos de quien pega).
var away := 1.0
## Color del golpe (el del elemento o su pintura).
var color := Color.WHITE
## Velocidad del combate: a mas velocidad, dura menos.
var speed := 1.0

var _time := 0.0
var _life := 0.75
var _bits: Array[Dictionary] = []
var _haze: Node2D
var _haze_material: ShaderMaterial
var _salt := 0


## Lanza un golpe de `element` en `at`, colgado de `layer`.
static func spawn(
	layer: Node,
	at: Vector2,
	p_element: int,
	p_strength: float,
	p_away: float,
	p_color: Color,
	p_speed: float = 1.0
) -> ElementBurst:
	var burst := ElementBurst.new()
	burst.position = at
	burst.element = p_element
	burst.strength = p_strength
	burst.away = signf(p_away) if p_away != 0.0 else 1.0
	burst.color = p_color
	burst.speed = maxf(p_speed, 0.5)
	layer.add_child(burst)
	return burst


func _ready() -> void:
	_salt = absi(hash([position, element, Time.get_ticks_usec()]))
	var kind := clampi(element, 0, 2)
	_life = LIFE[kind] * clampf(0.8 + 0.25 * strength, 0.8, 1.3) / speed
	var rng := RandomNumberGenerator.new()
	rng.seed = _salt
	match kind:
		ItemDef.Element.HEAT:
			_make_embers(rng)
			_make_haze()
		ItemDef.Element.ENERGY:
			pass
		_:
			_make_shards(rng)


func _process(delta: float) -> void:
	_time += delta
	if _time >= _life:
		queue_free()
		return
	if _haze_material != null:
		var t := _time / _life
		_haze_material.set_shader_parameter("strength", (1.0 - t) * clampf(strength, 0.0, 1.0))
		_haze_material.set_shader_parameter("phase", _time * 9.0)
	queue_redraw()


func _draw() -> void:
	var frames := maxf(_life * FPS, 1.0)
	var t := floorf(_time / _life * frames) / frames
	match clampi(element, 0, 2):
		ItemDef.Element.HEAT:
			_draw_heat(t)
		ItemDef.Element.ENERGY:
			_draw_energy(t)
		_:
			_draw_physical(t)


# --- Fisico -------------------------------------------------------------------------


func _make_shards(rng: RandomNumberGenerator) -> void:
	var count := int(7.0 + 8.0 * strength)
	for i in count:
		var angle := rng.randf_range(-1.25, 0.55)
		var push := rng.randf_range(180.0, 400.0) * strength
		var velocity := Vector2(cos(angle) * away, sin(angle)) * push
		(
			_bits
			. append(
				{
					"velocity": velocity,
					"spin": rng.randf_range(-14.0, 14.0),
					"size": rng.randf_range(10.0, 22.0) * (0.7 + 0.3 * strength),
					"nut": i < 2,
					"shade": rng.randf(),
				}
			)
		)


func _draw_physical(t: float) -> void:
	var seconds := t * _life
	# La abolladura: una media luna blanca hacia quien pega, que se cierra.
	if t < 0.3:
		var r := 44.0 * strength * (0.6 + t)
		var fade := 1.0 - t / 0.3
		var start := PI * 0.5 if away > 0.0 else -PI * 0.5
		draw_arc(Vector2.ZERO, r, start, start + PI, 14, Color(INK, 0.7 * fade), 11.0, true)
		draw_arc(Vector2.ZERO, r, start, start + PI, 14, Color(1, 1, 1, fade), 6.5, true)
		draw_circle(Vector2.ZERO, r * 0.45 * fade, Color(1, 1, 1, 0.8 * fade))
	var fade_out := clampf((1.0 - t) / 0.35, 0.0, 1.0)
	for bit in _bits:
		var at: Vector2 = (
			bit["velocity"] * seconds + Vector2(0.0, 0.5 * GRAVITY * seconds * seconds)
		)
		var angle: float = bit["spin"] * seconds
		var size: float = bit["size"]
		if bit["nut"]:
			var hexagon := _polygon(at, size * 0.6, 6, angle)
			draw_colored_polygon(_polygon(at, size * 0.6 + 2.0, 6, angle), Color(INK, fade_out))
			draw_colored_polygon(hexagon, Color(STEEL.darkened(0.1), fade_out))
			draw_circle(at, size * 0.22, Color(INK, fade_out))
			continue
		var shard := PackedVector2Array(
			[
				at + Vector2(size, 0.0).rotated(angle),
				at + Vector2(-size * 0.6, size * 0.55).rotated(angle),
				at + Vector2(-size * 0.4, -size * 0.6).rotated(angle),
			]
		)
		var outline := PackedVector2Array()
		for p in shard:
			outline.append(at + (p - at) * 1.35)
		draw_colored_polygon(outline, Color(INK, fade_out))
		var tone := STEEL_DARK.lerp(STEEL, float(bit["shade"]))
		draw_colored_polygon(shard, Color(tone, fade_out))
		draw_line(shard[0], shard[2], Color(1, 1, 1, 0.7 * fade_out), 1.2, true)
		# Un canto con el color del robot, como pintura que salta.
		draw_line(shard[1], shard[2], Color(color, 0.8 * fade_out), 1.5, true)


# --- Calor --------------------------------------------------------------------------


func _make_embers(rng: RandomNumberGenerator) -> void:
	var count := int(14.0 + 14.0 * strength)
	for i in count:
		(
			_bits
			. append(
				{
					"at":
					Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-30.0, 30.0)) * strength,
					"rise": rng.randf_range(110.0, 240.0) * strength,
					"drift": rng.randf_range(-40.0, 40.0) + 30.0 * away,
					"sway": rng.randf_range(0.0, TAU),
					"size": rng.randf_range(4.0, 8.5) * (0.8 + 0.3 * strength),
					"flicker": rng.randi(),
				}
			)
		)


func _make_haze() -> void:
	if _white == null:
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(image)
	_haze_material = ShaderMaterial.new()
	_haze_material.shader = HAZE
	_haze = Node2D.new()
	_haze.material = _haze_material
	_haze.show_behind_parent = true
	var radius := 115.0 * strength
	_haze.draw.connect(
		func() -> void:
			_haze.draw_texture_rect(
				_white,
				Rect2(Vector2(-radius, -radius * 1.3), Vector2(radius, radius * 1.3) * 2.0),
				false
			)
	)
	add_child(_haze)


func _draw_heat(t: float) -> void:
	# El resplandor del golpe, que se apaga deprisa.
	if t < 0.45:
		var fade := 1.0 - t / 0.45
		for i in 3:
			var r := (30.0 + 26.0 * i) * strength * (0.8 + t)
			draw_circle(Vector2.ZERO, r, Color(EMBER.lerp(color, 0.3), (0.36 - 0.1 * i) * fade))
		draw_circle(Vector2.ZERO, 20.0 * strength * fade, Color(EMBER_CORE, 0.9 * fade))
	var seconds := t * _life
	var frame := int(_time * 12.0)
	for bit in _bits:
		# Parpadean a 12 cuadros: unos se apagan un cuadro de cada pocos.
		if (int(bit["flicker"]) + frame) % 5 == 0:
			continue
		var at: Vector2 = bit["at"]
		at += Vector2(float(bit["drift"]) * seconds, -float(bit["rise"]) * seconds)
		at.x += sin(float(bit["sway"]) + seconds * 9.0) * 6.0
		var life := 1.0 - t
		var size: float = bit["size"] * (0.4 + 0.6 * life)
		var tone := EMBER_CORE.lerp(EMBER, clampf(t * 1.6, 0.0, 1.0)).lerp(Color("8a1e0e"), t * t)
		draw_circle(at, size + 1.5, Color(INK, 0.55 * life))
		draw_circle(at, size, Color(tone, life))


# --- Energia -------------------------------------------------------------------------


func _draw_energy(t: float) -> void:
	if t < 0.2:
		var fade := 1.0 - t / 0.2
		draw_circle(
			Vector2.ZERO, 34.0 * strength * (0.7 + t), Color(color.lightened(0.5), 0.45 * fade)
		)
		draw_circle(Vector2.ZERO, 14.0 * strength, Color(BOLT_CORE, fade))
	var frame := int(_time * BOLT_FPS)
	# Al final parpadean: un cuadro si y otro no, como los rayos de antes.
	if t > 0.55 and frame % 2 == 1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_salt, frame])
	var count := int(3.0 + 2.5 * strength)
	var fade_out := clampf((1.0 - t) / 0.4, 0.0, 1.0)
	for i in count:
		var angle := TAU * (i + rng.randf() * 0.6) / count
		var length := rng.randf_range(45.0, 115.0) * strength * (0.6 + 0.6 * t)
		var bolt := _bolt(Vector2.ZERO, Vector2.from_angle(angle) * length, rng, 7)
		_draw_bolt(bolt, fade_out, 1.0)
		# Una rama corta desde el medio.
		var fork := bolt[3]
		var branch_end := (
			fork + Vector2.from_angle(angle + rng.randf_range(-0.9, 0.9)) * length * 0.4
		)
		_draw_bolt(_bolt(fork, branch_end, rng, 4), fade_out, 0.6)


func _bolt(
	from: Vector2, to: Vector2, rng: RandomNumberGenerator, points: int
) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var side := (to - from).orthogonal().normalized()
	for i in range(1, points):
		var k := float(i) / points
		var jitter := rng.randf_range(-1.0, 1.0) * (to - from).length() * 0.14
		out.append(from.lerp(to, k) + side * jitter)
	out.append(to)
	return out


func _draw_bolt(bolt: PackedVector2Array, fade: float, width: float) -> void:
	draw_polyline(bolt, Color(INK, 0.7 * fade), 6.0 * width, true)
	draw_polyline(bolt, Color(color.lightened(0.2), fade), 3.6 * width, true)
	draw_polyline(bolt, Color(BOLT_CORE, fade), 1.4 * width, true)


func _polygon(center: Vector2, radius: float, sides: int, angle: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		out.append(center + Vector2.from_angle(angle + TAU * i / sides) * radius)
	return out
