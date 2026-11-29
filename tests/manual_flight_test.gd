extends SceneTree

const BINDINGS := preload("res://scripts/key_bindings.gd")
const GALAXY := preload("res://scripts/galaxy_generator.gd")
const MODULES := preload("res://scripts/ship_modules.gd")

func _initialize() -> void:
	call_deferred("_run")

func _mouse(point: Vector2, pressed: bool, shift := false, button := MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.button_index = button
	event.pressed = pressed
	event.shift_pressed = shift
	root.push_input(event, true)

func _click(point: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_mouse(point, true, false, button)
	_mouse(point, false, false, button)

func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	BINDINGS.setup(ConfigFile.new())
	game._start_flight(GALAXY.create_map(123, 1), {}, {}, MODULES.preset_design(MODULES.HD_LIGHT_CRUISER))
	game.set_physics_process(false)
	game.set_process(false)
	game.enemies.clear()
	game.asteroids.clear()
	assert(BINDINGS.pressed(_key(KEY_W), "manual_thrust") and BINDINGS.pressed(_key(KEY_W), "camera_pan_up"))
	assert(not game.manual_flight and game.has_flight_controls)
	var point := root.get_visible_rect().size * 0.5 + Vector2(180, 65)
	_mouse(point, true)
	assert(game.rts_dragging and game.game_input.fire_trigger == null)
	_mouse(point, false)

	var fleet_index: int = game.active_fleet_index
	var destination: PackedFloat64Array = game.SHIP_STATE.absolute(game.galaxy_origin, game.ship_position + Vector2(7000, 2000))
	assert(game._submit_fleet_order(fleet_index, "move", destination))
	root.push_input(_key(KEY_C), true)
	assert(game.manual_flight and game.camera_following)
	assert(game.fleet[fleet_index].orders.size() == 1, "Switching modes does not cancel autopilot.")
	var forward := Vector2.from_angle(game.heading)
	var start: Vector2 = game.ship_position
	Input.action_press("manual_thrust")
	for i in 30:
		game._step_flight(1.0 / 60.0)
	Input.action_release("manual_thrust")
	assert(game.fleet[fleet_index].orders.is_empty() and not game.rts_move_active)
	assert((game.ship_position - start).dot(forward) > 0.0 and game.thrust > 0.0)
	var speed: float = game.velocity.length()
	Input.action_press("manual_brake")
	Input.action_press("manual_turn_right")
	game._step_flight(0.1)
	Input.action_release("manual_brake")
	Input.action_release("manual_turn_right")
	assert(game.velocity.length() < speed and game.angular_velocity > 0.0)
	Input.action_press("manual_turn_left")
	for i in 10:
		game._step_flight(1.0 / 60.0)
	Input.action_release("manual_turn_left")
	assert(game.angular_velocity < 0.0)

	game.fleet[fleet_index].admin.module_slots = [{"type": "laser", "x": 0.5, "y": 0.2}]
	game.ship_cache_ready = false
	game._ensure_ship_cache()
	game.selected_weapon = 1
	_mouse(point, true, true)
	assert(game.camera_dragging and game.game_input.fire_trigger == null, "Panning never fires.")
	_mouse(point, false)
	_mouse(point, true)
	assert(game.game_input.fire_trigger != null and not game.rts_dragging)
	assert(game._aim_world_position().is_equal_approx(game._screen_to_world(point)))
	for i in 180:
		game._step_flight(1.0 / 60.0)
		if not game.projectiles.is_empty():
			break
	assert(game.firing and game.projectiles.any(func(shot: Dictionary) -> bool: return shot.friendly and (shot.velocity as Vector2).length() > 3000.0),
		"A held click fires the fitted laser at the faster projectile speed.")
	game._fire_enemy_turret({"turrets": [{"offset": Vector2.ZERO, "part": {"turret": "laser"}}], "next_turret": 0,
		"heading": 0.0, "aim_angle": 0.0, "position": game.ship_position, "fire_interval": 1.0})
	assert(game.projectiles.back().velocity.is_equal_approx(Vector2(game.LASER_PROJECTILE_SPEED, 0.0)))
	_mouse(point, false)
	assert(not game.firing and game.game_input.fire_trigger == null)
	_mouse(point, true)
	game._set_simulation_rate(0)
	assert(game.game_input.fire_trigger == null)
	_mouse(point, false)
	_mouse(point, true)
	assert(game.game_input.fire_trigger == null, "A press while paused cannot fire on resume.")
	_mouse(point, false)
	game._set_simulation_rate(1)
	game.set_physics_process(false)

	assert(game.selected_fleet.is_empty(), "Manual boost must not rely on a strategy selection.")
	_click(point, MOUSE_BUTTON_MIDDLE)
	assert(game.radial_menu_open)
	_click(game.radial_menu_position + Vector2(0, -30))
	assert(game.sustained_boost_enabled and game.selected_fleet.is_empty())
	var boost_target: Vector2 = game._screen_to_world(point)
	_click(point, MOUSE_BUTTON_RIGHT)
	assert(game.boost_destination_active and game.boost_destination.is_equal_approx(boost_target))
	_click(point, MOUSE_BUTTON_MIDDLE)
	assert(game.radial_menu_open)
	_click(game.radial_menu_position + Vector2(0, -30))
	assert(not game.sustained_boost_enabled and game.boost_decelerating and game.game_input.fire_trigger == null)

	_mouse(point, true)
	assert(game.game_input.fire_trigger != null)
	game._open_settings()
	assert(game.game_input.fire_trigger == null)
	game._close_settings()
	game.set_physics_process(false)
	_mouse(point, false)
	game.flight_mode_button.pressed.emit()
	assert(not game.manual_flight and not game.firing)
	game.free()
	print("Manual flight checks passed")
	quit()
