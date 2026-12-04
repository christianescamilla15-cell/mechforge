class_name PilotSprite
extends RefCounted
## El piloto que va dentro del robot (OBS-024, del usuario: "dentro de los
## robots hay personas"; con el 20 % de vida o menos "se rompa la parte
## superior y se vea la persona... animada tipo Metal Slug"). Pixel art
## dibujado por codigo, de perfil como los robots, con dos fotogramas: con
## las manos en los mandos y agitando el brazo con la boca abierta. Sirve
## para la cabina rota en combate (MechWear) y para el retrato de la consola.
## El color del traje y de la piel salen de una semilla del piloto.

## Con menos vida que esta (parte de la maxima) se rompe la cabina.
const SHOWS_BELOW := 0.2
## Tamano de cada pixel en la cabina del robot: esta parte del ancho del
## torso, entre MIN_PIXEL y MAX_PIXEL.
const PIXEL_SHARE := 0.028
const MIN_PIXEL := 4.0
const MAX_PIXEL := 10.0
## Cuanto dura cada fotograma.
const FRAME_SECONDS := 0.28
## K contorno, H casco, h brillo del casco, V visor, v brillo del visor,
## S piel, W diente, O boca abierta, B traje, b sombra, R franja, G guante.
const IDLE: Array[String] = [
	"....KKKK....",
	"..KKHHHHK...",
	".KHHhHHHHK..",
	".KHHHHHVVVK.",
	".KHHHHVvVVK.",
	".KHHHHSSSK..",
	"..KKSSSWSK..",
	"...KSSSSK...",
	"..KBBRBBBK..",
	".KBBbRBBBKK.",
	".KBBbBBBGGGK",
	".KBBbBBBBKK.",
	".KBBBBBBBK..",
	".KKKKKKKKK..",
]
const WAVE: Array[String] = [
	"....KKKK..K.",
	"..KKHHHHKGK.",
	".KHHhHHHHKGK",
	".KHHHHHVVVKB",
	".KHHHHVvVVKB",
	".KHHHHSSSKB.",
	"..KKSSOSSKB.",
	"...KSSSSKB..",
	"..KBBRBBBB..",
	".KBBbRBBBK..",
	".KBBbBBBBK..",
	".KBBbBBBBK..",
	".KBBBBBBBK..",
	".KKKKKKKKK..",
]
const SUITS: Array[Color] = [
	Color("d9822b"), Color("6f8a3c"), Color("3d6fb6"), Color("b5413a"), Color("8a8f99")
]
const SKINS: Array[Color] = [Color("f1c7a3"), Color("d6a27c"), Color("a8714e"), Color("7a4c33")]
const OUTLINE := Color("10151c")
const VISOR := Color("4fd7ff")
const STRIPE := Color("ffd36b")
const GLOVE := Color("3a3f48")
const HOLE := Color(0.05, 0.06, 0.08, 0.95)
const GLASS := Color(0.78, 0.9, 0.98, 0.85)
const ALARM := Color(1.0, 0.2, 0.15)


## La cabina rota en lo alto del torso, con el piloto asomando y la alarma
## encendida. `torso`: el rectangulo del dibujo del torso (MechView).
static func draw_cockpit(canvas: CanvasItem, torso: Rect2, time: float, salt: int) -> void:
	if torso.size == Vector2.ZERO:
		return
	var pixel := roundf(clampf(torso.size.x * PIXEL_SHARE, MIN_PIXEL, MAX_PIXEL))
	var size := Vector2(IDLE[0].length(), IDLE.size()) * pixel
	var center := torso.position + torso.size * Vector2(0.55, 0.2)
	# El agujero, algo mas ancho que el piloto; la cabeza asoma por arriba.
	var radius := Vector2(size.x * 0.72, size.y * 0.42)
	var hole := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = salt
	for i in 11:
		var angle := TAU * i / 11.0
		var reach := rng.randf_range(0.8, 1.18)
		hole.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y) * reach)
	canvas.draw_colored_polygon(hole, HOLE)
	# La alarma de la cabina, latiendo.
	var pulse := 0.25 + 0.25 * sin(time * 9.0)
	canvas.draw_circle(center, radius.y * 0.9, Color(ALARM, pulse))
	var frame := WAVE if fmod(time + salt * 0.01, FRAME_SECONDS * 2.0) < FRAME_SECONDS else IDLE
	var bob := roundf(sin(time * 6.0)) * pixel * 0.5
	var origin := center - Vector2(size.x * 0.5, size.y * 0.62) + Vector2(0.0, bob)
	_pixels(canvas, frame, origin, pixel, palette(salt))
	# Una gota de sudor que cae, de vez en cuando.
	var drop := fmod(time * 0.8 + salt * 0.13, 1.0)
	if drop < 0.5:
		var at := origin + Vector2(size.x * 0.15, size.y * 0.25 + drop * size.y * 0.3)
		canvas.draw_rect(Rect2(at, Vector2(pixel, pixel * 1.5)), Color(VISOR, 1.0 - drop * 2.0))
	# Los cristales rotos alrededor del agujero.
	for i in 6:
		var angle := PI + PI * (i + 0.5) / 6.0
		var base := center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y) * 1.05
		var tip := base + Vector2(cos(angle), sin(angle)) * rng.randf_range(1.5, 3.5) * pixel
		var side := Vector2(-sin(angle), cos(angle)) * rng.randf_range(0.8, 1.5) * pixel
		canvas.draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), GLASS)
		canvas.draw_polyline(PackedVector2Array([base - side, tip, base + side]), OUTLINE, 1.0)


## El retrato del piloto (consola del hangar): mas grande, en su marco.
static func draw_portrait(canvas: CanvasItem, rect: Rect2, time: float, salt: int) -> void:
	var frame := IDLE if fmod(time, 3.0) > 0.4 else WAVE
	var pixel := floorf(minf(rect.size.x / frame[0].length(), rect.size.y / frame.size()))
	var size := Vector2(frame[0].length(), frame.size()) * pixel
	var origin := rect.get_center() - size * 0.5
	_pixels(canvas, frame, origin, pixel, palette(salt))


## La semilla de un piloto con nombre: la misma en la consola y en combate.
static func salt_of(pilot_name: String) -> int:
	return absi(pilot_name.hash())


## Los colores de un piloto, de su semilla.
static func palette(salt: int) -> Dictionary:
	var suit: Color = SUITS[absi(salt) % SUITS.size()]
	var skin: Color = SKINS[absi(salt / 7) % SKINS.size()]
	return {
		"K": OUTLINE,
		"H": suit.darkened(0.35),
		"h": suit.lightened(0.35),
		"V": VISOR,
		"v": VISOR.lightened(0.7),
		"S": skin,
		"W": Color.WHITE,
		"O": Color("5a1414"),
		"B": suit,
		"b": suit.darkened(0.25),
		"R": STRIPE,
		"G": GLOVE,
	}


static func _pixels(
	canvas: CanvasItem, rows: Array[String], origin: Vector2, pixel: float, colors: Dictionary
) -> void:
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			var key := row[x]
			if key == ".":
				continue
			canvas.draw_rect(
				Rect2(origin + Vector2(x, y) * pixel, Vector2(pixel, pixel)),
				colors.get(key, OUTLINE)
			)
