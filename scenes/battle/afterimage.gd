class_name Afterimage
extends RefCounted
## Estelas fantasma (OBS-052, segundo bloque; investigacion en
## docs/reference/efectos-combate.md, punto 10): mientras un robot embiste,
## salta o se teletransporta deja copias de si mismo, quietas y del color de
## su elemento, que se apagan enseguida (como en los juegos de lucha de los
## noventa). Cada copia es otro MechView con las mismas piezas, sin animar y
## pintado de un color con el destello (HitJuice), detras del robot.

## Lo que tarda en apagarse cada copia, a velocidad 1, y lo opaca que nace.
const FADE_SECONDS := 0.32
const ALPHA := 0.55


## Va dejando `count` copias de `view` a lo largo de `seconds` (lo que dura su
## movimiento), del color `color`. No espera: vuelve enseguida.
static func trail(view: MechView, color: Color, seconds: float, count: int) -> void:
	if view == null or view.build == null or count <= 0:
		return
	var tree := view.get_tree()
	for i in count:
		if not is_instance_valid(view):
			return
		leave(view, color, seconds)
		await tree.create_timer(seconds / count).timeout


## Una copia de `view` donde esta ahora, que se apaga.
static func leave(view: MechView, color: Color, seconds: float) -> void:
	var parent := view.get_parent()
	if parent == null:
		return
	var ghost := MechView.new()
	ghost.process_mode = Node.PROCESS_MODE_DISABLED
	parent.add_child(ghost)
	parent.move_child(ghost, view.get_index())
	ghost.setup(view.build, view.facing)
	ghost.position = view.position
	ghost.rotation = view.rotation
	ghost.scale = view.scale
	var tint := HitJuice.flash_material(ghost)
	tint.set_shader_parameter("flash_color", color.lightened(0.45))
	tint.set_shader_parameter("flash", 0.9)
	ghost.modulate = Color(1, 1, 1, ALPHA)
	var fade := maxf(FADE_SECONDS, seconds * 0.6)
	var tween := view.create_tween()
	tween.tween_property(ghost, "modulate:a", 0.0, fade)
	tween.tween_callback(ghost.queue_free)
