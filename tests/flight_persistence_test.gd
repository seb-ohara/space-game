extends SceneTree

const GALAXY := preload("res://scripts/galaxy_generator.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const SAVES := preload("res://scripts/galaxy_saves.gd")
const SHIP_STATE := preload("res://scripts/ships/ship_state.gd")
const FLIGHT := preload("res://main.tscn")
const SEED := 7419
const STEP := 1.0 / 60.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Isolate both the save slot and the recent-save pointer from player data.
	var normal_data_dir := OS.get_user_data_dir()
	var test_name := "drift-flight-test-" + SAVES.new_id()
	ProjectSettings.set_setting("application/config/use_custom_user_dir", true)
	ProjectSettings.set_setting("application/config/custom_user_dir_name", test_name)
	var test_dir := OS.get_user_data_dir()
	assert(test_dir != normal_data_dir and test_dir.get_file() == test_name)
	assert(DirAccess.make_dir_recursive_absolute(test_dir) == OK)

	var map := GALAXY.create_map(SEED, 2)
	var origin: Vector2 = map.systems[0].center + GALAXY.starter_offset(GALAXY.VERSION)
	var initial := {"active_ship": 0, "world_origin": origin, "fleet": [
		{"name": "Pilot", "parts": MODULES.default_design(), "position": Vector2.ZERO, "heading": 0.0,
			"hull": 73.0, "shield": 20.0, "shield_delay": 2.0},
		{"name": "Wing", "parts": MODULES.default_design(), "position": Vector2(3000, 1000), "heading": 1.0,
			"hull": 57.0, "shield": 15.0, "shield_delay": 1.0,
			"admin": {"cargo": 18, "module_slots": [{"type": "miner"}]}},
	]}
	var game := FLIGHT.instantiate()
	root.add_child(game)
	game._start_flight(map, {}, initial)
	game.set_physics_process(false)
	game.set_process(false)
	game.engine_audio.volume = 0.0
	game.galaxy_name = "Flight regression"
	game.save_slot = SAVES.new_id()
	game.play_time = 120.0
	game.simulation_clock.restore({"seconds": 30.0, "rate": 1, "paused": false})
	game.iron = 4
	game.tritium = 3
	assert(not game.asteroids.is_empty())
	var rock_id: String = game.asteroids[0].id
	var remaining := maxi(0, int(game.asteroids[0].iron) - 1)
	game.depleted_ore[rock_id] = remaining

	# Rebase without changing the relative ship or rock positions.
	var wing: Dictionary = game.fleet[1]
	var wing_position: PackedFloat64Array = wing.galaxy_position
	var wing_offset: Vector2 = game._ship_local(wing) - game.ship_position
	var wing_course := Vector2.from_angle(wing.heading)
	var wing_leg := wing_course * 10000.0
	wing.navigation = {"mode": "move", "target": SHIP_STATE.absolute(wing_position, wing_leg)}
	var wing_target: PackedFloat64Array = wing.navigation.target
	var rock_offset: Vector2 = game.asteroids[0].position - game.ship_position
	var shift := Vector2(1024, -2048)
	game._rebase_world(shift)
	assert(game.world_origin == origin + shift)
	assert(game._ship_local(wing) - game.ship_position == wing_offset)
	assert(wing.galaxy_position == wing_position and wing.navigation.target == wing_target)
	assert(game.fleet_colliders[wing.id].body.position == game._ship_local(wing))
	assert((game.asteroids[0].position - game.ship_position).is_equal_approx(rock_offset))

	# Use a real physics-frame context for CharacterBody2D movement.
	await physics_frame
	var wing_start: Vector2 = game._ship_local(wing)
	for tick in range(10):
		game._update_owned_fleet(STEP)
	assert(wing.navigation.mode == "move" and (game._ship_local(wing) - wing_start).dot(wing_course) > 0.0)
	game._execute_hyperjump(0, 1)
	assert(game.hyperjump_time >= 0.0 and game.hyperjump_destination == 1)
	var position_before: Vector2 = game.ship_position
	game.heading = game.ship_position.direction_to(game.hyperjump_arrival).angle()
	for tick in range(30):
		game._physics_process(STEP)
	assert(game.ship_position == position_before and game.velocity == Vector2.ZERO and game.asteroid_system == 0)
	assert(is_equal_approx(game.elapsed, 30.5) and game.play_time == 120.0)
	assert(game.player_shield == 20.0 and is_equal_approx(game.player_shield_delay, 1.5))
	game._set_simulation_rate(5)
	game._set_simulation_rate(0)
	assert(game._save_galaxy())
	var slot_id: String = game.save_slot
	var saved := SAVES.read(slot_id)
	assert(saved.format_version == 5 and saved.generator_version == GALAXY.VERSION and saved.jobs.round == 0)
	assert(saved.clock == game.simulation_clock.snapshot())
	assert(saved.active_ship_id == game.fleet[0].id and saved.fleet.size() == 2)
	var jump: Dictionary = saved.fleet[0].navigation
	assert(jump.system == 1 and jump.target == game.hyperjump_galaxy_target)

	var restored := FLIGHT.instantiate()
	root.add_child(restored)
	restored._load_game(slot_id)
	restored.set_physics_process(false)
	restored.set_process(false)
	restored.engine_audio.volume = 0.0
	assert(restored.game_started and restored.world_origin == game.world_origin)
	assert(restored.ship_position == game.ship_position and restored.velocity == game.velocity)
	assert(restored.fleet[1].galaxy_position == wing.galaxy_position and restored.fleet[1].hull == 57.0)
	assert(restored.fleet[1].navigation == wing.navigation and restored.fleet[1].velocity == wing.velocity)
	assert(restored._ship_capabilities(1).mining_rate == 4.0 and restored._ship_capabilities(1).available_cargo_space == 18)
	assert(restored.elapsed == game.elapsed and restored.play_time == game.play_time)
	assert(restored.iron == 4 and restored.tritium == 3)
	assert(restored.player_shield == game.player_shield and restored.player_shield_delay == game.player_shield_delay)
	assert(restored.hyperjump_time >= 0.0 and restored.hyperjump_arrival == game.hyperjump_arrival)
	assert(restored.depleted_ore[rock_id] == remaining)
	var restored_rock := false
	for asteroid in restored.asteroids:
		if asteroid.id == rock_id:
			restored_rock = asteroid.iron == remaining
			break
	assert(restored_rock)
	assert(restored.simulation_clock.rate == 5 and restored.simulation_clock.paused and not restored.is_physics_processing())
	restored._physics_process(STEP)
	assert(restored.elapsed == saved.clock.seconds and restored.ship_position == game.ship_position)
	restored._set_simulation_rate(5)
	restored._physics_process(STEP / 5.0)
	assert(restored.ship_position == game.ship_position and restored.hyperjump_time > jump.time, "%s vs %s, jump %s vs %s" % [restored.ship_position, game.ship_position, restored.hyperjump_time, jump.time])
	assert(is_equal_approx(restored.elapsed, saved.clock.seconds + STEP))
	restored._set_simulation_rate(0)

	# Write a genuine v1 payload with the old field names, not through the v2 writer.
	var old_id := SAVES.new_id()
	var old_save := saved.duplicate(true)
	old_save.format_version = 1
	old_save.elapsed = saved.clock.seconds
	old_save.world_origin = game.world_origin
	old_save.active_ship = 0
	old_save.velocity = game.velocity
	old_save.iron = game.iron
	old_save.tritium = game.tritium
	old_save.jump = {"destination": jump.system, "arrival": game.hyperjump_arrival, "distance": jump.distance}
	old_save.fleet = initial.fleet.duplicate(true)
	old_save.fleet[0].position = game.ship_position
	old_save.fleet[0].heading = game.heading
	old_save.erase("galaxy_origin")
	old_save.erase("active_ship_id")
	old_save.erase("next_ship_id")
	old_save.erase("clock")
	old_save.erase("play_time")
	old_save.erase("jobs")
	_write_fixture(old_id, old_save)
	var migrated := SAVES.read(old_id)
	assert(migrated.clock == {"seconds": saved.clock.seconds, "rate": 1, "paused": false})
	assert(migrated.play_time == saved.clock.seconds and migrated.jump == old_save.jump)
	var legacy := FLIGHT.instantiate()
	root.add_child(legacy)
	legacy._load_game(old_id)
	legacy.set_physics_process(false)
	assert(legacy.game_started and legacy.elapsed == old_save.elapsed and not legacy.simulation_clock.paused)
	assert(legacy.hyperjump_arrival == restored.hyperjump_arrival and legacy.world_origin == restored.world_origin)
	assert(legacy.fleet[0].id == saved.active_ship_id and legacy.fleet[0].cargo.iron == 4 and legacy.fleet[1].cargo.iron == 0)
	old_save.format_version = 2
	old_save.clock = saved.clock
	_write_fixture(old_id, old_save)
	assert(SAVES.read(old_id).clock == saved.clock)
	var phase_two := saved.duplicate(true)
	phase_two.format_version = 3
	phase_two.erase("jobs")
	for record: Dictionary in phase_two.fleet:
		for field: String in SHIP_STATE.ORDER_DEFAULTS:
			record.erase(field)
	_write_fixture(old_id, phase_two)
	var migrated_fleet := FLIGHT.instantiate()
	root.add_child(migrated_fleet)
	migrated_fleet._load_game(old_id)
	assert(migrated_fleet.fleet[0].orders.size() == 1 and migrated_fleet.fleet[0].orders[0].stage == "jump")
	assert(migrated_fleet.fleet[1].orders.size() == 1 and migrated_fleet.fleet[1].orders[0].type == "move")
	assert(migrated_fleet.fleet[0].id == saved.active_ship_id and migrated_fleet.fleet[0].navigation == jump)
	migrated_fleet.free()
	var phase_four := saved.duplicate(true)
	phase_four.format_version = 4
	phase_four.erase("jobs")
	_write_fixture(old_id, phase_four)
	var before_jobs := FLIGHT.instantiate()
	root.add_child(before_jobs)
	before_jobs._load_game(old_id)
	assert(before_jobs.game_started and before_jobs.missions.board.round_number == 0 and before_jobs.missions.board.active.is_empty())
	before_jobs.free()
	var invalid := saved.duplicate(true)
	invalid.clock.rate = 3
	assert(not SAVES.write(old_id, invalid))
	_write_fixture(old_id, invalid)
	assert(SAVES.read(old_id).is_empty())

	game.free()
	restored.free()
	legacy.free()
	assert(SAVES.delete(old_id))
	assert(SAVES.delete(slot_id))
	assert(DirAccess.remove_absolute(SAVES.RECENT_PATH) == OK)
	assert(DirAccess.remove_absolute(SAVES.SAVE_DIR) == OK)
	assert(DirAccess.remove_absolute(test_dir) == OK)
	print("Flight persistence checks passed")
	quit()

func _write_fixture(slot_id: String, state: Dictionary) -> void:
	var file := FileAccess.open(SAVES.SAVE_DIR.path_join(slot_id + SAVES.EXTENSION), FileAccess.WRITE)
	assert(file != null)
	file.store_var(state)
	file.close()
