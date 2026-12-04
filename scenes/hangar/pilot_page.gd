class_name PilotPage
extends RefCounted
## La pagina del piloto en la consola de la pared del hangar (OBS-024): su
## retrato, su nombre y nivel, sus cuatro habilidades con sus diez niveles y
## los puntos de piloto que le quedan; se pulsa una habilidad para subirla.
## Se llega desde la pagina de entrenamiento (WallConsole) y ocupa la misma
## pantalla. Ensena un estado (state) y dice que zona es cada cosa; no decide
## nada. Lo que da cada nivel sale de data/pilots.json.

const PORTRAIT_WIDTH := 128.0


## Lo que ensena: {"kind": "piloto", "title", "name", "level", "points",
## "skills": [{"id", "name", "text", "now", "level", "max", "reason"}]}:
## "text", lo que da cada nivel; "now", lo que da ya, en palabras.
static func state(book: PilotBook, profile: PlayerProfile, player_level: int) -> Dictionary:
	var skills: Array[Dictionary] = []
	var total := 0
	for skill in PilotBook.SKILLS:
		var level := PilotBook.level_of(profile, skill)
		total += level
		var now := book.effects({skill: level}) if level > 0 else {}
		(
			skills
			. append(
				{
					"id": skill,
					"name": Txt.t("pilot_" + skill),
					"text": per_level_text(book.effects_per_level.get(skill, {})),
					"now": TreeBrief.effects_text(now),
					"level": level,
					"max": book.max_level,
					"reason": book.why_cant_raise(profile, skill, player_level),
				}
			)
		)
	return {
		"kind": "piloto",
		"title": Txt.t("console_pilot_title"),
		"name": book.name_of(profile),
		"level": total,
		"points": book.points_left(profile, player_level),
		"skills": skills,
	}


## Lo que da un nivel, corto ("+2 % daño · +1 % crítico").
static func per_level_text(effects: Dictionary) -> String:
	var parts: PackedStringArray = []
	for effect: String in effects:
		var shown := "%d %%" % roundi(float(effects[effect]) * 100.0)
		parts.append(Txt.t("pilot_fx_" + effect) % [shown])
	return Txt.t("pilot_per_level", [" · ".join(parts)])


## Las zonas que se pulsan: "pilot:<habilidad>", una por fila.
static func layout(glass: Rect2, page: Dictionary) -> Dictionary:
	var zones := {}
	var rows: Array = page.get("skills", [])
	var left := glass.position.x + WallConsole.PAD + PORTRAIT_WIDTH + 14.0
	var top := glass.position.y + WallConsole.HEAD + 6.0
	var each := (glass.end.y - WallConsole.FOOT - 6.0 - top) / maxf(rows.size(), 1.0)
	for i in rows.size():
		zones["pilot:" + str(rows[i]["id"])] = Rect2(
			left, top + i * each, glass.end.x - WallConsole.PAD - left, each - 5.0
		)
	return zones


static func draw(
	console: WallConsole,
	glass: Rect2,
	page: Dictionary,
	zones: Dictionary,
	hover: String,
	alpha: float,
	time: float
) -> void:
	var font := console.get_theme_default_font()
	var points := int(page.get("points", 0))
	var tone := WallConsole.GOLD if points > 0 else WallConsole.MUTED
	console._head_value(glass, str(points), Txt.t("console_pilot_points"), tone, alpha)
	# El retrato en su marco, con el nombre y el nivel debajo.
	var frame := Rect2(
		glass.position.x + WallConsole.PAD,
		glass.position.y + WallConsole.HEAD + 6.0,
		PORTRAIT_WIDTH,
		PORTRAIT_WIDTH * 1.1
	)
	console.draw_rect(frame, Color(0.02, 0.05, 0.08, 0.85 * alpha))
	console.draw_rect(frame, Color(WallConsole.LINE, 0.7 * alpha), false, 1.5)
	var name := str(page.get("name", ""))
	PilotSprite.draw_portrait(console, frame.grow(-10.0), time, PilotSprite.salt_of(name))
	var under := frame.position + Vector2(0, frame.size.y + 20.0)
	console.draw_string(
		font, under, name, HORIZONTAL_ALIGNMENT_CENTER, frame.size.x, 16, Color(Color.WHITE, alpha)
	)
	var level := Txt.t("console_pilot_level", [int(page.get("level", 0))])
	console.draw_string(
		font,
		under + Vector2(0, 17),
		level,
		HORIZONTAL_ALIGNMENT_CENTER,
		frame.size.x,
		11,
		Color(WallConsole.MUTED, alpha)
	)
	var hovered := {}
	for row: Dictionary in page.get("skills", []):
		var zone := "pilot:" + str(row["id"])
		var on := hover == zone
		if on:
			hovered = row
		_draw_row(console, font, zones.get(zone, Rect2()), row, on, alpha)
	if hovered.is_empty():
		console._foot(glass, "", Txt.t("console_pilot_hint"), WallConsole.MUTED, alpha)
		return
	var reason := str(hovered["reason"])
	var now := str(hovered["now"])
	var body := Txt.t("pilot_now", [now]) if now != "" else Txt.t("pilot_none")
	body += " · " + (reason if reason != "" else Txt.t("console_pilot_raise"))
	var foot_tone := WallConsole.BAD if reason != "" else WallConsole.GOLD
	console._foot(glass, str(hovered["name"]).to_upper(), body, foot_tone, alpha)


## Una habilidad: su nombre y nivel, sus diez segmentos y lo que da cada uno.
static func _draw_row(
	console: WallConsole, font: Font, rect: Rect2, row: Dictionary, hover: bool, alpha: float
) -> void:
	var can := str(row["reason"]) == ""
	console.draw_rect(
		rect, Color(WallConsole.GOLD if can else WallConsole.LINE, (0.2 if hover else 0.07) * alpha)
	)
	if hover:
		console.draw_rect(rect, Color(WallConsole.GOLD, 0.7 * alpha), false, 1.0)
	var level := int(row["level"])
	var top := int(row["max"])
	console.draw_string(
		font,
		rect.position + Vector2(10, 19),
		str(row["name"]).to_upper(),
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x - 70.0,
		13,
		Color(WallConsole.TEXT, alpha)
	)
	console.draw_string(
		font,
		rect.position + Vector2(rect.size.x - 70.0, 19),
		"%d/%d" % [level, top],
		HORIZONTAL_ALIGNMENT_RIGHT,
		60.0,
		13,
		Color(WallConsole.GOLD if level > 0 else WallConsole.MUTED, alpha)
	)
	var bar := Rect2(rect.position + Vector2(10, 27), Vector2(rect.size.x - 20.0, 8.0))
	var each := bar.size.x / maxf(top, 1.0)
	for i in top:
		var cell := Rect2(
			bar.position + Vector2(i * each + 1.0, 0), Vector2(each - 2.0, bar.size.y)
		)
		var lit := i < level
		console.draw_rect(
			cell,
			Color(WallConsole.GOOD if lit else WallConsole.LINE, (0.85 if lit else 0.2) * alpha)
		)
	console.draw_string(
		font,
		rect.position + Vector2(10, 52),
		str(row["text"]),
		HORIZONTAL_ALIGNMENT_LEFT,
		rect.size.x - 20.0,
		11,
		Color(WallConsole.MUTED, alpha)
	)
