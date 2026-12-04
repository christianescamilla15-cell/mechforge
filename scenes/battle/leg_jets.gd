class_name LegJets
extends RefCounted
## Lo que sale de los pies de un mech (salio de MechView para dejarle sitio):
## las llamas de los propulsores al saltar y el brillo de las piernas que
## levitan.


## Llamas de los propulsores bajo un pie (`sole`), o el brillo de levitar.
## `thrust`: los propulsores, de 0 a 1; `strength`: la pierna de delante, 1,
## y la de detras, menos.
static func draw(
	canvas: CanvasItem, sole: Vector2, hover: bool, thrust: float, time: float, strength: float
) -> void:
	if hover:
		var glow := MechView.HOVER_GLOW
		for i in 3:
			glow.a = (0.22 - 0.06 * i) * strength
			var radius := Vector2(30.0 + 10.0 * i, 6.0 + 2.0 * i)
			ellipse(canvas, sole + Vector2(0.0, MechView.HOVER_HEIGHT * 0.6), radius, glow)
	if thrust <= 0.01:
		return
	var flicker := 0.8 + 0.2 * sin(time * 53.0 + strength * 7.0)
	var length := 46.0 * thrust * flicker * strength
	var width := 10.0 * strength
	var edge := MechView.FLAME_EDGE
	edge.a = 0.85 * thrust
	canvas.draw_colored_polygon(
		PackedVector2Array(
			[sole + Vector2(-width, -4.0), sole + Vector2(width, -4.0), sole + Vector2(0.0, length)]
		),
		edge
	)
	var core := MechView.FLAME_CORE
	core.a = thrust
	canvas.draw_colored_polygon(
		PackedVector2Array(
			[
				sole + Vector2(-width * 0.45, -4.0),
				sole + Vector2(width * 0.45, -4.0),
				sole + Vector2(0.0, length * 0.55)
			]
		),
		core
	)


static func ellipse(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 20:
		var angle := TAU * i / 20.0
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	canvas.draw_colored_polygon(points, color)
