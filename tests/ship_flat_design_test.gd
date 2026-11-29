extends SceneTree

const BUILDER := preload("res://scripts/ship_builder.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")
const HULL_EDGES := preload("res://scripts/ship_hull_edges.gd")

func _initialize() -> void:
	call_deferred("_run")

func _part(kind: String, x: int, y: int, width: int, height: int) -> Dictionary:
	return {"type": kind, "fine_grid": true, "rotation": 0, "x": x, "y": y, "width": width, "height": height}

func _run() -> void:
	var hull := _part("retro_plain", 0, 0, 12, 8)
	hull.cell_paints = {"3,2": "aa7654"}
	var station := _part("command_station", 0, 0, 4, 4)
	station.layer = "interior"
	var expected := [hull, station]
	var legacy := expected.duplicate(true)
	legacy[0].visual_decks = [[_part("retro_wedge", 4, 0, 4, 4)], []]
	legacy[0].deck_cells = {"8,4": 2}
	var restored := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(legacy)))
	assert(restored == JSON.parse_string(JSON.stringify(expected)), "Only the original hull and equipment should survive height removal.")
	assert(legacy[0].has("visual_decks"), "Loading must not mutate the source design.")
	var builder := BUILDER.new()
	builder.initial_parts = legacy
	root.add_child(builder)
	await process_frame
	assert(builder.find_child("DeckHeight", true, false) == null)
	assert(builder._packed_design() == expected and not builder.has_unsaved_changes())
	builder._toggle_view()
	assert(builder.interior_view and builder.palette_buttons.command_station.visible)
	builder._toggle_view()
	assert(not builder.interior_view and builder.palette_buttons.retro_plain.visible)
	builder._delete_all_parts()
	assert(builder.parts.is_empty())
	builder._undo_edit()
	assert(builder._packed_design() == expected)
	_check_edge_bands()
	print("Flat ship design checks passed.")
	quit()

func _contains_point(polygons: Array, point: Vector2) -> bool:
	return polygons.any(func(polygon: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(point, polygon))

func _check_edge_bands() -> void:
	var hull := [_part("retro_plain", 0, 0, 4, 4), _part("retro_plain", 4, 0, 4, 4)]
	var bands := HULL_EDGES.hull_edge_bands(hull)
	var polygons := bands.map(func(band): return band.polygon)
	assert(not _contains_point(polygons, Vector2(3.45, 1.5)) and not _contains_point(polygons, Vector2(3.55, 1.5)), "Joined hull pieces must not show a band at their seam.")
	assert(_contains_point(polygons, Vector2(1.5, 3.4)) and _contains_point(polygons, Vector2(1.5, -0.4)))
	assert(not _contains_point(polygons, Vector2(1.5, 3.6)), "The inner edge shadow cannot bleed onto the grid.")
	var slope := HULL_EDGES.hull_edge_bands([_part("retro_wedge", 0, 0, 4, 4)])
	var slope_polygons := slope.map(func(band): return band.polygon)
	assert(_contains_point(slope_polygons, Vector2(0.8, 1.0)) and not _contains_point(slope_polygons, Vector2(1.0, 0.8)))
	for band in bands + slope:
		assert(not Geometry2D.triangulate_polygon(band.polygon).is_empty())
