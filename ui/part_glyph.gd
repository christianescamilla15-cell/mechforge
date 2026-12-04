class_name PartGlyph
extends RefCounted
## Dibujo de las piezas que no tienen el suyo en MechSprites: los modulos,
## los tres especiales (embestida, salto y garfio), los escudos (OBS-022) y
## las armas del asistente. Cada una es un cartucho de metal con relieve (sombra, bisel,
## tornillos y contactos), con una ventana del color de su elemento y, en
## ella, el simbolo de lo que hace: una placa, un escudo, un ventilador, unas
## aletas, una bateria, un rayo, un nucleo... Los especiales y las armas del
## asistente llevan su propia silueta.

const METAL := Color("2c3849")
const METAL_DARK := Color("161d28")
const EDGE := Color("6b85a6")
const PIN := Color("c9a24a")
const GOLD := Color("ffd36b")
## Los especiales cambian de dibujo con su fase (OBS-045, punto 3; las diez
## fases de GDD 8.7): el metal se aclara, ganan remaches, una etapa mas, juntas
## que brillan, oro y, arriba del todo, blanco y oro con alas y halo.
const EVOLVING: Array[ItemDef.Type] = [
	ItemDef.Type.CHARGE, ItemDef.Type.TELEPORT, ItemDef.Type.HOOK, ItemDef.Type.SHIELD
]
const PHASE_METALS: Array[Color] = [
	Color("2c3849"),
	Color("2c3849"),
	Color("303d50"),
	Color("303d50"),
	Color("354459"),
	Color("354459"),
	Color("3f5069"),
	Color("45587a"),
	Color("5a6c8c"),
	Color("b8c3d3"),
	Color("dde4ee"),
]

const DRAWN: Array[ItemDef.Type] = [
	ItemDef.Type.MODULE,
	ItemDef.Type.CHARGE,
	ItemDef.Type.TELEPORT,
	ItemDef.Type.HOOK,
	ItemDef.Type.DRONE,
	ItemDef.Type.SHIELD
]

## El metal con el que se dibuja la pieza en curso (el de su fase).
static var _metal := METAL
static var _rules: RulesConfig


## True si esa pieza se dibuja aqui.
static func has(item: ItemDef) -> bool:
	return item != null and item.type in DRAWN


## Simbolo de un modulo, segun lo que da.
static func module_symbol(item: ItemDef) -> String:
	# Los de ataque (OBS-040): una mira.
	if item.dmg_bonus > 0:
		return "target"
	var resists := 0
	for value: int in [item.res_physical, item.res_heat, item.res_energy]:
		if value > 0:
			resists += 1
	var energy := item.energy_cap > 0 or item.energy_regen > 0
	var heat := item.heat_cap > 0 or item.cooling > 0
	if resists >= 2:
		return "matrix"
	if resists == 1:
		return "shield"
	if energy and heat:
		return "core"
	if item.health > 0:
		return "armor"
	if item.cooling > 0:
		return "fan"
	if item.heat_cap > 0:
		return "fins"
	if item.energy_regen > 0:
		return "bolt"
	if item.energy_cap > 0:
		return "battery"
	return "core"


## Pinta la pieza centrada en `rect`, sin deformarla.
static func draw(c: CanvasItem, rect: Rect2, item: ItemDef, alpha: float = 1.0) -> void:
	if not has(item) or rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	var w := minf(rect.size.x, rect.size.y * 1.45) * 0.88
	var box := Rect2(rect.get_center() - Vector2(w, w / 1.45) * 0.5, Vector2(w, w / 1.45))
	var glow := ShotFx.ammo_color(item.element)
	var phase := phase_of(item)
	_metal = PHASE_METALS[phase]
	if phase >= 9:
		_wings(c, box, phase, alpha)
	match item.type:
		ItemDef.Type.MODULE:
			var window := _cartridge(c, box, glow, alpha)
			_symbol(c, window, module_symbol(item), glow, alpha)
		ItemDef.Type.CHARGE:
			_thruster(c, box, glow, alpha, phase)
		ItemDef.Type.TELEPORT:
			_beacon(c, box, glow, alpha, phase)
		ItemDef.Type.HOOK:
			_hook(c, box, glow, alpha, phase)
		ItemDef.Type.DRONE:
			_turret(c, box, item, glow, alpha)
		ItemDef.Type.SHIELD:
			_guard_piece(c, box, item.element, glow, alpha, phase)
	_metal = METAL


## La fase del dibujo de un especial (0 a 10, ItemScaling.phase); 0 en lo que
## no cambia con ella.
static func phase_of(item: ItemDef) -> int:
	if item == null or not item.type in EVOLVING:
		return 0
	if _rules == null:
		_rules = RulesConfig.new()
	return clampi(ItemScaling.phase(_rules, item.tier, item.level), 0, PHASE_METALS.size() - 1)


# --- La evolucion ---------------------------------------------------------------


## Remaches en fila a lo largo de `from` a `to` (desde la fase 2).
static func _rivets(c: CanvasItem, from: Vector2, to: Vector2, count: int, alpha: float) -> void:
	for i in count:
		var at := from.lerp(to, (i + 0.5) / count)
		c.draw_circle(at, 1.6, Color(0, 0, 0, 0.55 * alpha))
		c.draw_circle(at - Vector2(0.4, 0.4), 1.1, Color(_metal.lightened(0.55), alpha))


## Una junta que brilla con el color del elemento (desde la fase 6) o un
## ribete de oro (desde la 8).
static func _seam(
	c: CanvasItem, line: PackedVector2Array, glow: Color, phase: int, alpha: float
) -> void:
	if phase >= 8:
		c.draw_polyline(line, Color(GOLD.darkened(0.35), alpha), 3.0, true)
		c.draw_polyline(line, Color(GOLD, alpha), 1.6, true)
	elif phase >= 6:
		c.draw_polyline(line, Color(glow, 0.35 * alpha), 3.0, true)
		c.draw_polyline(line, Color(glow.lightened(0.4), alpha), 1.2, true)


## Las alas de las fases altas (9 y 10), detras de la pieza: tres plumas de
## blanco y oro a cada lado; en la 10, ademas, un halo por encima.
static func _wings(c: CanvasItem, box: Rect2, phase: int, alpha: float) -> void:
	var mid := box.get_center()
	var span := box.size.y * 0.7
	for side: float in [-1.0, 1.0]:
		var root := mid + Vector2(side * box.size.x * 0.16, -box.size.y * 0.1)
		for k in 3:
			# Cada pluma, una hoja: ancha en medio, en punta al final.
			var angle := -PI * 0.5 + side * (0.62 + 0.36 * k)
			var length := span * (1.0 - 0.2 * k)
			var along := Vector2.from_angle(angle)
			var across := along.orthogonal() * length * 0.17
			var tip := root + along * length
			var feather := PackedVector2Array(
				[
					root,
					root + along * length * 0.45 + across,
					tip,
					root + along * length * 0.55 - across * 0.6,
				]
			)
			var white := Color("f4f6fa").darkened(0.08 * k)
			c.draw_colored_polygon(feather, Color(white, 0.95 * alpha))
			feather.append(root)
			c.draw_polyline(feather, Color(GOLD.darkened(0.2), alpha), 1.3, true)
			c.draw_line(root, root.lerp(tip, 0.8), Color(GOLD, 0.8 * alpha), 1.0, true)
	if phase >= 10:
		var halo := mid + Vector2(0.0, -box.size.y * 0.62)
		var radius := Vector2(box.size.x * 0.26, box.size.y * 0.1)
		var ring := PackedVector2Array()
		for i in 25:
			var angle := TAU * i / 24.0
			ring.append(halo + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
		c.draw_polyline(ring, Color(GOLD.lightened(0.3), 0.45 * alpha), 4.0, true)
		c.draw_polyline(ring, Color(GOLD, alpha), 1.8, true)


# --- El cartucho ------------------------------------------------------------------


## Un bloque de metal con chaflan: sombra, degradado de luz, bisel y borde.
static func _block(
	c: CanvasItem, box: Rect2, alpha: float, cut: float = -1.0, base: Color = Color(0, 0, 0, 0)
) -> void:
	if base.a <= 0.0:
		base = _metal
	var k := cut if cut >= 0.0 else minf(box.size.x, box.size.y) * 0.16
	var points := PackedVector2Array(
		[
			box.position + Vector2(k, 0),
			Vector2(box.end.x - k, box.position.y),
			Vector2(box.end.x, box.position.y + k),
			Vector2(box.end.x, box.end.y - k),
			Vector2(box.end.x - k, box.end.y),
			Vector2(box.position.x + k, box.end.y),
			Vector2(box.position.x, box.end.y - k),
			Vector2(box.position.x, box.position.y + k)
		]
	)
	var drop := maxf(1.5, box.size.y * 0.07)
	var shadow := PackedVector2Array()
	for p in points:
		shadow.append(p + Vector2(drop * 0.6, drop))
	c.draw_colored_polygon(shadow, Color(0, 0, 0, 0.5 * alpha))
	var top := Color(base.lightened(0.16), alpha)
	var low := Color(base.darkened(0.3), alpha)
	c.draw_polygon(points, PackedColorArray([top, top, top, low, low, low, low, top]))
	# Bisel: luz arriba, sombra abajo.
	c.draw_line(points[0], points[1], Color(1, 1, 1, 0.3 * alpha), 1.0)
	c.draw_line(points[7], points[0], Color(1, 1, 1, 0.18 * alpha), 1.0)
	c.draw_line(points[4], points[5], Color(0, 0, 0, 0.55 * alpha), 1.0)
	points.append(points[0])
	c.draw_polyline(points, Color(EDGE, 0.55 * alpha), 1.0, true)


## El cartucho de un modulo. Devuelve su ventana, para el simbolo.
static func _cartridge(c: CanvasItem, box: Rect2, glow: Color, alpha: float) -> Rect2:
	var body := Rect2(box.position, Vector2(box.size.x, box.size.y * 0.86))
	# Contactos dorados por debajo.
	var pins := 6
	var pin_w := body.size.x * 0.62 / pins
	for i in pins:
		var x := body.position.x + body.size.x * 0.19 + i * pin_w
		c.draw_rect(
			Rect2(x + 1.0, body.end.y - 1.0, pin_w - 2.0, box.size.y * 0.14),
			Color(PIN.darkened(0.15 if i % 2 == 0 else 0.0), alpha)
		)
	_block(c, body, alpha)
	var inset := body.size.y * 0.2
	var window := Rect2(
		body.position + Vector2(inset * 1.3, inset), body.size - Vector2(inset * 2.6, inset * 2.0)
	)
	_window(c, window, glow, alpha)
	# Tornillos y una muesca de agarre a cada lado.
	for corner: Vector2 in [
		body.position + Vector2(inset * 0.62, inset * 0.62),
		Vector2(body.end.x - inset * 0.62, body.end.y - inset * 0.62)
	]:
		c.draw_circle(corner, maxf(1.2, inset * 0.2), Color(0, 0, 0, 0.6 * alpha))
		c.draw_circle(corner - Vector2(0.4, 0.4), maxf(0.8, inset * 0.12), Color(EDGE, 0.8 * alpha))
	return window


## Una ventana hundida que brilla del color del elemento.
static func _window(c: CanvasItem, window: Rect2, glow: Color, alpha: float) -> void:
	c.draw_rect(window.grow(1.5), Color(0, 0, 0, 0.7 * alpha))
	c.draw_rect(window, Color(glow.darkened(0.82), alpha))
	c.draw_rect(
		Rect2(window.position, Vector2(window.size.x, window.size.y * 0.45)),
		Color(glow, 0.1 * alpha)
	)
	c.draw_rect(window, Color(glow, 0.55 * alpha), false, 1.0)


## El simbolo de lo que hace un modulo, dentro de su ventana.
static func _symbol(
	c: CanvasItem, window: Rect2, symbol: String, glow: Color, alpha: float
) -> void:
	var color := Color(glow.lightened(0.25), alpha)
	var mid := window.get_center()
	var r := minf(window.size.x, window.size.y) * 0.36
	var line := maxf(1.2, r * 0.22)
	match symbol:
		"target":
			# Una mira: aro, cruz que no llega al centro y un punto.
			c.draw_arc(mid, r * 0.8, 0, TAU, 24, color, line * 0.8)
			for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				c.draw_line(mid + dir * r * 0.35, mid + dir * r * 1.15, color, line)
			c.draw_circle(mid, r * 0.14, color)
		"armor":
			# Una placa con su cruz.
			c.draw_rect(Rect2(mid - Vector2(r, r), Vector2(r, r) * 2.0), color, false, line)
			c.draw_line(mid - Vector2(r * 0.55, 0), mid + Vector2(r * 0.55, 0), color, line)
			c.draw_line(mid - Vector2(0, r * 0.55), mid + Vector2(0, r * 0.55), color, line)
		"shield":
			_shield(c, mid, r, color, line)
			c.draw_polyline(
				PackedVector2Array(
					[
						mid + Vector2(-r * 0.45, -r * 0.15),
						mid + Vector2(0, r * 0.3),
						mid + Vector2(r * 0.45, -r * 0.15)
					]
				),
				color,
				line
			)
		"matrix":
			for dx: float in [-1.0, 0.0, 1.0]:
				_shield(c, mid + Vector2(dx * r * 1.05, 0), r * 0.55, color, line * 0.8)
		"fan":
			c.draw_arc(mid, r, 0, TAU, 20, color, line * 0.8)
			for i in 4:
				var a := TAU * i / 4.0 + 0.4
				c.draw_line(mid, mid + Vector2(cos(a), sin(a)) * r * 0.85, color, line * 1.3)
			c.draw_circle(mid, r * 0.2, color)
		"fins":
			for i in 5:
				var x := mid.x + (i - 2) * r * 0.5
				var h := r * (0.6 + 0.35 * (1.0 - absf(i - 2.0) / 2.0))
				c.draw_line(Vector2(x, mid.y + r), Vector2(x, mid.y + r - h * 2.0), color, line)
			c.draw_line(mid + Vector2(-r * 1.3, r), mid + Vector2(r * 1.3, r), color, line)
		"battery":
			var cell := Rect2(mid - Vector2(r * 1.25, r * 0.7), Vector2(r * 2.3, r * 1.4))
			c.draw_rect(cell, color, false, line * 0.8)
			c.draw_rect(Rect2(cell.end.x, mid.y - r * 0.3, r * 0.22, r * 0.6), color)
			for i in 3:
				c.draw_rect(
					Rect2(
						cell.position.x + r * 0.22 + i * r * 0.68,
						cell.position.y + r * 0.25,
						r * 0.46,
						r * 0.9
					),
					color
				)
		"bolt":
			c.draw_colored_polygon(
				PackedVector2Array(
					[
						mid + Vector2(r * 0.35, -r * 1.1),
						mid + Vector2(-r * 0.6, r * 0.15),
						mid + Vector2(-r * 0.05, r * 0.15),
						mid + Vector2(-r * 0.35, r * 1.1),
						mid + Vector2(r * 0.6, -r * 0.2),
						mid + Vector2(r * 0.05, -r * 0.2)
					]
				),
				color
			)
		_:
			# Un nucleo: rombo con su punto.
			c.draw_polyline(
				PackedVector2Array(
					[
						mid + Vector2(0, -r),
						mid + Vector2(r * 1.2, 0),
						mid + Vector2(0, r),
						mid + Vector2(-r * 1.2, 0),
						mid + Vector2(0, -r)
					]
				),
				color,
				line
			)
			c.draw_circle(mid, r * 0.32, color)


static func _shield(c: CanvasItem, mid: Vector2, r: float, color: Color, line: float) -> void:
	c.draw_polyline(
		PackedVector2Array(
			[
				mid + Vector2(-r * 0.8, -r),
				mid + Vector2(r * 0.8, -r),
				mid + Vector2(r * 0.8, r * 0.1),
				mid + Vector2(0, r),
				mid + Vector2(-r * 0.8, r * 0.1),
				mid + Vector2(-r * 0.8, -r)
			]
		),
		color,
		line
	)


# --- Los especiales ---------------------------------------------------------------


## Propulsor de embestida: un bloque con su tobera y las llamas detras.
static func _thruster(c: CanvasItem, box: Rect2, glow: Color, alpha: float, phase: int) -> void:
	var body := Rect2(
		box.position + Vector2(box.size.x * 0.3, box.size.y * 0.18),
		Vector2(box.size.x * 0.5, box.size.y * 0.64)
	)
	# La tobera, a la izquierda: un cono que se abre.
	var mouth := PackedVector2Array(
		[
			Vector2(body.position.x + 1.0, body.position.y + body.size.y * 0.22),
			Vector2(box.position.x + box.size.x * 0.14, body.position.y - box.size.y * 0.04),
			Vector2(box.position.x + box.size.x * 0.14, body.end.y + box.size.y * 0.04),
			Vector2(body.position.x + 1.0, body.end.y - body.size.y * 0.22)
		]
	)
	c.draw_colored_polygon(mouth, Color(METAL_DARK, alpha))
	c.draw_polyline(mouth, Color(EDGE, 0.6 * alpha), 1.0, true)
	for i in 3:
		var x := box.position.x + box.size.x * (0.1 - 0.045 * i)
		var h := box.size.y * (0.3 - 0.07 * i)
		c.draw_line(
			Vector2(x, box.get_center().y - h),
			Vector2(x - box.size.x * 0.04, box.get_center().y),
			Color(glow, (0.9 - 0.25 * i) * alpha),
			2.0
		)
		c.draw_line(
			Vector2(x - box.size.x * 0.04, box.get_center().y),
			Vector2(x, box.get_center().y + h),
			Color(glow, (0.9 - 0.25 * i) * alpha),
			2.0
		)
	_block(c, body, alpha)
	# El ariete, a la derecha: una cuna de metal claro.
	var ram := PackedVector2Array(
		[
			Vector2(body.end.x - 1.0, body.position.y),
			Vector2(box.end.x, box.get_center().y),
			Vector2(body.end.x - 1.0, body.end.y)
		]
	)
	c.draw_colored_polygon(ram, Color(_metal.lightened(0.3), alpha))
	c.draw_polyline(ram, Color(1, 1, 1, 0.35 * alpha), 1.0, true)
	_window(c, body.grow(-body.size.y * 0.24), glow, alpha)
	# Su evolucion: remaches, una segunda tobera encima, la junta y el oro.
	if phase >= 2:
		var y := body.position.y + 2.5
		_rivets(c, Vector2(body.position.x + 3.0, y), Vector2(body.end.x - 3.0, y), 3, alpha)
	if phase >= 4:
		var pod := Rect2(
			Vector2(body.position.x + body.size.x * 0.1, body.position.y - box.size.y * 0.16),
			Vector2(body.size.x * 0.55, box.size.y * 0.16)
		)
		_block(c, pod, alpha, pod.size.y * 0.3)
		var flame := Vector2(pod.position.x - box.size.x * 0.06, pod.get_center().y)
		c.draw_line(Vector2(pod.position.x, pod.get_center().y), flame, Color(glow, alpha), 2.0)
	var edge := PackedVector2Array([ram[0], ram[1], ram[2]])
	_seam(c, edge, glow, phase, alpha)


## Baliza de salto: un pie, su antena y las ondas del salto por encima.
static func _beacon(c: CanvasItem, box: Rect2, glow: Color, alpha: float, phase: int) -> void:
	var foot := Rect2(
		box.position + Vector2(box.size.x * 0.24, box.size.y * 0.66),
		Vector2(box.size.x * 0.52, box.size.y * 0.3)
	)
	_block(c, foot, alpha)
	_window(c, foot.grow(-foot.size.y * 0.28), glow, alpha)
	var top := Vector2(box.get_center().x, box.position.y + box.size.y * 0.3)
	c.draw_line(Vector2(top.x, foot.position.y), top, Color(_metal.lightened(0.3), alpha), 3.0)
	c.draw_circle(top, maxf(2.5, box.size.y * 0.08), Color(glow.lightened(0.3), alpha))
	var waves := 3 + (1 if phase >= 6 else 0)
	for i in waves:
		var r := box.size.y * (0.2 + 0.14 * i)
		var fade := maxf(0.15, 0.85 - 0.22 * i)
		c.draw_arc(top, r, PI * 1.15, PI * 1.85, 12, Color(glow, fade * alpha), 1.5)
	# Su evolucion: remaches en el pie, una segunda antena, la junta y el oro.
	if phase >= 2:
		var y := foot.position.y + 2.5
		_rivets(c, Vector2(foot.position.x + 3.0, y), Vector2(foot.end.x - 3.0, y), 3, alpha)
	if phase >= 4:
		for side: float in [-1.0, 1.0]:
			var base := Vector2(top.x + side * foot.size.x * 0.32, foot.position.y)
			var tip := base + Vector2(side * box.size.x * 0.05, -box.size.y * 0.24)
			c.draw_line(base, tip, Color(_metal.lightened(0.3), alpha), 2.0)
			c.draw_circle(tip, maxf(1.6, box.size.y * 0.045), Color(glow.lightened(0.3), alpha))
	var bottom := PackedVector2Array([foot.position + Vector2(0, foot.size.y), foot.end])
	_seam(c, bottom, glow, phase, alpha)
	if phase >= 8:
		c.draw_circle(top, maxf(1.5, box.size.y * 0.05), Color(GOLD, alpha))


## Garfio magnetico: su carrete, el cable y la garra.
static func _hook(c: CanvasItem, box: Rect2, glow: Color, alpha: float, phase: int) -> void:
	var reel := Rect2(
		box.position + Vector2(box.size.x * 0.04, box.size.y * 0.26),
		Vector2(box.size.x * 0.34, box.size.y * 0.5)
	)
	var tip := Vector2(box.position.x + box.size.x * 0.74, box.get_center().y)
	c.draw_line(Vector2(reel.end.x, box.get_center().y), tip, Color(ShotFx.CABLE, 0.9 * alpha), 2.0)
	_block(c, reel, alpha)
	_window(c, reel.grow(-reel.size.y * 0.26), glow, alpha)
	# La garra: tres unas abiertas (cuatro desde la fase 4, cinco desde la 8),
	# con las puntas de oro en las fases altas.
	var r := box.size.y * 0.34
	var claws: Array[float] = [-0.95, 0.0, 0.95]
	if phase >= 4:
		claws = [-1.0, -0.35, 0.35, 1.0]
	if phase >= 8:
		claws = [-1.05, -0.55, 0.0, 0.55, 1.05]
	for angle in claws:
		var elbow := tip + Vector2(cos(angle), sin(angle)) * r * 0.6
		var end := tip + Vector2(cos(angle * 0.45), sin(angle * 0.45)) * r * 1.15
		c.draw_line(tip, elbow, Color(_metal.lightened(0.35), alpha), 3.0)
		var nail := GOLD if phase >= 8 else _metal.lightened(0.5)
		c.draw_line(elbow, end, Color(nail, alpha), 2.0)
	if phase >= 2:
		var y := reel.position.y + 2.5
		_rivets(c, Vector2(reel.position.x + 3.0, y), Vector2(reel.end.x - 3.0, y), 2, alpha)
	var cable := PackedVector2Array([Vector2(reel.end.x, box.get_center().y), tip])
	_seam(c, cable, glow, phase, alpha)
	c.draw_circle(tip, maxf(2.5, r * 0.26), Color(glow.lightened(0.2), alpha))
	c.draw_arc(tip, maxf(2.5, r * 0.26), 0, TAU, 12, Color(0, 0, 0, 0.6 * alpha), 1.0)


## Un escudo (OBS-022), de pie: el broquel (fisico) es una rodela de placas
## con su umbo; la pantalla (calor), un panel alto con su rejilla; el campo
## (energia), un emisor con el arco de fase delante. Los tres con la luz de
## su elemento, como el campo que levantan en combate.
static func _guard_piece(
	c: CanvasItem, box: Rect2, element: int, glow: Color, alpha: float, phase: int
) -> void:
	var h := box.size.y * 1.2
	var mid := box.get_center()
	match element:
		ItemDef.Element.PHYSICAL:
			var w := h * 0.78
			var top := mid.y - h * 0.5
			var outline := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				var y := top + h * t
				var half := w * 0.5 * (1.0 - pow(maxf(0.0, t - 0.45) / 0.55, 2.0) * 0.92)
				outline.append(Vector2(mid.x + half, y))
			for i in range(12, -1, -1):
				var p := outline[i]
				outline.append(Vector2(2.0 * mid.x - p.x, p.y))
			_plate(c, outline, alpha)
			# El bisel de dentro y los remaches del canto.
			var inner := PackedVector2Array()
			for p in outline:
				inner.append(mid + (p - mid) * 0.84)
			inner.append(inner[0])
			c.draw_polyline(inner, Color(1, 1, 1, 0.22 * alpha), 1.0, true)
			for i: int in [1, 4, 8, 17, 21, 24]:
				var rivet := mid + (outline[i] - mid) * 0.92
				c.draw_circle(rivet, maxf(1.0, h * 0.025), Color(_metal.lightened(0.5), alpha))
			# Tres placas y el umbo, con la luz del elemento en las juntas.
			for k: float in [0.3, 0.55]:
				var y := top + h * k
				var half := w * 0.5 * (1.0 - pow(maxf(0.0, k - 0.45) / 0.55, 2.0) * 0.92) - 2.0
				c.draw_line(
					Vector2(mid.x - half, y),
					Vector2(mid.x + half, y),
					Color(glow, 0.7 * alpha),
					1.5
				)
			c.draw_line(
				Vector2(mid.x, top + 3.0),
				Vector2(mid.x, top + h - 4.0),
				Color(0, 0, 0, 0.35 * alpha),
				1.0
			)
			var boss := GOLD if phase >= 8 else _metal.lightened(0.4)
			c.draw_circle(mid + Vector2(0, -h * 0.06), h * 0.11, Color(boss, alpha))
			c.draw_circle(mid + Vector2(0, -h * 0.06), h * 0.06, Color(glow.lightened(0.3), alpha))
			# Su evolucion: una placa mas (fase 4) y el canto que brilla o de oro.
			if phase >= 4:
				var y4 := top + h * 0.78
				var half4 := w * 0.5 * (1.0 - pow(0.33 / 0.55, 2.0) * 0.92) - 2.0
				var plate := Color(glow, 0.7 * alpha)
				c.draw_line(Vector2(mid.x - half4, y4), Vector2(mid.x + half4, y4), plate, 1.5)
			var rim := outline.duplicate()
			rim.append(outline[0])
			_seam(c, rim, glow, phase, alpha)
		ItemDef.Element.HEAT:
			var panel := Rect2(mid - Vector2(h * 0.32, h * 0.5), Vector2(h * 0.64, h))
			_block(c, panel, alpha, h * 0.12)
			var grille := panel.grow_individual(-h * 0.1, -h * 0.14, -h * 0.1, -h * 0.3)
			_window(c, grille, glow, alpha)
			for i in 5:
				var y := grille.position.y + grille.size.y * (i + 0.5) / 5.0
				c.draw_line(
					Vector2(grille.position.x + 2.0, y),
					Vector2(grille.end.x - 2.0, y),
					Color(glow.lightened(0.2), 0.8 * alpha),
					1.5
				)
			# El pie: dos patas de anclaje.
			for x: float in [panel.position.x + h * 0.12, panel.end.x - h * 0.12]:
				c.draw_rect(
					Rect2(x - h * 0.05, panel.end.y - h * 0.2, h * 0.1, h * 0.16),
					Color(METAL_DARK, alpha)
				)
			# Su evolucion: aletas a los lados (fase 4) y el canto que brilla o
			# de oro.
			if phase >= 4:
				for side: float in [-1.0, 1.0]:
					var x0 := panel.get_center().x + side * panel.size.x * 0.5
					var fin := PackedVector2Array(
						[
							Vector2(x0, panel.position.y + h * 0.15),
							Vector2(x0 + side * h * 0.12, panel.position.y + h * 0.25),
							Vector2(x0 + side * h * 0.12, panel.end.y - h * 0.35),
							Vector2(x0, panel.end.y - h * 0.25),
						]
					)
					c.draw_colored_polygon(fin, Color(_metal.lightened(0.15), alpha))
			if phase >= 2:
				var y2 := panel.position.y + h * 0.06
				_rivets(
					c, Vector2(panel.position.x + 4.0, y2), Vector2(panel.end.x - 4.0, y2), 3, alpha
				)
			var frame := PackedVector2Array(
				[panel.position, Vector2(panel.end.x, panel.position.y), panel.end]
			)
			_seam(c, frame, glow, phase, alpha)
		_:
			# El emisor, abajo a la izquierda, y el arco de fase delante.
			var core := mid + Vector2(-h * 0.26, h * 0.18)
			var r := h * 0.2
			_block(c, Rect2(core - Vector2(r, r), Vector2(r, r) * 2.0), alpha, r * 0.5)
			c.draw_circle(core, r * 0.5, Color(glow.darkened(0.6), alpha))
			c.draw_circle(core, r * 0.3, Color(glow.lightened(0.4), alpha))
			var at := core + Vector2(h * 0.08, 0)
			for k in 3:
				var radius := h * (0.42 + k * 0.1)
				var shade := Color(glow, (0.85 - k * 0.25) * alpha)
				c.draw_arc(at, radius, -1.25, 0.55, 18, shade, 2.5 - k * 0.6, true)
			# Las celdas del campo, en el arco de fuera; un arco mas desde la fase 4.
			for i in 5:
				var angle := lerpf(-1.1, 0.4, i / 4.0)
				var cell := at + Vector2(cos(angle), sin(angle)) * h * 0.52
				c.draw_circle(cell, maxf(1.2, h * 0.035), Color(glow.lightened(0.5), 0.9 * alpha))
			if phase >= 4:
				c.draw_arc(at, h * 0.72, -1.15, 0.45, 18, Color(glow, 0.4 * alpha), 1.2, true)
			if phase >= 2:
				var under := core + Vector2(-r, r * 0.9)
				_rivets(c, under, under + Vector2(r * 2.0, 0.0), 3, alpha)
			var ring := PackedVector2Array()
			for i in 13:
				ring.append(core + Vector2.from_angle(TAU * i / 12.0) * r * 0.62)
			_seam(c, ring, glow, phase, alpha)


## Una plancha con la forma de `outline`: sombra, degradado de luz y borde.
static func _plate(c: CanvasItem, outline: PackedVector2Array, alpha: float) -> void:
	var shadow := PackedVector2Array()
	for p in outline:
		shadow.append(p + Vector2(1.5, 2.0))
	c.draw_colored_polygon(shadow, Color(0, 0, 0, 0.5 * alpha))
	var top := outline[0].y
	var bottom := top
	for p in outline:
		bottom = maxf(bottom, p.y)
	var colors := PackedColorArray()
	for p in outline:
		var t := (p.y - top) / maxf(bottom - top, 1.0)
		colors.append(Color(_metal.lightened(0.2).lerp(_metal.darkened(0.35), t), alpha))
	c.draw_polygon(outline, colors)
	var edge := outline.duplicate()
	edge.append(outline[0])
	c.draw_polyline(edge, Color(EDGE, 0.75 * alpha), 1.0, true)


# --- Las armas del asistente ----------------------------------------------------


## Un arma del asistente: un cuerpo pequeno con su anclaje arriba y, segun
## el tipo, dos canones finos (balas), una boca ancha (canon), un emisor con
## aros (blaster) o una lente larga (laser).
static func _turret(c: CanvasItem, box: Rect2, item: ItemDef, glow: Color, alpha: float) -> void:
	var body := Rect2(
		box.position + Vector2(box.size.x * 0.08, box.size.y * 0.3),
		Vector2(box.size.x * 0.44, box.size.y * 0.5)
	)
	var mid := body.get_center().y
	var steel := Color(METAL.lightened(0.3), alpha)
	var dark := Color(METAL_DARK, alpha)
	match item.weapon_type:
		"balas":
			for dy: float in [-0.14, 0.14]:
				var y := mid + box.size.y * dy
				c.draw_line(Vector2(body.end.x, y), Vector2(box.end.x, y), steel, 3.0)
				c.draw_circle(Vector2(box.end.x, y), 2.0, dark)
		"canon":
			var barrel := Rect2(body.end.x - 1.0, mid - box.size.y * 0.17, box.size.x * 0.3, 0.0)
			barrel.size.y = box.size.y * 0.34
			c.draw_rect(barrel, steel)
			c.draw_rect(
				Rect2(barrel.end.x - 4.0, barrel.position.y - 2.0, 6.0, barrel.size.y + 4.0), dark
			)
			c.draw_line(
				barrel.position,
				Vector2(barrel.end.x, barrel.position.y),
				Color(1, 1, 1, 0.3 * alpha),
				1.0
			)
		"blaster":
			c.draw_line(Vector2(body.end.x, mid), Vector2(box.end.x - 4.0, mid), steel, 4.0)
			for i in 3:
				var x := body.end.x + box.size.x * (0.08 + 0.1 * i)
				c.draw_line(
					Vector2(x, mid - box.size.y * 0.16),
					Vector2(x, mid + box.size.y * 0.16),
					Color(glow, 0.9 * alpha),
					2.0
				)
		_:
			c.draw_line(Vector2(body.end.x, mid), Vector2(box.end.x - 5.0, mid), steel, 2.5)
			c.draw_circle(Vector2(box.end.x - 5.0, mid), box.size.y * 0.11, Color(glow, alpha))
			c.draw_arc(Vector2(box.end.x - 5.0, mid), box.size.y * 0.11, 0, TAU, 12, dark, 1.0)
	# El anclaje con el que cuelga del asistente.
	var tab := Rect2(
		body.get_center().x - body.size.x * 0.18, box.position.y + box.size.y * 0.14, 0, 0
	)
	tab.size = Vector2(body.size.x * 0.36, body.position.y - tab.position.y + 2.0)
	c.draw_rect(tab, dark)
	c.draw_rect(tab, Color(EDGE, 0.5 * alpha), false, 1.0)
	_block(c, body, alpha)
	_window(c, body.grow(-body.size.y * 0.27), glow, alpha)
	if item.form == "zapador":
		# El que drena lleva una antena hacia atras.
		c.draw_line(
			Vector2(body.position.x + 3.0, body.position.y),
			Vector2(box.position.x, box.position.y + box.size.y * 0.1),
			steel,
			1.5
		)
