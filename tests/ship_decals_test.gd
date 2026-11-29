extends SceneTree

const BUILDER := preload("res://scripts/ship_builder.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")
const EDITOR := preload("res://scripts/ship_decal_editor.gd")
const PIXELS := preload("res://scripts/ship_decal_pixels.gd")
const FIELD := PIXELS.FIELD
const SIDE := PIXELS.SIDE
const RED := Color("f93243")
const BLUE := Color("1a4cee")

func _initialize() -> void:
	_run.call_deferred()

func _hull(x: int, y: int, width := 1, height := 1, kind := "retro_plain") -> Dictionary:
	return {"type": kind, "x": x, "y": y, "width": width, "height": height, "rotation": 0, "fine_grid": true}

func _pixel(part: Dictionary, tile: String, x: int, y: int) -> Color:
	return PIXELS.decode(part.get(FIELD, {}).get(tile, "")).get_pixel(x, y)

func _point(builder: Control, pixel: Vector2) -> Vector2:
	return builder._grid_center() + (pixel / SIDE - Vector2.ONE * 0.5) * builder._grid_spacing()

func _mouse(builder: Control, pixel: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = _point(builder, pixel)
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)

func _motion(builder: Control, pixel: Vector2) -> void:
	var drag := InputEventMouseMotion.new()
	drag.position = _point(builder, pixel)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)

func _exercise_surface() -> void:
	var hull := _hull(-2, 0, 4, 1)
	var separate := _hull(3, 0)
	var edit := EDITOR.new([hull, separate])
	# A one-pixel barrier divides a cell, not just an entire hull block.
	assert(edit.stroke(Vector2(0.5, 0.5), Vector2(0.5, SIDE - 0.5), 1, RED, false))
	assert(edit.fill(Vector2i(-1, 4), BLUE, false))
	assert(_pixel(hull, "0,0", 1, 4).is_equal_approx(BLUE))
	assert(_pixel(hull, "2,0", 0, 4).is_equal_approx(RED))
	assert(_pixel(hull, "2,0", 1, 4).a == 0.0 and not hull[FIELD].has("3,0"))
	assert(not separate.has(FIELD))
	assert(edit.fill(Vector2i(SIDE - 1, 4), BLUE, true))
	assert(_pixel(hull, "3,0", 1, 4).is_equal_approx(BLUE) and separate.has(FIELD))
	assert(not edit.fill(Vector2i(SIDE - 1, 4), BLUE, false))
	var resized := _hull(-3, 0, 5, 1)
	MODULES.copy_cutouts(hull, resized)
	assert(_pixel(resized, "3,0", 0, 4).is_equal_approx(RED))
	var mirror := _hull(2, 0, 4, 1)
	MODULES.copy_cutouts(hull, mirror, true)
	assert(_pixel(mirror, "1,0", SIDE - 1, 4).is_equal_approx(RED))
	MODULES.remove_block(resized, Vector2i.ZERO)
	assert(not resized[FIELD].has("3,0"))
	assert(MODULES.validate([resized], false, false, false) == "")
	resized[FIELD]["3,0"] = "ff0000ff"
	assert(MODULES.validate([resized], false, false, false).contains("decal location"))
	var wedge := _hull(0, 0, 1, 1, "retro_wedge")
	var window := _hull(1, 0, 1, 1, "window")
	var shaped := EDITOR.new([wedge, window])
	var polygon := MODULES.decal_outline(wedge, Vector2.ZERO, 1.0)
	var painted := 0
	for x in SIDE:
		for y in SIDE:
			var point := Vector2(x + 0.5, y + 0.5)
			var inside := Geometry2D.is_point_in_polygon(point / SIDE - Vector2.ONE * 0.5, polygon)
			assert(shaped.stroke(point, point, 1, RED, false) == inside)
			if inside:
				painted += 1
	assert(painted > 0 and painted < SIDE * SIDE)
	assert(not shaped.stroke(Vector2(SIDE + 2, 4), Vector2(SIDE + 2, 4), 1, RED, false))

func _exercise_circle() -> void:
	var panel := _hull(-3, -2, 10, 5)
	var edit := EDITOR.new([panel])
	var center := Vector2(-14.5, 8.5)
	var edge := center + Vector2(11, 0)
	assert(not edit.circle(center, center, 1, RED, true))
	assert(edit.stroke(center, center, 1, BLUE, false))
	assert(edit.circle(center, edge, 2, RED, true))
	for pixel in [Vector2i(-4, 8), Vector2i(-15, -3), Vector2i(-26, 8), Vector2i(-15, 19)]:
		assert(edit.sample(pixel).is_equal_approx(RED))
		assert(edit.sample(EDITOR.mirror_pixel(pixel)).is_equal_approx(RED))
	assert(edit.sample(Vector2i(center.floor())).is_equal_approx(BLUE))
	assert(edit.sample(Vector2i(-15, 9)).a == 0.0)
	assert(edit.sample(Vector2i(-3, 8)).a == 0.0)
	assert(edit.circle(center, edge, EDITOR.MAX_DIAMETER, RED, false))
	assert(edit.sample(Vector2i(center.floor())).is_equal_approx(BLUE), "A wide outline must not fill the centre.")

	var strip := _hull(-160, 0, 320, 1)
	var large := EDITOR.new([strip])
	center = Vector2(0.5, 8.5)
	assert(large.circle(center, center + Vector2(4000, 0), 1, RED, false))
	assert(large.sample(Vector2i(-2500, 8)).is_equal_approx(RED))
	assert(large.sample(Vector2i(2499, 8)).is_equal_approx(RED))
	assert(large.sample(Vector2i(-2501, 8)).a == 0.0)
	assert(large.sample(Vector2i(2500, 8)).a == 0.0)
	assert(large.sample(Vector2i.ZERO).a == 0.0)
	assert(strip[FIELD].size() < 10, "Only the portions of the ring on the hull should be stored.")

func _check_stitched_edges() -> void:
	var a := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var b := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	a.fill_rect(Rect2i(0, 4, SIDE, 4), RED)
	b.fill_rect(Rect2i(0, 4, SIDE, 4), BLUE)
	var tiles := {"15,0": PIXELS.encode(a), "16,0": PIXELS.encode(b)}
	var span := Vector2i(17, 1)
	var left := Rect2i(15 * SIDE, 0, SIDE, SIDE)
	var right := Rect2i(16 * SIDE, 0, SIDE, SIDE)
	var left_image := PIXELS.chunk_image(left, tiles, span)
	var right_image := PIXELS.chunk_image(right, tiles, span)
	var y := 5 + PIXELS.GUTTER
	# Both textures must see the same two pixels when filtering at their shared edge.
	assert(left_image.get_pixel(SIDE, y).is_equal_approx(RED))
	assert(left_image.get_pixel(SIDE + 1, y).is_equal_approx(BLUE))
	assert(right_image.get_pixel(0, y).is_equal_approx(RED))
	assert(right_image.get_pixel(1, y).is_equal_approx(BLUE))
	assert(right_image.get_pixel(SIDE + 1, y).is_equal_approx(BLUE), "Clamp paint at the part boundary.")
	var transparent := left_image.get_pixel(6, 3 + PIXELS.GUTTER)
	assert(transparent.a == 0.0 and is_equal_approx(transparent.r, RED.r), "Transparent pixels next to paint must not filter in black.")
	var regions := PIXELS.render_regions(tiles, span)
	assert(regions.size() == 2 and regions[0].texture.get_size() == Vector2(SIDE + 2, SIDE + 2))

func _run() -> void:
	_exercise_surface()
	_exercise_circle()
	_check_stitched_edges()
	var panel := _hull(0, 0, 12, 8)
	assert(EDITOR.new([panel]).fill(Vector2i(4, 4), RED, false))
	var regions := PIXELS.tile_regions(panel[FIELD])
	assert(regions.size() == 1 and regions[0].rect == Rect2i(0, 0, 12, 8))
	assert(PIXELS.tile_regions(panel[FIELD]) == regions)
	assert(EDITOR.new([panel]).stroke(Vector2(4.5, 4.5), Vector2(4.5, 4.5), 1, BLUE, false))
	assert(PIXELS.tile_regions(panel[FIELD]).size() > 1)
	var large := _hull(-160, 0, 320, 1)
	var wide := EDITOR.new([large])
	var center := Vector2(0, 8)
	assert(wide.stroke(center, center, BUILDER.DECAL_MAX_SIZE, RED, false))
	assert(wide.sample(Vector2i(center) - Vector2i(2500, 0)).is_equal_approx(RED))
	assert(wide.sample(Vector2i(center) + Vector2i(2499, 0)).is_equal_approx(RED))
	assert(wide.sample(Vector2i(center) + Vector2i(2500, 0)).a == 0.0)
	assert(wide.stroke(center, center, BUILDER.DECAL_MAX_SIZE, EDITOR.BLANK, false))
	assert(not large.has(FIELD))
	var builder := BUILDER.new()
	builder.initial_parts = [_hull(0, 0, 6, 6)]
	builder.initial_parts[0].paint = "556677"
	root.add_child(builder)
	await process_frame
	builder.decal_button.button_pressed = true
	assert(builder.decal_panel.visible and not builder.palette_scroll.visible)
	assert(builder.decal_size.max_value == 5000)
	assert(builder.decal_swatches.get_child_count() == 12)
	var chip: Button = builder.decal_swatches.get_child(0)
	chip.pressed.emit()
	assert(builder.decal_colour.color.to_html(false) == "edf3f7")
	builder.decal_custom.assign([BLUE])
	builder.decal_palette.select(BUILDER.DECAL_PALETTES.size())
	builder._refresh_decal_swatches()
	builder.decal_swatches.get_child(0).pressed.emit()
	assert(builder.decal_colour.color.is_equal_approx(BLUE))
	builder.decal_size.value = 1
	builder.decal_colour.color = RED
	builder.symmetry_button.button_pressed = true
	var first := Vector2(4.5, 8.5)
	var last := Vector2(SIDE + 3.5, 8.5)
	_mouse(builder, first, MOUSE_BUTTON_LEFT, true)
	_motion(builder, last)
	_mouse(builder, last, MOUSE_BUTTON_LEFT, false)
	assert(builder.undo_history.size() == 1)
	assert(builder.parts.size() == 1 and builder.parts[0].paint == "556677")
	for x in range(4, SIDE + 4):
		assert(_pixel(builder.parts[0], "%d,0" % (x / SIDE), x % SIDE, 8).is_equal_approx(RED))
	var reflected := EDITOR.mirror_pixel(Vector2i(4, 8))
	assert(_pixel(builder.parts[0], "%d,0" % (reflected.x / SIDE), reflected.x % SIDE, 8).is_equal_approx(RED))
	await process_frame
	_mouse(builder, first, MOUSE_BUTTON_RIGHT, true)
	_mouse(builder, first, MOUSE_BUTTON_RIGHT, false)
	assert(_pixel(builder.parts[0], "0,0", 4, 8).a == 0.0)
	assert(builder.parts.size() == 1 and builder.parts[0].paint == "556677")
	builder._undo_edit()
	assert(_pixel(builder.parts[0], "0,0", 4, 8).is_equal_approx(RED))
	builder.symmetry_button.button_pressed = false
	builder.decal_colour.color = BLUE
	builder._set_decal_tool(BUILDER.DecalTool.LINE)
	var line_start := Vector2(4.5, 25.5)
	var line_end := Vector2(44.5, 25.5)
	_mouse(builder, line_start, MOUSE_BUTTON_LEFT, true)
	_motion(builder, Vector2(24.5, 31.5))
	_motion(builder, line_end)
	assert(builder.decal_shape_start.is_finite() and builder.decal_shape_end.is_finite())
	assert(_pixel(builder.parts[0], "1,1", 8, 9).a == 0.0, "A preview must not change paint before release.")
	await process_frame
	_mouse(builder, line_end, MOUSE_BUTTON_LEFT, false)
	assert(_pixel(builder.parts[0], "1,1", 8, 9).is_equal_approx(BLUE))
	assert(_pixel(builder.parts[0], "1,1", 8, 15).a == 0.0, "Paint the final straight path, not the pointer trail.")
	assert(builder.undo_history.size() == 2)
	builder._set_decal_tool(BUILDER.DecalTool.PICKER)
	builder.decal_colour.color = RED
	_mouse(builder, line_start, MOUSE_BUTTON_LEFT, true)
	_mouse(builder, line_start, MOUSE_BUTTON_LEFT, false)
	assert(builder.decal_colour.color.is_equal_approx(BLUE) and builder.undo_history.size() == 2)
	builder._set_decal_tool(BUILDER.DecalTool.RECTANGLE)
	_mouse(builder, Vector2(4.5, 40.5), MOUSE_BUTTON_LEFT, true)
	_motion(builder, Vector2(12.5, 46.5))
	_mouse(builder, Vector2(12.5, 46.5), MOUSE_BUTTON_LEFT, false)
	assert(_pixel(builder.parts[0], "0,2", 4, 11).is_equal_approx(BLUE))
	assert(_pixel(builder.parts[0], "0,2", 8, 11).a == 0.0)
	builder._undo_edit()
	assert(not builder.parts[0][FIELD].has("0,2"))
	var circle_buttons := builder.decal_tools.find_children("*", "Button", true, false).filter(func(button: Button) -> bool: return button.text == "Circle")
	assert(circle_buttons.size() == 1)
	var circle_button: Button = circle_buttons[0]
	circle_button.pressed.emit()
	assert(builder.decal_tool == BUILDER.DecalTool.CIRCLE)
	var circle_center := Vector2(28.5, 43.5)
	var circle_edge := circle_center + Vector2(10.5, 0)
	var before_circle: Dictionary = builder.parts[0][FIELD].duplicate()
	_mouse(builder, circle_center, MOUSE_BUTTON_LEFT, true)
	_motion(builder, circle_edge)
	await process_frame
	assert(builder.parts[0][FIELD] == before_circle, "A circle preview must not change paint before release.")
	_mouse(builder, circle_edge, MOUSE_BUTTON_LEFT, false)
	assert(_pixel(builder.parts[0], "2,2", 6, 11).is_equal_approx(BLUE))
	assert(_pixel(builder.parts[0], "1,2", 12, 11).a == 0.0)
	builder._undo_edit()
	assert(builder.parts[0][FIELD] == before_circle)
	var reloaded := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(builder._packed_design())))
	assert(_pixel(reloaded[0], "0,0", 4, 8).is_equal_approx(RED))
	builder._toggle_view()
	assert(not builder.decal_mode and builder.decal_button.disabled)
	builder.queue_free()
	await process_frame
	print("Ship decal checks passed")
	quit()
