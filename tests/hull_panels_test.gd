extends SceneTree

const BUILDER := preload("res://scripts/ship_builder.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const PANELS := preload("res://scripts/hull_panels.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")

func _initialize() -> void:
	call_deferred("_run")

func _hull(x: int, y: int, width: int, height: int) -> Dictionary:
	return {"type": "retro_plain", "fine_grid": true, "x": x, "y": y, "width": width, "height": height, "rotation": 0}

func _run() -> void:
	var base := _hull(-3, -2, 8, 7)
	base.cell_paints = {"2,2": "aa7654"}
	base.cutouts = {"3,3": true}
	var design := [base.duplicate(true)]
	design[0][PANELS.FIELD] = 927
	var restored := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(design)))
	assert(PANELS.design_seed(restored) == 927)
	assert(PANELS.design_seed([base]) == 0)
	assert(PANELS.design_seed([{PANELS.FIELD: "927"}]) == 0)
	assert(PANELS.design_seed([{PANELS.FIELD: 12.5}]) == 0)
	assert(PANELS.design_style(restored) == PANELS.Style.STAGGERED)
	for bad_style in [-1, 5, 2.5, "3", INF]:
		assert(PANELS.design_style([{PANELS.FIELD: 927, PANELS.STYLE_FIELD: bad_style}]) == PANELS.Style.STAGGERED)
	var samples := {}
	assert(PANELS.STYLE_NAMES.size() == 5)
	for style in PANELS.STYLE_NAMES.size():
		var sample := PANELS.make_image(927, style).get_data()
		assert(sample == PANELS.make_image(927, style).get_data())
		assert(sample != PANELS.make_image(928, style).get_data())
		assert(not samples.has(sample.hex_encode().sha256_text()), "All five styles must be distinct at the same seed.")
		samples[sample.hex_encode().sha256_text()] = true
		for i in range(0, sample.size(), 3):
			assert(sample[i] > 0 and sample[i] == sample[i + 1] and sample[i] == sample[i + 2], "Panel pixels must be neutral grey, with no unfilled gaps.")

	var editor := MODULES.tiled_hull_mesh([base], Vector2.ZERO, 1.0, 927)
	var unchanged := MODULES.tiled_hull_mesh([base], Vector2.ZERO)
	var patterned := editor.surface_get_arrays(0)
	var plain := unchanged.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX, Mesh.ARRAY_COLOR]:
		assert(patterned[channel] == plain[channel], "Panel appearance must not change clipping, silhouette or paint.")
	assert(MODULES.hull_mesh_texture(unchanged) == MODULES.HULL_TEXTURES.retro_plain)
	assert(MODULES.hull_mesh_texture(editor) == PANELS.texture(927))
	assert(MODULES.hull_mesh_texture(editor) != PANELS.texture(928))

	# Adding hull can move the ship's framing origin, but not its texture coordinates.
	var extended := restored.duplicate(true)
	extended.append(_hull(5, -2, 4, 7))
	var flight := MODULES.tiled_hull_mesh(extended, MODULES.bounds(extended).get_center(), 0.7)
	assert(MODULES.hull_mesh_texture(flight) == PANELS.texture(927))
	var flight_uv: PackedVector2Array = flight.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var editor_uv: PackedVector2Array = patterned[Mesh.ARRAY_TEX_UV]
	var editor_vertices: PackedVector2Array = patterned[Mesh.ARRAY_VERTEX]
	for i in editor_uv.size():
		assert(editor_uv[i].is_equal_approx(flight_uv[i]))
		var offset := (editor_vertices[i] - editor_vertices[0]) / (MODULES.FINE_CELL * PANELS.PERIOD)
		assert((editor_uv[i] - editor_uv[0]).is_equal_approx(Vector2(offset.y, offset.x)), "Panel rows must run bow to stern.")

	var builder := BUILDER.new()
	builder.initial_parts = restored
	root.add_child(builder)
	await process_frame
	assert(builder.panel_button.button_pressed and not builder.reroll_panels_button.disabled)
	assert(builder.panel_style_picker.item_count == 5 and not builder.panel_style_picker.disabled)
	assert(not builder.has_unsaved_changes())
	assert(not builder.parts[0].has(PANELS.FIELD))
	var before: Array = builder.parts.duplicate(true)
	for style in range(1, PANELS.STYLE_NAMES.size()):
		builder.panel_style_picker.item_selected.emit(style)
		assert(builder.panel_style == style and builder.panel_seed == 927 and builder.has_unsaved_changes())
		assert(builder.parts == before, "Changing style must not edit the hull.")
		var saved := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(builder._packed_design())))
		assert(PANELS.design_style(saved) == style)
		var saved_mesh := MODULES.tiled_hull_mesh(saved, Vector2.ZERO)
		assert(MODULES.hull_mesh_texture(saved_mesh) == PANELS.texture(927, style))
		assert(MODULES.hull_mesh_texture(saved_mesh) != PANELS.texture(927))
		assert(saved_mesh.surface_get_arrays(0) == patterned, "Styles must sample the same hull and retain geometry, UVs and paint.")
	builder.reroll_panels_button.pressed.emit()
	assert(builder.panel_seed != 927 and builder.panel_style == PANELS.Style.SPINE and builder.has_unsaved_changes())
	assert(builder.parts == before, "Reroll must not edit the hull.")
	builder._undo_edit()
	assert(builder.panel_seed == 927 and builder.panel_style == PANELS.Style.SPINE)
	builder.panel_button.button_pressed = false
	assert(builder.panel_seed == 0 and builder.reroll_panels_button.disabled and builder.has_unsaved_changes())
	assert(builder.panel_style_picker.disabled)
	assert(PANELS.design_seed(builder._packed_design()) == 0 and not builder._packed_design()[0].has(PANELS.STYLE_FIELD))
	builder._undo_edit()
	assert(builder.panel_seed == 927 and builder.panel_button.button_pressed)
	assert(builder.panel_style_picker.selected == PANELS.Style.SPINE)
	for i in range(1, PANELS.STYLE_NAMES.size()):
		builder._undo_edit()
	assert(builder.panel_style_picker.selected == PANELS.Style.STAGGERED and not builder.has_unsaved_changes())
	print("Hull panels test passed.")
	quit()
