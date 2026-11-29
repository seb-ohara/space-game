extends SceneTree

const FLIGHT := preload("res://main.tscn")
const GALAXY := preload("res://scripts/galaxy_generator.gd")
const STATE := preload("res://scripts/ships/ship_state.gd")
const STEP := 1.0 / 60.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var layout := GALAXY.create_map(7419, 1000)
	var origin: Vector2 = layout.systems[0].center + GALAXY.starter_offset(GALAXY.VERSION)
	var game := FLIGHT.instantiate()
	root.add_child(game)
	game._start_flight(layout, {}, {"active_ship": 0, "world_origin": origin, "fleet": [_ship(Vector2.ZERO), _ship(Vector2(550, 0))]})
	game._set_simulation_rate(0)
	game.set_process(false)
	assert(game.solar_system.contents_by_system.keys() == [0])
	assert(game.asteroid_system == 0)
	game._set_camera_zoom(game._minimum_camera_zoom())
	game._redraw_flight()
	assert(game.solar_system.visible_orbiters.keys() == [0])
	var old_planet: Control = game.solar_system.visible_orbiters[0][0].visual
	var first_rock: Dictionary = game.asteroids[0]
	var deposit: String = first_rock.id
	var remaining: int = first_rock.iron - 1
	assert(game._extract_ore(deposit, 1) == 1)
	var escort: Dictionary = game.fleet[1]
	var start: PackedFloat64Array = escort.galaxy_position.duplicate()
	assert(game._submit_fleet_order(1, "move", STATE.absolute(start, Vector2(0, -2000))))

	_press(game, KEY_M)
	assert(game._galaxy_map_open() and not game.galaxy_map.suggestions_panel.visible and game.galaxy_map.suggestions.item_count == 0)
	assert(not game.visible and not game.flight_hud_layer.visible, "Do not render flight behind the opaque map")
	assert(game.galaxy_map.chart.current == 0 and game.galaxy_map.jump.disabled and not game.galaxy_map.system_summary.visible)
	assert(game.solar_system.contents_by_system.keys() == [0])
	_press(game, KEY_ESCAPE)
	assert(not game._galaxy_map_open() and not is_instance_valid(game.settings_layer))
	assert(game.visible and game.flight_hud_layer.visible)
	_press(game, KEY_M)
	await process_frame
	await process_frame
	var chart: Control = game.galaxy_map.chart
	assert(chart.cloud.visible and chart.cloud.configured and chart.cloud_display.visible and chart.clip_contents)
	assert(chart.cloud.atmosphere.get_shader_parameter("atlas_detail"))
	assert(maxi(chart.cloud_cache.size.x, chart.cloud_cache.size.y) <= chart.CLOUD_MOTION_PIXELS)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var texture_image: Image = chart.cloud_cache.get_texture().get_image()
		var core: Vector2 = chart.cloud_space.transform * (chart.cloud.position + chart.cloud.size * 0.5)
		assert(texture_image.get_pixelv(Vector2i(core)).get_luminance() > 0.2, "The offscreen cache must contain the rendered galaxy")
		var screen_point: Vector2 = chart.cloud_display.position + core / Vector2(texture_image.get_size()) * chart.cloud_display.size
		var viewport_texture := root.get_texture()
		await RenderingServer.frame_post_draw
		var frame := viewport_texture.get_image()
		var frame_core := Vector2i(root.get_stretch_transform() * (screen_point + Vector2(35.0, 22.0)))
		chart.cloud_display.hide()
		await RenderingServer.frame_post_draw
		var frame_without_cloud := viewport_texture.get_image()
		chart.cloud_display.show()
		assert(frame.get_pixelv(frame_core).get_luminance() > frame_without_cloud.get_pixelv(frame_core).get_luminance() + 0.1,
			"The cache must composite onto the visible chart")
		var motion_size: Vector2i = chart.cloud_cache.size
		await create_timer(chart.CLOUD_SETTLE_SECONDS + 0.04).timeout
		assert(chart.cloud_cache.size.x >= motion_size.x and chart.cloud_cache.size.x <= chart.CLOUD_DETAIL_PIXELS)
	assert(chart.get_global_rect().is_equal_approx(chart.get_viewport_rect()), "The chart canvas must reach all four viewport edges")
	assert(game.galaxy_map.current_label.text == "Current system: %s" % layout.systems[0].name)
	var fit_camera: Transform2D = chart._layout_points()
	var fit_dot_radius: float = chart.dot_radius
	var hover := InputEventMouseMotion.new()
	hover.position = fit_camera * layout.systems[0].center
	chart._gui_input(hover)
	assert(chart.hovered == 0)
	var label_area := Rect2(Vector2.ZERO, chart.size)
	var label_points := PackedVector2Array([chart.size * Vector2(0.26, 0.40), chart.size * Vector2(0.68, 0.60)])
	var label_indices := PackedInt32Array([0, 1])
	var overview_labels: Array[Dictionary] = chart._layout_system_labels(label_points, label_indices, label_area, 2.0)
	assert(overview_labels.size() == 1 and overview_labels[0].text == layout.systems[0].name and overview_labels[0].highlight)
	chart.reset_pointer()
	assert(chart._layout_system_labels(label_points, label_indices, label_area, 2.0).is_empty())
	var red: Color = chart._system_marker_color({"kind": GALAXY.BodyKind.RED_DWARF})
	var blue: Color = chart._system_marker_color({"kind": GALAXY.BodyKind.BLUE_GIANT})
	assert(red.r > red.b + 0.5 and blue.b > blue.r + 0.4)
	var cloud_size: Vector2 = chart.cloud_display.size
	var baked_camera: Transform2D = chart.cloud_cached_camera
	var pointer := chart.size * Vector2(0.68, 0.35)
	var under_pointer := fit_camera.affine_inverse() * pointer
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.position = pointer
	wheel.pressed = true
	chart._gui_input(wheel)
	assert(chart.zoom > 1.0 and chart.cloud_display.size.x > cloud_size.x)
	assert(chart.cloud_cached_camera == baked_camera, "A small zoom should reuse the existing padded texture")
	var zoom_camera: Transform2D = chart._layout_points()
	assert((zoom_camera * under_pointer).distance_to(pointer) < 0.01, "Zoom stays anchored under the pointer")
	var drag := InputEventMouseButton.new()
	drag.button_index = MOUSE_BUTTON_LEFT
	drag.position = pointer
	drag.pressed = true
	chart._gui_input(drag)
	var motion := InputEventMouseMotion.new()
	motion.position = pointer + Vector2(35, 15)
	var old_cloud_position: Vector2 = chart.cloud_display.position
	chart._gui_input(motion)
	drag.position = motion.position
	drag.pressed = false
	chart._gui_input(drag)
	assert(chart.selected == -1 and chart.cloud_display.position.distance_to(old_cloud_position + Vector2(35, 15)) < 0.01)
	assert(chart.cloud_cached_camera == baked_camera, "Panning within the cache margin must not rerender the shader")
	chart.zoom_at(12.49 / chart.zoom, chart.size * 0.5)
	chart.reset_pointer()
	assert(chart._layout_system_labels(label_points, label_indices, label_area, chart.dot_radius).is_empty(), "No automatic names at 1,249%")
	chart.zoom_at(12.5 / chart.zoom, chart.size * 0.5)
	assert(is_equal_approx(chart.zoom, 12.5))
	var zoomed_labels: Array[Dictionary] = chart._layout_system_labels(label_points, label_indices, label_area, chart.dot_radius)
	assert(zoomed_labels.size() == 2 and zoomed_labels[1].text == layout.systems[1].name)
	assert(not zoomed_labels[0].rect.intersects(zoomed_labels[1].rect))
	var label_dot_radius: float = chart.dot_radius
	assert(label_dot_radius > fit_dot_radius * 2.0)
	chart.zoom_at(100.0, chart.size * 0.5)
	assert(chart.zoom == 25.0 and chart.dot_radius > label_dot_radius)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	var before_key_pan: Vector2 = chart.focus_point
	game.galaxy_map._process(0.03)
	assert(chart.focus_point.x > before_key_pan.x)
	game.galaxy_map.search.grab_focus()
	var before_typing: Vector2 = chart.focus_point
	game.galaxy_map._process(0.03)
	assert(chart.focus_point == before_typing, "WASD must not pan while typing in search")
	var release := key.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	chart.fit()
	assert(chart._layout_points().is_equal_approx(fit_camera) and chart.cloud_display.size.is_equal_approx(cloud_size))
	assert(game.solar_system.contents_by_system.keys() == [0], "Map browsing must never load remote worlds")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = chart._layout_points() * layout.systems[1].center
	chart._gui_input(click)
	click.pressed = false
	chart._gui_input(click)
	assert(chart.selected >= 0 and chart.selected != 0)
	var summary: PanelContainer = game.galaxy_map.system_summary
	var selected_star: Dictionary = layout.systems[chart.selected]
	assert(summary.visible and summary.title.text == selected_star.name)
	var contents := GALAXY.form_system(layout.seed, selected_star, layout.generator_version)
	assert(not contents.planets.is_empty() and not contents.belts.is_empty(), "The selected fixture should cover both planets and asteroid fields")
	var rows := PackedStringArray()
	for row in summary.rows.get_children():
		if row is Label:
			rows.append(row.text)
	assert(selected_star.stage in rows)
	assert("WORLDS  ·  %d" % contents.planets.size() in rows)
	for index in contents.planets.size():
		assert(GALAXY.planet_name(selected_star.name, index) in rows)
	assert("ASTEROID FIELDS  ·  %d" % contents.belts.size() in rows)
	for index in contents.belts.size():
		assert("Field %d  ·  %s" % [index + 1, contents.belts[index].origin] in rows)
	assert(game.solar_system.contents_by_system.keys() == [0] and game.solar_system.visible_orbiters.keys() == [0])
	await process_frame
	assert(game.galaxy_map.summary_slot.get_global_rect().encloses(summary.get_global_rect()), "The summary must stay between the search and flight controls")
	assert(summary.scroll.size.y > 100.0, "The summary must give its rows usable scroll space")
	var zoom_before_panel_wheel: float = chart.zoom
	wheel.position = summary.scroll.get_global_rect().get_center()
	wheel.global_position = wheel.position
	root.push_input(wheel, true)
	var wheel_release := wheel.duplicate() as InputEventMouseButton
	wheel_release.pressed = false
	root.push_input(wheel_release, true)
	assert(chart.zoom == zoom_before_panel_wheel, "Scrolling the summary must not zoom the chart")
	click.position = summary.dismiss.get_global_rect().get_center()
	click.global_position = click.position
	click.pressed = true
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	var panel_hover := InputEventMouseMotion.new()
	panel_hover.position = click.position
	panel_hover.global_position = click.position
	root.push_input(panel_hover, true)
	root.push_input(click, true)
	var dismiss_release := click.duplicate() as InputEventMouseButton
	dismiss_release.pressed = false
	dismiss_release.button_mask = 0
	root.push_input(dismiss_release, true)
	assert(not summary.visible and chart.selected >= 0, "Hiding the summary should leave the jump target selected")
	# Autocomplete offers a short list and ranks exact names first.
	game.galaxy_map.search.grab_focus()
	game.galaxy_map.search.text = layout.systems[1].name
	game.galaxy_map.search.text_changed.emit(game.galaxy_map.search.text)
	assert(game.galaxy_map.suggestions_panel.visible and game.galaxy_map.suggestions.item_count <= 7)
	game.galaxy_map.search.text_submitted.emit(game.galaxy_map.search.text)
	assert(chart.selected == 1 and not game.galaxy_map.jump.disabled and not game.galaxy_map.suggestions_panel.visible)
	assert(summary.visible and summary.title.text == layout.systems[1].name)
	game.galaxy_map.search.grab_focus()
	game.galaxy_map.search.text = layout.systems[2].name
	game.galaxy_map.search.text_changed.emit(game.galaxy_map.search.text)
	await process_frame
	await process_frame
	var list: ItemList = game.galaxy_map.suggestions
	var suggestion_click := InputEventMouseButton.new()
	suggestion_click.button_index = MOUSE_BUTTON_LEFT
	suggestion_click.pressed = true
	suggestion_click.button_mask = MOUSE_BUTTON_MASK_LEFT
	var item_point: Vector2 = list.get_item_rect(0).get_center()
	suggestion_click.position = list.get_global_transform_with_canvas() * item_point
	suggestion_click.global_position = suggestion_click.position
	var suggestion_hover := InputEventMouseMotion.new()
	suggestion_hover.position = suggestion_click.position
	suggestion_hover.global_position = suggestion_click.global_position
	root.push_input(suggestion_hover, true)
	root.push_input(suggestion_click, true)
	var suggestion_release := suggestion_click.duplicate() as InputEventMouseButton
	suggestion_release.pressed = false
	suggestion_release.button_mask = 0
	root.push_input(suggestion_release, true)
	assert(chart.selected == 2 and not game.galaxy_map.suggestions_panel.visible,
		"The dropdown must receive mouse clicks over the chart (selected %d, visible %s, click %s, list %s, hovered %s)" % [
			chart.selected, game.galaxy_map.suggestions_panel.visible, suggestion_click.position, list.get_global_rect(), root.gui_get_hovered_control()])
	game.selected_fleet.assign([0, 1])
	game.galaxy_map._select_system(1)
	var fleet_eta: Dictionary = game._estimate_map_jump(1)
	assert("fleet arrival" in game.galaxy_map.status.text and fleet_eta.count == 2)
	game.selected_fleet.assign([0])
	game.galaxy_map.refresh(0)
	var single_eta: Dictionary = game._estimate_map_jump(1)
	assert("jump time" in game.galaxy_map.status.text and is_equal_approx(fleet_eta.seconds - single_eta.seconds, 1.0))
	var near_time: float = game._zone_jump_duration(GALAXY.WIDE_SYSTEM_SEPARATION)
	var far_time: float = game._zone_jump_duration(GALAXY.WIDE_SYSTEM_SEPARATION * 30.0)
	assert(near_time >= 3.0 and far_time > near_time + 2.0 and far_time <= 6.5)
	game.galaxy_map.jump.pressed.emit()
	assert(game._galaxy_map_open() and chart.travel_from == 0 and chart.travel_to == 1 and chart.travel_progress == 0.0)
	assert("Jump paused" in game.galaxy_map.status.text and not summary.visible)
	game._set_simulation_rate(1)
	assert(game.is_physics_processing() and not game.visible, "Flight logic must keep running behind the map")
	game.set_physics_process(false)
	var trip_seconds: float = game.map_travel.seconds
	_advance_transition(game, 30)
	assert("Calculating jump route" in game.galaxy_map.status.text and chart.travel_progress == 0.0)
	_advance_transition(game, 45)
	assert("Initiating jump drive" in game.galaxy_map.status.text and chart.travel_progress == 0.0 and chart.drive_charge > 0.0)
	var halfway := ceili((float(game.JUMP_PREP_SECONDS) + trip_seconds) * 0.5 / STEP)
	_advance_transition(game, halfway - 75)
	assert("In hyperspace" in game.galaxy_map.status.text and chart.travel_progress > 0.49 and chart.travel_progress < 0.53)
	assert(game.hyperjump_time > 0.0 and game.asteroid_system == 0 and game.solar_system.contents_by_system.keys() == [0])
	_advance_transition(game, ceili(trip_seconds / STEP) - halfway + 3)
	assert(game._galaxy_map_open() and chart.travel_progress == 1.0 and "Arrived" in game.galaxy_map.status.text)
	game._update_galaxy_map_travel(0.42)
	assert(not game._galaxy_map_open())
	assert(chart.cloud_cache.size == Vector2i(2, 2) and not chart.cloud_display.visible, "Closing the map should release the large render target")
	assert(game.hyperjump_time < 0.0 and game.asteroid_system == 1 and game.solar_system.contents_by_system.keys() == [1])
	assert(game.fleet[0].last_order.state == "completed" and game.ship_position.is_zero_approx())
	assert(escort.galaxy_position != start and not game.fleet_colliders.has(escort.id))
	assert(not is_instance_valid(old_planet) and not is_instance_valid(first_rock.visual) and not game.live_rocks.has(deposit))
	var center: Vector2 = game.solar_system.system_centers[1]
	var edge: Vector2 = center + Vector2.RIGHT * game.solar_system.zone_radius
	assert(game._zone_motion(edge, Vector2(5000, 0), 1).length() < 2.0, "Normal flight cannot leave the zone")
	game._redraw_flight()
	assert(not game.fleet_views.has(escort.id))
	for system in [2, 100, 999]:
		game.solar_system.system_contents(system)
	assert(game.solar_system.contents_by_system.keys() == [1])

	# The roster can refocus a ship in another zone without interrupting its order.
	game._switch_fleet_control(1)
	assert(game.asteroid_system == 0 and game.solar_system.contents_by_system.keys() == [0])
	assert(game.live_rocks[deposit].iron == remaining and not escort.orders.is_empty())
	assert(game.camera_following and game.camera_ship_index == 1)
	game.free()
	print("Galaxy map deep zoom, labels, system summaries, navigation and jumps verified across 1,000 systems with one loaded zone")
	quit()

func _advance_transition(game: Node, ticks: int) -> void:
	for tick in ticks:
		game._step_flight(STEP)
		game._update_galaxy_map_travel(STEP)

func _press(game: Node, key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._input(event)

func _ship(position: Vector2) -> Dictionary:
	return {"name": "Test ship", "position": position, "heading": -PI * 0.5, "hull": 100.0, "shield": 0.0, "shield_delay": 0.0,
		"parts": [{"type": "preset_small_fighter", "x": 0, "y": 0, "rotation": 0}]}
