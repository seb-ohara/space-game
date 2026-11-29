extends SceneTree

const BUILDER := preload("res://scripts/ship_builder.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")
const FIELD := MODULES.TRIANGLE_PAINTS

func _initialize() -> void:
	call_deferred("_run")

func _hull() -> Dictionary:
	return {"type": "retro_plain", "fine_grid": true, "x": 0, "y": 0, "width": 4, "height": 2,
		"rotation": 0, "cell_paints": {"0,0": "4080be"}}

func _mouse(builder: Control, cell: Vector2i, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = builder._grid_center() + Vector2(cell) * builder._grid_spacing()
	event.pressed = pressed
	root.push_input(event, true)

func _click(builder: Control, cell: Vector2i) -> void:
	_mouse(builder, cell, true)
	_mouse(builder, cell, false)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)

func _coloured_area(mesh: ArrayMesh, shade: Color) -> float:
	var data := mesh.surface_get_arrays(0)
	var vertices: PackedVector2Array = data[Mesh.ARRAY_VERTEX]
	var colours: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var area := 0.0
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		if not colours[a].is_equal_approx(shade):
			continue
		var b := indices[i + 1]
		var c := indices[i + 2]
		area += absf((vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])) * 0.5
	return area

func _run() -> void:
	var builder := BUILDER.new()
	builder.initial_parts = [_hull()]
	root.add_child(builder)
	await process_frame
	assert(builder.triangle_paint_button.disabled)
	builder.paint_button.button_pressed = true
	assert(not builder.triangle_paint_button.disabled and not builder.triangle_paint_button.button_pressed)
	_key(KEY_R)
	assert(builder.triangle_paint_corner == 0, "Rotate only changes the brush when Triangle is on.")
	builder.triangle_paint_button.button_pressed = true
	for corner in [1, 2, 3, 0]:
		_key(KEY_R)
		assert(builder.triangle_paint_corner == corner)
	builder.paint_picker.color = Color("cf432c")
	builder.symmetry_button.button_pressed = true
	_click(builder, Vector2i.ZERO)
	var hull: Dictionary = builder.parts[0]
	assert(hull[FIELD]["0,0"] == ["cf432c", "", "", "cf432c"])
	assert(hull[FIELD]["3,0"] == ["cf432c", "cf432c", "", ""])
	assert(hull.cell_paints["0,0"] == "4080be", "Triangle paint should preserve the underlying square colour.")
	assert(MODULES.occupied_rows(hull) == MODULES.occupied_rows(_hull()), "Only paint should change.")

	var design := builder._packed_design()
	var saved := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(design)))
	assert(saved.size() == 1 and saved[0][FIELD] == hull[FIELD])
	var mesh := MODULES.tiled_hull_mesh(saved, Vector2.ZERO, 1.0, 927)
	var cell_area := MODULES.FINE_CELL * MODULES.FINE_CELL
	assert(is_equal_approx(_coloured_area(mesh, Color("cf432c")), cell_area))
	assert(is_equal_approx(_coloured_area(mesh, Color("4080be")), cell_area * 0.5))
	assert(MODULES.hull_mesh_texture(mesh) != MODULES.HULL_TEXTURES.retro_plain)

	var resized := _hull()
	resized.width = 2
	MODULES.copy_cutouts(hull, resized)
	assert(resized[FIELD].keys() == ["0,0"])
	var mirrored := builder._mirrored_part(hull)
	assert(mirrored[FIELD] == hull[FIELD])
	MODULES.remove_block(resized, Vector2i.ZERO)
	assert(not resized.has(FIELD))
	assert(MODULES.validate([resized], false, false).is_empty())
	var invalid := hull.duplicate(true)
	invalid[FIELD]["0,0"] = ["not a colour", "", "", ""]
	assert(not MODULES.validate([invalid], false, false).is_empty())

	builder.symmetry_button.button_pressed = false
	_key(KEY_R)
	_key(KEY_R) # Bottom-right, complementary to upper-left.
	builder.paint_picker.color = Color("51ae72")
	_click(builder, Vector2i.ZERO)
	assert(hull[FIELD]["0,0"] == ["cf432c", "51ae72", "51ae72", "cf432c"])
	builder.triangle_paint_button.button_pressed = false
	_click(builder, Vector2i.ZERO)
	assert(not hull[FIELD].has("0,0") and hull.cell_paints["0,0"] == "51ae72")
	builder._undo_edit()
	assert(builder.parts[0][FIELD]["0,0"] == ["cf432c", "51ae72", "51ae72", "cf432c"])

	var left := _hull()
	left.width = 2
	left.cutouts = {"1,0": true}
	var right := _hull()
	right.x = 2
	right.width = 2
	builder.parts = [left, right]
	var before: Array = builder.parts.duplicate(true)
	builder.triangle_paint_button.button_pressed = true
	_key(KEY_R)
	_key(KEY_R)
	var end := Vector2i(3, 1)
	_mouse(builder, Vector2i.ZERO, true)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = builder._grid_center() + Vector2(end) * builder._grid_spacing()
	root.push_input(motion, true)
	assert(builder._triangle_paint_bounds() == Rect2i(0, 0, 4, 2) and builder.parts == before)
	_mouse(builder, end, false)
	assert(not builder.triangle_paint_drag and builder.parts.size() == 2)
	assert(left[FIELD]["0,1"] is Dictionary and right[FIELD]["1,0"] is Dictionary)
	saved = LIBRARY.restore_design(JSON.parse_string(JSON.stringify(builder._packed_design())))
	assert(saved.size() == 2)
	mesh = MODULES.tiled_hull_mesh(saved, Vector2.ZERO)
	assert(is_equal_approx(_coloured_area(mesh, Color("51ae72")), 3.0 * cell_area), "A 4×2 rectangle fits four slots of paint minus the cutout.")

	# A newer half-slot stamp still clips correctly over a dragged diagonal.
	builder.paint_picker.color = Color("cf432c")
	_click(builder, Vector2i(3, 0))
	mesh = MODULES.tiled_hull_mesh(builder.parts, Vector2.ZERO)
	assert(is_equal_approx(_coloured_area(mesh, Color("cf432c")), 0.5 * cell_area))
	builder._undo_edit()
	builder._undo_edit()
	assert(builder.parts == before, "The entire drag must undo as one paint edit.")
	print("Hull triangle paint checks passed.")
	quit()
