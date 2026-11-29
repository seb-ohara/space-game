extends SceneTree

const FLIGHT := preload("res://main.tscn")
const GALAXY := preload("res://scripts/galaxy_generator.gd")
const MODULES := preload("res://scripts/ship_modules.gd")
const HUD := preload("res://scripts/game_hud.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for sandbox in [false, true]:
		await _check_flight_hud(sandbox)
	print("Flight HUD layout checks passed in campaign and debug flight")
	quit()

func _check_flight_hud(sandbox: bool) -> void:
	var view := SubViewport.new()
	view.size = Vector2i(1920, 1080)
	root.add_child(view)
	var game := FLIGHT.instantiate()
	view.add_child(game)
	game.debug_sandbox = sandbox
	game._start_flight(GALAXY.create_map(7419, 2), {}, {}, MODULES.default_design())
	game._set_simulation_rate(0)
	await _settle_layout()
	var panel: PanelContainer = game.flight_hud_panel
	var idle_height := panel.size.y
	var column := panel.get_child(0) as VBoxContainer
	var actions := column.get_child(0) as HBoxContainer
	assert(actions.get_child_count() == (4 if sandbox else 5))
	assert(game.simulation_calendar.text.ends_with("Paused"))
	assert(not game.speed_label.text.is_empty() and not game.weapon_label.text.is_empty())
	assert(is_instance_valid(game.debug_speed_label) == sandbox)
	assert(panel.is_ancestor_of(game.flight_mode_button))
	if OS.is_debug_build():
		assert(panel.is_ancestor_of(game.debug_shortcut_button))
	game.missions.board.credits = 321
	game.player_hull = 25.5
	game.player_shield = 3.5
	game.game_hud.refresh_telemetry()
	assert(game.credits_label.text == "CREDITS  321")
	assert(game.hull_readout.amount.text == "26" and game.shield_readout.amount.text == "4")
	assert(is_equal_approx(game.hull_readout.bar.value, 25.5))
	_check_corners(game, view.size)
	_check_siblings(column)
	_check_siblings(actions)

	game._show_order_notice("Right-click to set a destination for the test fleet, then press Escape to cancel. " + "LongShipName".repeat(8))
	game._show_hyperjump_context(1, Vector2(view.size.x - 200, 36))
	await _settle_layout()
	assert(panel.size.y > idle_height and game.order_status_label.get_line_count() > 1)
	_check_siblings(column)
	_check_context(game, view.size)

	view.size = Vector2i(1024, 640)
	game._show_hyperjump_context(1, Vector2(980, 36))
	await _settle_layout()
	assert(is_equal_approx(panel.get_global_rect().end.x, view.size.x - 22.0))
	_check_corners(game, view.size)
	_check_siblings(column)
	_check_siblings(actions)
	_check_context(game, view.size)
	var banner: Rect2 = game.game_hud._center_banner(Vector2(view.size), Vector2(340, 38), 92.0)
	assert(not banner.intersects(panel.get_global_rect()))
	assert(not banner.intersects(game.flight_telemetry_panel.get_global_rect()))
	game._show_hyperjump_context(1, Vector2(32, 36))
	_check_context(game, view.size)
	game._show_hyperjump_context(1, Vector2(32, view.size.y - 80))
	_check_context(game, view.size)

	game.order_status_label.hide()
	await _settle_layout()
	assert(is_equal_approx(panel.size.y, idle_height))
	_check_context(game, view.size)
	view.free()

func _check_siblings(container: Container) -> void:
	var previous := Rect2()
	for child: Control in container.get_children():
		if child.visible:
			var bounds := child.get_global_rect()
			assert(bounds.has_area() and container.get_global_rect().encloses(bounds), str(child))
			assert(not previous.intersects(bounds), "Flight HUD elements overlap: %s and %s" % [previous, bounds])
			previous = bounds

func _check_corners(game: Node, view_size: Vector2i) -> void:
	var panel: PanelContainer = game.flight_telemetry_panel
	var minimap := HUD.minimap_rect(Vector2(view_size)).grow(HUD.MINIMAP_FRAME)
	assert(panel.position == Vector2(22, 22))
	assert(minimap.position.x == panel.position.x and minimap.end.y == view_size.y - 22.0)
	assert(not panel.get_global_rect().intersects(minimap))
	for readout: Control in [game.credits_label, game.speed_label, game.hull_readout.bar, game.shield_readout.bar]:
		assert(panel.is_ancestor_of(readout))
	_check_siblings(panel.get_child(0))

func _check_context(game: Node, view_size: Vector2i) -> void:
	var context: Rect2 = game.hyperjump_context_button.get_global_rect()
	assert(Rect2(Vector2.ZERO, Vector2(view_size)).encloses(context))
	assert(not game.flight_hud_panel.get_global_rect().intersects(context))
	assert(not game.flight_telemetry_panel.get_global_rect().intersects(context))
	assert(not HUD.minimap_rect(Vector2(view_size)).grow(HUD.MINIMAP_FRAME).intersects(context))

func _settle_layout() -> void:
	for frame in range(4):
		await process_frame
