class_name ExitSign
extends Control
## El rotulo de volver al hangar con algo abierto (OBS-050, del usuario: "y
## como me salgo del taller"): el estuche de una pieza, una consola de cerca,
## los ajustes o lo que se puede adquirir. Es el mismo rotulo que el de la
## zona de combate (ZoneArt.back_sign), arriba a la izquierda y por encima de
## todo. Esc y pulsar un hueco del hangar siguen cerrando igual.

signal pressed

var _hover := false
var _font: Font


func _ready() -> void:
	_font = get_theme_default_font()
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_set_hover.bind(true))
	mouse_exited.connect(_set_hover.bind(false))


func _draw() -> void:
	ZoneArt.back_sign(self, _font, Rect2(Vector2.ZERO, size), _hover, 1.0)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _set_hover(on: bool) -> void:
	_hover = on
	queue_redraw()
