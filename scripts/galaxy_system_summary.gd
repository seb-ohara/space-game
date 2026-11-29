extends PanelContainer

const GALAXY := preload("res://scripts/galaxy_generator.gd")
const PANEL_STYLE := preload("res://scripts/fleet_order_panel.gd")
const WIDTH := 338.0
const MAX_HEIGHT := 460.0
const INK := Color("e7f1fb")
const MUTED := Color("a6bdd3")
const ACCENT := Color("a6e5ff")

var title := Label.new()
var context := Label.new()
var dismiss := Button.new()
var scroll := ScrollContainer.new()
var rows := VBoxContainer.new()

func _ready() -> void:
	theme = PANEL_STYLE.make_theme()
	add_theme_stylebox_override("panel", PANEL_STYLE.surface(Color("0b1523", 0.97), Color("334e64"), 9, 16, 14))
	mouse_force_pass_scroll_events = false
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	context.add_theme_font_size_override("font_size", 12)
	context.add_theme_color_override("font_color", ACCENT)
	heading.add_child(context)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", INK)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(title)
	dismiss.text = "×"
	dismiss.tooltip_text = "Hide system summary"
	dismiss.focus_mode = Control.FOCUS_NONE
	dismiss.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dismiss.pressed.connect(hide)
	header.add_child(dismiss)
	body.add_child(HSeparator.new())
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_force_pass_scroll_events = false
	body.add_child(scroll)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 5)
	scroll.add_child(rows)
	hide()

func inspect_system(star: Dictionary, contents: Dictionary, is_current: bool) -> void:
	context.text = "CURRENT SYSTEM" if is_current else "SYSTEM SUMMARY"
	title.text = star.name
	for child in rows.get_children():
		child.free()
	_add_star(star)
	_add_worlds(star.name, contents.planets)
	_add_fields(contents.belts)
	scroll.scroll_vertical = 0
	show()

func fit_in(area: Vector2) -> void:
	var height := get_combined_minimum_size().y + rows.get_combined_minimum_size().y
	size = Vector2(minf(WIDTH, area.x), minf(height + 2.0, minf(MAX_HEIGHT, area.y)))
	position = Vector2(area.x - size.x, 0.0)

func _add_star(star: Dictionary) -> void:
	_section("STAR")
	var fallback := "Blue dwarf" if star.kind == GALAXY.BodyKind.BLUE_DWARF else "Main sequence"
	_line(star.get("stage", fallback), INK)
	var metrics := PackedStringArray(["%.2f solar masses" % float(star.mass)])
	if star.has("temperature"):
		metrics.append("%d K" % roundi(star.temperature))
	if star.has("age_gyr"):
		metrics.append("%s Gyr" % String.num(float(star.age_gyr), 3))
	_line("  ·  ".join(metrics), MUTED)

func _add_worlds(system_name: String, planets: Array) -> void:
	_section("WORLDS  ·  %d" % planets.size())
	if planets.is_empty():
		_line("No planets or dwarf planets", MUTED)
		return
	var moons := 0
	var dwarfs := 0
	for planet: Dictionary in planets:
		moons += planet.moons.size()
		if planet.kind == GALAXY.BodyKind.DWARF_PLANET:
			dwarfs += 1
	var counts := PackedStringArray([_count(planets.size() - dwarfs, "planet", "planets")])
	if dwarfs > 0:
		counts.append(_count(dwarfs, "dwarf planet", "dwarf planets"))
	counts.append(_count(moons, "moon", "moons"))
	_line("  ·  ".join(counts), MUTED)
	for index in planets.size():
		var planet: Dictionary = planets[index]
		var fallback: String = {GALAXY.BodyKind.TERRESTRIAL: "Terrestrial", GALAXY.BodyKind.GAS_GIANT: "Gas giant",
			GALAXY.BodyKind.ICE_PLANET: "Ice world", GALAXY.BodyKind.ROCKY: "Rocky world"}.get(planet.kind, "Planet")
		var traits := PackedStringArray([planet.get("archetype", fallback)])
		if not planet.moons.is_empty():
			traits.append(_count(planet.moons.size(), "moon", "moons"))
		if planet.get("rings", false):
			traits.append("Ringed")
		_line(GALAXY.planet_name(system_name, index), INK)
		_line("  ·  ".join(traits), MUTED, 13)

func _add_fields(belts: Array) -> void:
	_section("ASTEROID FIELDS  ·  %d" % belts.size())
	if belts.is_empty():
		_line("No asteroid fields", MUTED)
		return
	for index in belts.size():
		var origin: String = belts[index].get("origin", "")
		_line("Field %d" % (index + 1) + ("  ·  " + origin if not origin.is_empty() else ""), INK)

func _section(text: String) -> void:
	if rows.get_child_count() > 0:
		rows.add_child(HSeparator.new())
	_line(text, ACCENT, 12)

func _line(text: String, tint: Color, font_size := 14) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", font_size)
	rows.add_child(label)

static func _count(number: int, singular: String, plural: String) -> String:
	return "%d %s" % [number, singular if number == 1 else plural]
