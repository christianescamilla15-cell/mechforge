extends SceneTree
## Hoja de los especiales (garfio, embestida, baliza de salto y los tres
## escudos) en sus once fases (OBS-045, punto 3; PartGlyph): una fila por
## pieza y una columna por fase, en grande y al tamano de la bandeja del
## hangar. Necesita ventana (no va en headless).
##   Godot --path . -s tools/glyph_phases.gd ++ --out=ruta.png

const CELL := Vector2(150, 120)
const SMALL := Vector2(56, 34)
const IDS: Array[String] = [
	"esp_garfio",
	"esp_embestida",
	"esp_baliza",
	"escudo_broquel",
	"escudo_pantalla",
	"escudo_campo",
]


class Sheet:
	extends Control
	var items: Array[Array] = []

	func _draw() -> void:
		var font := get_theme_default_font()
		for row in items.size():
			for phase in items[row].size():
				var at := Vector2(80 + phase * CELL.x, 30 + row * (CELL.y + SMALL.y + 20))
				var item: ItemDef = items[row][phase]
				draw_rect(Rect2(at, CELL), Color("232c3b"))
				PartGlyph.draw(self, Rect2(at, CELL).grow(-12.0), item)
				var small := Rect2(at + Vector2((CELL.x - SMALL.x) * 0.5, CELL.y + 6), SMALL)
				draw_rect(small, Color(0, 0, 0, 0.45))
				PartGlyph.draw(self, small.grow(-2.0), item)
				if row == 0:
					draw_string(font, at + Vector2(4, -8), "fase %d" % phase, 0, -1, 14)


func _initialize() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	var rules := RulesConfig.new()
	var catalog := Catalog.load_file("res://data/catalog.json")
	var canvas := SubViewport.new()
	canvas.size = Vector2i(int(100 + CELL.x * 11), int(40 + IDS.size() * (CELL.y + SMALL.y + 20)))
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(canvas)
	var background := ColorRect.new()
	background.color = Color("1b2230")
	background.size = Vector2(canvas.size)
	canvas.add_child(background)
	var sheet := Sheet.new()
	sheet.size = Vector2(canvas.size)
	for id in IDS:
		var row: Array = []
		for phase in 11:
			# La clase y el nivel de esa fase: dos por clase (GDD 8.7).
			var tier: int = mini(phase / 2, ItemDef.Tier.DIVINE)
			var top: int = rules.tier_max_level[tier]
			var level := 0 if phase % 2 == 0 else top
			if phase == 10:
				tier = ItemDef.Tier.DIVINE
				level = 0
			row.append(
				ItemScaling.resolve(catalog.get_item(id), rules, tier as ItemDef.Tier, level)
			)
		sheet.items.append(row)
	canvas.add_child(sheet)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var out: String = args.get("out", "user://glyph_phases.png")
	canvas.get_texture().get_image().save_png(out)
	print("guardado ", out)
	quit(0)
