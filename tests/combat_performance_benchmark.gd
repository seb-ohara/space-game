extends SceneTree
## Run windowed for real frame timings. Headless runs are CPU-only.
## godot --path . --script res://tests/combat_performance_benchmark.gd
## Optional arguments after --: enemy design (starter, modular, fighter, gunship, cruiser, tiles), then scenario names.

const GAME := preload("res://main.tscn")
const GALAXY := preload("res://scripts/galaxy_generator.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const RANDOMIZER := preload("res://scripts/ship_randomizer.gd")
const SCENARIOS := ["idle", "four-no-fire", "four-live", "eight-live", "eight-no-contacts", "eight-no-avoidance", "eight-no-shot-rock-tests", "eight-no-enemy-draw", "four-no-lights", "four-no-relief", "four-low", "four-no-cloud", "four-no-enemy-draw", "four-unshielded"]
const WARMUP_USEC := 1_500_000
const SAMPLE_USEC := 3_000_000

class ProfiledGame extends "res://scripts/game.gd":
	var timings := {}
	var shots := 0
	var hits := 0
	var cut := ""

	func record(section: String, start: int) -> void:
		timings[section] = int(timings.get(section, 0)) + Time.get_ticks_usec() - start

	func _physics_process(delta: float) -> void:
		var start := Time.get_ticks_usec()
		super._physics_process(delta)
		record("physics", start)

	func _update_combat(delta: float) -> void:
		var start := Time.get_ticks_usec()
		super._update_combat(delta)
		record("combat", start)

	func _resolve_ship_collisions() -> void:
		var start := Time.get_ticks_usec()
		if cut != "eight-no-contacts":
			super._resolve_ship_collisions()
		record("contacts", start)

	func _enemy_steering(enemy: Dictionary, direction: Vector2) -> Vector2:
		var start := Time.get_ticks_usec()
		var result := direction.normalized() if cut == "eight-no-avoidance" else super._enemy_steering(enemy, direction)
		record("steering", start)
		return result

	func _asteroid_shot_contact(start: Vector2, end: Vector2) -> Variant:
		var began := Time.get_ticks_usec()
		var result: Variant = null if cut == "eight-no-shot-rock-tests" else super._asteroid_shot_contact(start, end)
		record("shot_rocks", began)
		return result

	func _redraw_flight() -> void:
		var start := Time.get_ticks_usec()
		super._redraw_flight()
		record("presentation", start)

	func _draw() -> void:
		var start := Time.get_ticks_usec()
		super._draw()
		record("foreground", start)

	func _draw_enemy_hull(canvas: CanvasItem, enemy: Dictionary, index: int) -> void:
		var start := Time.get_ticks_usec()
		super._draw_enemy_hull(canvas, enemy, index)
		record("enemy_hull", start)

	func _fire_enemy_turret(enemy: Dictionary) -> void:
		super._fire_enemy_turret(enemy)
		shots += 1

	func _shield_hit(index: int, contact: Vector2, center: Vector2, ship_heading: float) -> void:
		super._shield_hit(index, contact, center, ship_heading)
		hits += 1

	func _hull_hit(index: int, contact: Vector2, center: Vector2, ship_heading: float) -> void:
		super._hull_hit(index, contact, center, ship_heading)
		hits += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var design := args[0] if not args.is_empty() else "starter"
	var scenarios := Array(SCENARIOS) if args.size() < 2 else Array(args.slice(1))
	if design not in ["starter", "modular", "fighter", "gunship", "cruiser", "tiles"]:
		push_error("Unknown combat benchmark design: " + design)
		quit(1)
		return
	print("driver=%s renderer=%s gpu=%s design=%s" % [DisplayServer.get_name(),
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name(), design])
	for scenario: String in scenarios:
		if scenario not in SCENARIOS or not await _scenario(scenario, design):
			push_error("Invalid benchmark scenario or failed to spawn: " + scenario)
			quit(1)
			return
	quit()

func _parts(design: String) -> Array:
	match design:
		"modular":
			var rng := RandomNumberGenerator.new()
			rng.seed = 7419
			return RANDOMIZER.generate(rng, 0, true).parts
		"fighter": return MODULES.preset_design(MODULES.SMALL_FIGHTER)
		"gunship": return MODULES.preset_design(MODULES.LIGHT_GUNSHIP)
		"cruiser": return MODULES.preset_design(MODULES.HD_LIGHT_CRUISER)
		"tiles":
			var parts := []
			for y in range(15):
				for x in range(15):
					parts.append({"type":"retro_plain", "fine_grid":true, "x":x * 4 - 30, "y":y * 4, "width":4, "height":4, "rotation":0})
			parts.append_array([
				{"type":"command_station", "fine_grid":true, "layer":"interior", "x":0, "y":0, "rotation":0},
				{"type":"reactor", "fine_grid":true, "layer":"interior", "x":0, "y":4, "rotation":0},
				{"type":"engine", "fine_grid":true, "x":0, "y":60, "rotation":0},
			])
			return parts
	return MODULES.default_design()

func _scenario(scenario: String, design: String) -> bool:
	var game := GAME.instantiate()
	# The original script creates this node before _ready attaches it. Release it before swapping scripts.
	game.engine_audio.free()
	game.set_script(ProfiledGame)
	root.add_child(game)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.cut = scenario
	game.debug_sandbox = true
	game.debug_tuning.waves = false
	game.graphics_quality = 0 if scenario == "four-low" else 2
	game.engine_audio.volume = 0.0
	var map := GALAXY.create_map(7419, 100)
	# Match the same local system and camera across scenarios. Keep the pilot alive without skipping hit checks.
	var player_parts := MODULES.default_design()
	var origin: Vector2 = map.systems[0].center + GALAXY.starter_offset(GALAXY.VERSION)
	game._start_flight(map, {}, {"active_ship":0, "world_origin":origin, "fleet":[{
		"name":"Benchmark", "parts":player_parts, "position":Vector2.ZERO, "heading":0.0,
		"hull":100.0, "shield":100.0, "shield_delay":0.0,
	}]})
	game.debug_tuning.invulnerable = false
	game.rng.seed = 7419
	game._set_camera_zoom(game.camera_zoom * 0.65)
	game._set_simulation_rate(1)
	var wanted := 0 if scenario == "idle" else (8 if scenario.begins_with("eight-") else 4)
	if wanted > 0:
		var start_spawn := Time.get_ticks_usec()
		var parts := _parts(design)
		var spawned: int = game._debug_spawn_enemy_design({"name":"Benchmark enemy", "parts":parts}, wanted, 540.0, true)
		if spawned != wanted:
			game.free()
			return false
		print("  %s spawn=%.1fms parts=%d enemies=%d engines/enemy=%d" % [scenario, (Time.get_ticks_usec() - start_spawn) / 1000.0,
			parts.size(), wanted, game.enemies[0].engines.size()])
	if scenario == "four-no-fire":
		for enemy: Dictionary in game.enemies:
			enemy.fire_cooldown = INF
	if scenario == "four-no-lights":
		for visual in game.enemy_visuals.get_children():
			for light: PointLight2D in visual.engine_lights:
				light.enabled = false
	if scenario == "four-no-relief":
		var cheap := Shader.new()
		cheap.code = "shader_type canvas_item; uniform vec2 sun_direction; void fragment() { COLOR.rgb *= 1.0 + sun_direction.x * 0.00001; }"
		for visual in game.enemy_visuals.get_children():
			visual.material.shader = cheap
	if scenario == "four-no-cloud":
		game.galaxy_cloud.modulate.a = 0.0
	if scenario.ends_with("-no-enemy-draw"):
		game.enemy_visuals.hide()
	var warm_end := Time.get_ticks_usec() + WARMUP_USEC
	while Time.get_ticks_usec() < warm_end:
		_refill(game, scenario)
		await process_frame
	game.timings.clear()
	game.shots = 0
	game.hits = 0
	var started := Time.get_ticks_usec()
	var previous := started
	var sim_start: float = game.elapsed
	var frames: Array[float] = []
	var shots_in_flight := 0
	var visible := 0
	var draws := 0
	while previous - started < SAMPLE_USEC:
		_refill(game, scenario)
		await process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - previous) / 1000.0)
		previous = now
		shots_in_flight += game.projectiles.size()
		for visual in game.enemy_visuals.get_children():
			if visual.visible:
				visible += 1
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var seconds := (previous - started) / 1_000_000.0
	frames.sort()
	var count := frames.size()
	var stats := ""
	for section in ["physics", "combat", "contacts", "steering", "shot_rocks", "presentation", "foreground", "enemy_hull"]:
		stats += " %s=%.2f" % [section, float(game.timings.get(section, 0)) / count / 1000.0]
	print("%s: %.1f FPS p50=%.2fms p95=%.2fms p99=%.2fms sim=%.2fx window=%s in_view=%.1f shots=%d hits=%d projectiles=%.1f rocks=%d hull_shapes=%d draws=%.0f CPU ms/frame:%s" % [scenario,
		count / seconds, frames[floori((count - 1) * 0.50)], frames[floori((count - 1) * 0.95)], frames[floori((count - 1) * 0.99)],
		(game.elapsed - sim_start) / seconds, root.size, float(visible) / count, game.shots, game.hits, float(shots_in_flight) / count,
		game.asteroids.size(), game.cached_hull_shapes.size(), float(draws) / count, stats])
	game.free()
	await process_frame
	return true

func _refill(game: Node, scenario: String) -> void:
	game.player_shield = 0.0 if scenario == "four-unshielded" else 100_000.0
	game.player_hull = 100_000.0
