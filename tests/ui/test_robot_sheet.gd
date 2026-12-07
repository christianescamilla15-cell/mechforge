extends GutTest
## La ficha del robot (WallConsole, pagina "robot"): quitar el robot del
## garaje pide mantener pulsada su tecla (OBS-060). Con dos pulsaciones el
## jugador perdio su robot entero sin querer: la tecla queda encima del torso.

var _removed := 0


func before_each() -> void:
	_removed = 0


func _sheet() -> WallConsole:
	var console := WallConsole.new()
	add_child_autofree(console)
	var state := {"kind": "robot", "title": "Halcon", "hint": "", "can_remove": true}
	console.open(state, Rect2(220, 20, 150, 30), Rect2(150, 56, 300, 198), true)
	console.remove_pressed.connect(func() -> void: _removed += 1)
	return console


func _button(at: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	return event


func _key(console: WallConsole) -> Vector2:
	return console.zone_rect("remove").get_center()


func test_dos_clics_no_lo_quitan() -> void:
	var console := _sheet()
	for i in 3:
		console._gui_input(_button(_key(console), true))
		console._gui_input(_button(_key(console), false))
	console._process(WallConsole.HOLD_SECONDS * 2.0)
	assert_eq(_removed, 0)
	assert_eq(console.holding(), 0.0)


func test_mantenida_hasta_el_final_se_quita() -> void:
	var console := _sheet()
	console._gui_input(_button(_key(console), true))
	console._process(WallConsole.HOLD_SECONDS * 0.5)
	assert_almost_eq(console.holding(), 0.5, 0.01, "se va llenando")
	assert_eq(_removed, 0)
	console._process(WallConsole.HOLD_SECONDS * 0.6)
	assert_eq(_removed, 1)
	assert_eq(console.holding(), 0.0)
	console._process(WallConsole.HOLD_SECONDS * 2.0)
	assert_eq(_removed, 1, "una sola vez")


func test_soltar_antes_o_irse_de_la_tecla_no_hace_nada() -> void:
	var console := _sheet()
	console._gui_input(_button(_key(console), true))
	console._process(WallConsole.HOLD_SECONDS * 0.8)
	console._gui_input(_button(_key(console), false))
	console._process(WallConsole.HOLD_SECONDS)
	assert_eq(_removed, 0, "soltada antes de tiempo")
	console._gui_input(_button(_key(console), true))
	console._process(WallConsole.HOLD_SECONDS * 0.8)
	var away := InputEventMouseMotion.new()
	away.position = _key(console) - Vector2(0, 90)
	console._gui_input(away)
	assert_eq(console.holding(), 0.0)
	console._process(WallConsole.HOLD_SECONDS)
	assert_eq(_removed, 0, "el raton se fue de la tecla")


func test_cerrar_la_ficha_lo_cancela() -> void:
	var console := _sheet()
	console._gui_input(_button(_key(console), true))
	console._process(WallConsole.HOLD_SECONDS * 0.8)
	console.close(true)
	console._process(WallConsole.HOLD_SECONDS)
	assert_eq(_removed, 0)
