extends GutTest
## El segundo bloque de efectos de combate (OBS-052): el golpe segun su
## elemento (ElementBurst), los restos del KO (WreckDebris) y las estelas
## fantasma (Afterimage). Que salen, que hacen lo suyo y que se borran solos.

var _catalog: Catalog
var _library: BuildLibrary


func before_all() -> void:
	_catalog = Catalog.load_file("res://data/catalog.json")
	_library = BuildLibrary.load_file("res://data/builds.json")


func _layer() -> Node2D:
	var layer := Node2D.new()
	add_child_autofree(layer)
	return layer


func _run(node: Node, seconds: float) -> void:
	var t := 0.0
	while t < seconds and is_instance_valid(node) and not node.is_queued_for_deletion():
		node._process(1.0 / 30.0)
		t += 1.0 / 30.0


## Cada elemento sale con lo suyo y se borra solo; con mas fuerza, mas.
func test_cada_elemento_tiene_su_golpe() -> void:
	for element in 3:
		var layer := _layer()
		var color := ShotFx.ammo_color(element)
		var weak := ElementBurst.spawn(layer, Vector2.ZERO, element, 0.6, -1.0, color)
		var strong := ElementBurst.spawn(layer, Vector2.ZERO, element, 1.6, -1.0, color)
		assert_eq(weak.away, -1.0)
		if element == ItemDef.Element.ENERGY:
			assert_eq(weak._bits.size(), 0, "los rayos se dibujan cada cuadro")
		else:
			assert_gt(strong._bits.size(), weak._bits.size(), "mas fuerte, mas trozos")
		assert_eq(weak._haze != null, element == ItemDef.Element.HEAT, "calima solo con calor")
		_run(strong, 3.0)
		assert_true(strong.is_queued_for_deletion(), "se borra solo")


## Las esquirlas salen lejos de quien pega.
func test_las_esquirlas_salen_lejos_de_quien_pega() -> void:
	var burst := ElementBurst.spawn(_layer(), Vector2.ZERO, 0, 1.0, 1.0, Color.WHITE)
	for bit in burst._bits:
		assert_gt((bit["velocity"] as Vector2).x, 0.0)


## Los restos del KO caen, rebotan y se quedan en el suelo.
func test_los_restos_caen_al_suelo() -> void:
	var layer := _layer()
	WreckDebris.spawn(layer, Rect2(-90, -260, 180, 260), Color.RED, 0.0, 7)
	var debris := layer.get_child(0) as WreckDebris
	assert_gt(debris._pieces.size(), 6)
	_run(debris, 2.5)
	var grounded := 0
	for piece in debris._pieces:
		assert_lt((piece["at"] as Vector2).y, 1.0, "no atraviesan el suelo")
		if piece["grounded"]:
			grounded += 1
	assert_gt(grounded, debris._pieces.size() / 2, "la mayoria ya esta quieta")
	_run(debris, 2.0)
	assert_true(debris.is_queued_for_deletion())


## La estela: una copia quieta del robot, de un color, detras de el, que se
## apaga y se borra.
func test_la_estela_deja_copias_que_se_apagan() -> void:
	var layer := _layer()
	var view := MechView.new()
	layer.add_child(view)
	var build := _library.make("fisico_vanguardia", _catalog, RulesConfig.new(), 2, 5)
	view.setup(build, 1)
	view.position = Vector2(300, 0)
	Afterimage.leave(view, Color.ORANGE, 0.3)
	assert_eq(layer.get_child_count(), 2)
	var ghost := layer.get_child(0) as MechView
	assert_ne(ghost, view, "va detras del robot")
	assert_eq(ghost.position, view.position)
	assert_eq(ghost.process_mode, Node.PROCESS_MODE_DISABLED, "quieta")
	assert_almost_eq(ghost.modulate.a, Afterimage.ALPHA, 0.01)
	await wait_seconds(Afterimage.FADE_SECONDS + 0.2)
	assert_eq(layer.get_child_count(), 1, "se borra al apagarse")
