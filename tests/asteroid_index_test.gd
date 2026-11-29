extends SceneTree

const GAME := preload("res://main.tscn")
const GALAXY := preload("res://scripts/galaxy_generator.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const RANDOMIZER := preload("res://scripts/ship_randomizer.gd")
const GEOMETRY := preload("res://scripts/projectile_geometry.gd")
const INDEX := preload("res://scripts/asteroid_index.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_test_index()
	var game := GAME.instantiate()
	root.add_child(game)
	var map := GALAXY.create_map(7419, 100)
	var origin: Vector2 = map.systems[0].center + GALAXY.starter_offset(GALAXY.VERSION)
	game._start_flight(map, {}, {"active_ship":0, "world_origin":origin, "fleet":[{
		"name":"Index test", "parts":MODULES.default_design(), "position":Vector2.ZERO, "heading":0.0,
		"hull":100.0, "shield":100.0, "shield_delay":0.0,
	}]})
	game.set_physics_process(false)
	for rock: Dictionary in game.asteroids:
		rock.visual.free()
	game.asteroids.clear()
	game.live_rocks.clear()
	for i in 20:
		game._add_asteroid(Vector2(3000.0 + 1024.0 * i, 4600.0), 25.0, 1.0, "distant-%d" % i)
	_test_contact_order(game)
	_test_steering(game)
	_test_projectiles(game)
	_test_shared_relief(game)
	game.free()
	print("Asteroid index, combat query parity and enemy art checks passed")
	quit()

func _test_index() -> void:
	var grid := INDEX.new()
	var rocks: Array[Dictionary] = [
		{"position":Vector2(512, 0), "radius":5.0},
		{"position":Vector2(-513, 0), "radius":50.0},
		{"position":Vector2(511, 0), "radius":5.0},
	]
	for i in 20:
		rocks.append({"position":Vector2(4000 + 512 * i, 0), "radius":5.0})
	assert(grid.query(rocks, Rect2(Vector2(510, 0), Vector2.ZERO)) == [0, 2])
	assert(grid.query(rocks, Rect2(Vector2(510, 0), Vector2.ZERO), 0.0, 1.0, 1) == [2])
	assert(grid.query(rocks, Rect2(Vector2(-470, 0), Vector2.ZERO)) == [1])
	assert(grid.query(rocks, Rect2(-1e7, -1e7, 2e7, 2e7), 0.0, 1.0, 21) == [21, 22])
	rocks[0].position = Vector2(2048, 0)
	grid.invalidate()
	assert(grid.query(rocks, Rect2(Vector2(510, 0), Vector2.ZERO)) == [2])
	rocks.clear()
	assert(grid.query(rocks, Rect2()).is_empty())

func _test_contact_order(game: Node) -> void:
	# The first rock pushes the ship far enough that the next rock is now in range,
	# in a cell that was outside the original query. Keep rock-array order.
	game._add_asteroid(Vector2(438, 200), 25.0, 1.0, "push-0")
	game._add_asteroid(Vector2(513, 200), 25.0, 1.0, "push-1")
	var position := Vector2(440, 200)
	var enemy := {"position":position, "radius":Vector2(36, 36).length() * 0.5, "dimensions":Vector2(36, 36), "heading":0.0}
	var initial: Array[int] = game.asteroid_index.query(game.asteroids, Rect2(position, Vector2.ZERO), float(enemy.radius), 0.90)
	assert(initial.has(20) and not initial.has(21))
	game._resolve_enemy_asteroid_contacts(enemy)
	assert((enemy.position as Vector2).is_equal_approx(Vector2(472.5, 200)))
	game.ship_position = position
	var discs: Array[Vector2] = [Vector2.ZERO]
	game._resolve_player_asteroid_contacts(float(enemy.radius), 18.0, discs, false)
	assert((game.ship_position as Vector2).is_equal_approx(Vector2(472.5, 200)))

func _test_steering(game: Node) -> void:
	var position := Vector2(-1600, -1600)
	var forward := Vector2(1.0, 1.0).normalized()
	var enemy := {"position":position, "avoid_side":1.0, "radius":30.0}
	game._add_asteroid(position + forward * 315.0 + forward.orthogonal() * 90.0, 60.0, 1.0, "corridor")
	assert(not (game._enemy_steering(enemy, forward) as Vector2).is_equal_approx(forward))
	game.asteroids.back().iron = 0
	assert((game._enemy_steering(enemy, forward) as Vector2).is_equal_approx(forward))

func _test_projectiles(game: Node) -> void:
	game._add_asteroid(Vector2(-100, -512), 25.0, 1.0, "near-shot")
	game._add_asteroid(Vector2(100, -512), 125.0, 1.0, "far-shot")
	var from := Vector2(-180, -512)
	var to := Vector2(300, -512)
	var first: Variant = game._asteroid_shot_contact(from, to)
	assert(first != null and first.x < -100.0)
	assert(first == GEOMETRY.asteroid_hit(from, to, game.asteroids))
	game.live_rocks["near-shot"].iron = 0
	var second: Variant = game._asteroid_shot_contact(from, to)
	assert(second != null and second.x > first.x)
	assert(second == GEOMETRY.asteroid_hit(from, to, game.asteroids))
	var shift := Vector2(931, -617)
	game._rebase_world(shift)
	var after: Variant = game._asteroid_shot_contact(from - shift, to - shift)
	assert(after != null and (after as Vector2).is_equal_approx(second - shift))

func _test_shared_relief(game: Node) -> void:
	game.debug_sandbox = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 7419
	var parts: Array = RANDOMIZER.generate(rng, 0, true).parts
	assert(game._debug_spawn_enemy_design({"name":"Index test target", "parts":parts}, 2, 670.0, true) == 2)
	var mesh: ArrayMesh = game.enemies[0].tiled_hull
	assert(mesh != null and mesh == game.enemies[1].tiled_hull)
	var first: ShaderMaterial = game.enemy_visuals.get_child(0).material
	var second: ShaderMaterial = game.enemy_visuals.get_child(1).material
	assert(first != second)
	var texture: Texture2D = first.get_shader_parameter("relief_map")
	assert(texture != null and texture == second.get_shader_parameter("relief_map"))
	first.set_shader_parameter("sun_direction", Vector2.DOWN)
	assert(second.get_shader_parameter("sun_direction") != Vector2.DOWN)
