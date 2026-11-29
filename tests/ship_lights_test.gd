extends SceneTree

const MODULES := preload("res://scripts/ship_modules.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")
const BUILDER := preload("res://scripts/ship_builder.gd")
const FLIGHT := preload("res://main.tscn")
const GALAXY := preload("res://scripts/galaxy_generator.gd")

func _initialize() -> void:
	_run.call_deferred()

func _part(kind: String, x: int, y: int, width: int, height: int) -> Dictionary:
	return {"type": kind, "x": x, "y": y, "width": width, "height": height, "fine_grid": true, "rotation": 0}

func _run() -> void:
	var square := _part("light_block", 0, 0, 8, 4)
	square.light_colour = "ac2093"
	var triangle := _part("light_wedge", 8, 0, 1, 1)
	triangle.light_colour = "36c92f"
	triangle.light_blinks = true
	var other_half := _part("retro_wedge", 8, 0, 1, 1)
	other_half.rotation = 2
	var station := _part("command_station", 0, 0, 4, 4)
	station.layer = "interior"
	var reactor := _part("reactor", 4, 0, 4, 4)
	reactor.layer = "interior"
	var engine := _part("engine", 0, 4, 4, 4)
	var parts: Array = [square, triangle, other_half, station, reactor, engine]
	assert(MODULES.validate(parts) == "", MODULES.validate(parts))
	assert(MODULES.has_blinking_lights(parts))
	var restored := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(parts)))
	assert(restored.size() == parts.size() and restored[0].light_colour == "ac2093" and restored[1].light_blinks)
	var art := MODULES.ship_light_art(restored, MODULES.bounds(restored).get_center(), 1.0)
	assert(art.size() == 2 and not art[0].blinks and art[1].blinks)
	assert(art[0].colour == Color("ac2093") and art[1].colour == Color("36c92f"))
	assert(art[0].faces[0].size() == 4 and art[1].faces[0].size() == 3)
	assert(art[0].halos[0].size.x > 4 * MODULES.FINE_CELL)
	assert(MODULES.light_phase(0.0) and not MODULES.light_phase(0.5) and MODULES.light_phase(1.0))
	var stretched := _part("light_wedge", 0, 0, 5, 3)
	assert(MODULES.validate([stretched], false) == "")
	stretched.light_blinks = "yes"
	assert("blink" in MODULES.validate([stretched], false))
	stretched.erase("light_blinks")
	stretched.light_colour = "not a colour"
	assert("colour" in MODULES.validate([stretched], false))
	# Exercise the drawing code through real CanvasItem draw notifications.
	var canvas := Node2D.new()
	root.add_child(canvas)
	canvas.draw.connect(func():
		MODULES.draw_part(canvas, square, Vector2(40, 40))
		MODULES.draw_ship_lights(canvas, art, 0.25)
		MODULES.draw_ship_lights(canvas, art, 0.75)
	)
	await process_frame
	assert(await _check_builder())
	var game := FLIGHT.instantiate()
	root.add_child(game)
	game._start_flight(GALAXY.create_map(728, 2), {}, {}, restored)
	assert(game.game_started and game.cached_ship_light_art.size() == 2)
	assert(game.cached_ship_light_art[1].blinks)
	await process_frame
	game.free()
	print("Ship light builder, flight, geometry, settings, and rendering checks passed.")
	quit()

func _check_builder() -> bool:
	var builder := BUILDER.new()
	root.add_child(builder)
	await process_frame
	assert(not builder.light_tools.visible)
	builder.palette_buttons.light_wedge.pressed.emit()
	assert(builder.light_tools.visible)
	builder.light_colour_picker.color = Color("fd8020")
	builder.light_pattern.select(1)
	builder.part_rotation = 1
	var start := Vector2i(4, 0)
	var end := Vector2i(6, 1)
	var origin: Vector2 = builder._grid_center()
	var spacing: float = builder._grid_spacing()
	builder._start_stretch(start, false, origin + Vector2(start) * spacing)
	builder._finish_stretch(origin + Vector2(end) * spacing)
	assert(builder.parts.size() == 1, builder.status)
	assert(builder.parts[0].rotation == 1 and MODULES.footprint(builder.parts[0]).size == Vector2i(3, 2))
	assert(builder.parts[0].light_colour == "fd8020" and builder.parts[0].light_blinks)
	builder._start_stretch(start, true, origin + (Vector2(start) + Vector2(0.25, 0.25)) * spacing)
	builder._finish_stretch(origin + Vector2(start - Vector2i.ONE) * spacing)
	assert(MODULES.footprint(builder.parts[0]).size == Vector2i(4, 3))
	assert(builder.parts[0].light_colour == "fd8020" and builder.parts[0].light_blinks)
	builder.select_button.button_pressed = true
	builder.marquee_active = true
	builder.marquee_start = start
	builder._finish_selection(origin + Vector2(end) * spacing)
	assert(builder.selected_parts.size() == 1 and builder.light_pattern.selected == 1)
	builder.light_pattern.item_selected.emit(0)
	assert(not builder.parts[0].light_blinks)
	builder._undo_edit()
	assert(builder.parts[0].light_blinks)
	builder.queue_free()
	await process_frame
	return true
