extends SceneTree

const BUILDER := preload("res://scripts/ship_builder.gd")

func _initialize() -> void:
	call_deferred("_run")

func _settle() -> void:
	await process_frame
	await process_frame

func _check_frames(builder: Control) -> void:
	var grid: Rect2 = builder._grid_viewport()
	assert(grid.size.x > 270 and grid.size.y > 180, "The canvas must remain usable: %s" % grid)
	assert(builder.header.get_rect().end.y < builder.toolbar.position.y)
	assert(builder.toolbar.get_rect().end.y < grid.position.y)
	assert(builder.sidebar.get_rect().end.x < grid.position.x)
	assert(grid.end.y < builder.footer.position.y)
	assert(builder.footer.get_rect().end.y <= builder.size.y)
	if builder.inspector.visible:
		assert(grid.end.x < builder.inspector.position.x)

func _run() -> void:
	var frame := Control.new()
	frame.size = Vector2(1440, 900)
	root.add_child(frame)
	var builder := BUILDER.new()
	builder.initial_parts = [{"type": "retro_plain", "fine_grid": true, "x": 0, "y": 0, "width": 4, "height": 4, "rotation": 0}]
	frame.add_child(builder)
	await _settle()
	_check_frames(builder)
	assert(builder.inspector.visible and not builder.inspector.reason.text.is_empty())
	assert(builder.inspector.readout[1].text == "2.0 m")
	assert(builder.exterior_button.button_pressed and builder.build_button.button_pressed)

	builder.palette_search.text = "window"
	builder.palette_search.text_changed.emit("window")
	assert(builder.palette_buttons.window.visible and not builder.palette_buttons.retro_plain.visible)
	builder.palette_search.text_submitted.emit("window")
	assert(builder.selected_type == "window" and not builder.circle_button.visible)
	builder.palette_search.text = "does not exist"
	builder.palette_search.text_changed.emit(builder.palette_search.text)
	assert(builder.palette_empty.visible)
	builder.interior_button.pressed.emit()
	assert(builder.interior_view and builder.palette_search.text.is_empty())
	assert(builder.palette_buttons.reactor.visible and not builder.palette_buttons.window.visible)
	builder.exterior_button.pressed.emit()
	assert(not builder.interior_view and builder.circle_button.visible)

	var old_width: float = builder._grid_viewport().size.x
	builder.stats_button.button_pressed = false
	assert(not builder.inspector.visible and builder._grid_viewport().size.x > old_width)
	builder.stats_button.button_pressed = true
	assert(builder.inspector.visible)
	frame.size = Vector2(860, 570)
	await _settle()
	_check_frames(builder)

	builder.paint_button.button_pressed = true
	assert(not builder.build_button.button_pressed and builder.paint_controls.is_visible_in_tree())
	assert(not builder.circle_button.visible)
	builder.decal_button.button_pressed = true
	assert(builder.decal_panel.is_visible_in_tree() and not builder.palette_search.is_visible_in_tree())
	assert(not builder.paint_button.button_pressed)
	await _settle()
	assert(builder.decal_tools.get_combined_minimum_size().x <= builder.decal_panel.size.x, "Decal tools must fit in the compact sidebar.")
	builder.build_button.pressed.emit()
	assert(builder.build_button.button_pressed and not builder.decal_mode and builder.palette_search.is_visible_in_tree())
	builder.delete_all.pressed.emit()
	assert(builder.clear_dialog.visible and builder.parts.size() == 1)
	builder.request_close()
	assert(not builder.clear_dialog.visible and builder.parts.size() == 1)
	builder.stats_button.button_pressed = false
	frame.size = Vector2(720, 520)
	await _settle()
	_check_frames(builder)
	assert(builder.tools.get_line_count() > 1, "Toolbar groups should wrap rather than overlap the canvas.")
	print("Ship builder UI checks passed.")
	quit()
