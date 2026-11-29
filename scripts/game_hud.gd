extends RefCounted
## Transitional controller: operates on the game node, which still owns shared state.

const MINIMAP_VIEW_MULTIPLIER := 4.0
const MINIMAP_SIZE := Vector2(280, 196)
const MINIMAP_INSET := 30.0
const MINIMAP_FRAME := 8.0

var game

func _init(owner) -> void:
	game = owner

static func _minimap_chart(map_rect: Rect2, view_size: Vector2, player_position: Vector2) -> Transform2D:
	var span := view_size * MINIMAP_VIEW_MULTIPLIER
	# Fit the wider view without stretching when the viewport and map have different aspect ratios.
	var map_scale := minf(map_rect.size.x / span.x, map_rect.size.y / span.y)
	return Transform2D(0.0, Vector2.ONE * map_scale, 0.0, map_rect.get_center() - player_position * map_scale)

static func minimap_rect(view_size: Vector2) -> Rect2:
	return Rect2(Vector2(MINIMAP_INSET, view_size.y - MINIMAP_INSET - MINIMAP_SIZE.y), MINIMAP_SIZE)

func _center_banner(size: Vector2, banner_size: Vector2, top: float) -> Rect2:
	var right_hud: Rect2 = game.flight_hud_panel.get_global_rect()
	var left_hud: Rect2 = game.flight_telemetry_panel.get_global_rect()
	var banner := Rect2(Vector2((size.x - banner_size.x) * 0.5, top), banner_size)
	var left := left_hud.end.x + 12.0
	var right := right_hud.position.x - 12.0
	if right - left >= banner_size.x:
		banner.position.x = clampf(banner.position.x, left, right - banner_size.x)
	else:
		for hud in [left_hud, right_hud]:
			if banner.intersects(hud.grow(12.0)):
				banner.position.y = hud.end.y + 12.0
	return banner

func _draw_hud(size: Vector2) -> void:
	var font = ThemeDB.fallback_font
	var show_wave: bool = game._enemy_waves_enabled() or game.wave_number > 0
	var wave_banner := Rect2()
	if show_wave:
		wave_banner = _center_banner(size, Vector2(240.0, 54.0), 24.0)
		game.draw_rect(wave_banner, Color(0.025, 0.06, 0.1, 0.88))
		game.draw_string(font, wave_banner.position + Vector2(10.0, 23.0), "WAVE %d" % game.wave_number, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 16, Color("e4f5ff"))
	var map_rect := minimap_rect(size)
	game.draw_rect(map_rect.grow(MINIMAP_FRAME), Color(0.025, 0.06, 0.1, 0.88))
	game.draw_rect(map_rect, Color(0.05, 0.11, 0.16, 0.95))
	for i in range(1, 4):
		var x = map_rect.position.x + map_rect.size.x * i / 4.0
		var y = map_rect.position.y + map_rect.size.y * i / 4.0
		game.draw_line(Vector2(x, map_rect.position.y), Vector2(x, map_rect.end.y), Color(0.3, 0.55, 0.65, 0.2))
		game.draw_line(Vector2(map_rect.position.x, y), Vector2(map_rect.end.x, y), Color(0.3, 0.55, 0.65, 0.2))
	game.draw_rect(map_rect, Color(0.35, 0.65, 0.75, 0.6), false, 1.0)
	var view_size: Vector2 = size / game.camera_zoom
	var chart := _minimap_chart(map_rect, view_size, game.ship_position)
	var marker_area := map_rect.grow(-4.0)
	game.solar_system.draw_minimap(game, chart, map_rect, game.elapsed)
	for i in range(game.fleet.size()):
		if i != game.active_fleet_index and game._ship_in_active_zone(game.fleet[i]):
			var point := chart * (game._ship_local(game.fleet[i]) as Vector2)
			if marker_area.has_point(point):
				game.draw_circle(point, 3.0, Color("87e5bf"))
	var view_marker_size := view_size * chart.x.x
	var view_marker := Rect2(chart * (game._camera_center() as Vector2) - view_marker_size * 0.5, view_marker_size)
	view_marker = view_marker.intersection(map_rect.grow(-1.0))
	if view_marker.has_area():
		game.draw_rect(view_marker, Color(0.48, 0.78, 0.91, 0.7), false, 1.0)
	var neutral_count = 0
	var hostile_count = 0
	for i in range(game.enemies.size()):
		var enemy: Dictionary = game.enemies[i]
		if not enemy.alive:
			continue
		if enemy.hostile:
			hostile_count += 1
		else:
			neutral_count += 1
		var point := chart * (enemy.position as Vector2)
		if marker_area.has_point(point):
			var marker_color = game.HOSTILE_SHIP_COLOR if enemy.hostile else game.NEUTRAL_SHIP_COLOR
			game.draw_circle(point, 3.5 if i == game.selected_enemy else 2.5, marker_color)
	var wave_status = "%d NEUTRAL  ·  %d HOSTILE" % [neutral_count, hostile_count]
	if game.enemy_wave_timer >= 0.0:
		wave_status = "NEXT WAVE IN %d" % int(ceil(game.enemy_wave_timer))
	if show_wave:
		game.draw_string(font, wave_banner.position + Vector2(10.0, 43.0), wave_status, HORIZONTAL_ALIGNMENT_CENTER, 220.0, 11, Color("91aebe"))
	if game.hyperjump_time >= 0.0 or game.elapsed < game.hyperjump_arrival_until:
		var nearby_system: int = game.asteroid_system
		var navigation_text = "Arrived in %s" % game.solar_system.systems[nearby_system].name
		if game.hyperjump_time >= 0.0:
			var destination: String = game.solar_system.systems[game.hyperjump_destination].name
			navigation_text = "Hyperjump to %s" % destination if game.debug_sandbox else "%s · %s" % [game._jump_phase_text(game.hyperjump_time), destination]
		var navigation_banner := _center_banner(size, Vector2(340.0, 38.0), maxf(92.0, wave_banner.end.y + 14.0))
		game.draw_rect(navigation_banner, Color("102434"))
		game.draw_string(font, navigation_banner.position + Vector2(0.0, 25.0), navigation_text, HORIZONTAL_ALIGNMENT_CENTER, navigation_banner.size.x, 16, game.HYPERJUMP_COLOR)
	var player_on_map := map_rect.get_center()
	if game.hyperjump_time >= 0.0:
		var route := chart * (game.hyperjump_arrival as Vector2) - player_on_map
		var edge_ratio: Vector2 = route.abs() / (map_rect.size * 0.5 - Vector2.ONE)
		var route_end := player_on_map + route / maxf(1.0, maxf(edge_ratio.x, edge_ratio.y))
		game.draw_dashed_line(player_on_map, route_end, Color(game.HYPERJUMP_COLOR, 0.55), 1.0, 4.0)
	var forward = Vector2.from_angle(game.heading)
	var side = forward.orthogonal()
	game.draw_colored_polygon(PackedVector2Array([player_on_map + forward * 7.0, player_on_map - forward * 5.0 + side * 4.0, player_on_map - forward * 5.0 - side * 4.0]), Color("e0f9ff"))
	if game.hyperjump_time < 0.0:
		var order_label: String = game.KEY_BINDINGS.label("flight_order").to_upper()
		var navigation_hint := order_label + " TO ISSUE ORDERS"
		if not game.debug_sandbox:
			navigation_hint += "  ·  %s GALAXY MAP" % game.KEY_BINDINGS.label("galaxy_map").to_upper()
		if game.sustained_boost_enabled:
			navigation_hint = "BOOST  ·  " + order_label + (" TO CHANGE DESTINATION" if game.boost_destination_active else " A DESTINATION")
		var show_pilot_hint: bool = game.manual_flight and not game._combat_locked()
		var hint_position := map_rect.position - Vector2(0.0, MINIMAP_FRAME + 8.0)
		game.draw_string(font, hint_position - Vector2(0.0, 18.0 if show_pilot_hint else 0.0), navigation_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("a6bce8"))
		if show_pilot_hint:
			var bindings = game.KEY_BINDINGS
			var pilot_hint := "%s THRUST  ·  %s BRAKE  ·  %s / %s TURN  ·  %s FIRE" % [
				bindings.label("manual_thrust"), bindings.label("manual_brake"), bindings.label("manual_turn_left"),
				bindings.label("manual_turn_right"), bindings.label("manual_fire").to_upper()]
			game.draw_string(font, hint_position, pilot_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("a6bce8"))
	game._draw_resources(size, font)

func refresh_telemetry() -> void:
	var weapon_name: String = game.WEAPON_SLOTS[game.selected_weapon - 1].name
	var weapon_color := Color("ffd078")
	if game.selected_weapon == 3 and game.cached_turret_mounts.any(func(mount: Dictionary) -> bool: return mount.turret == game.MODULES.CRUISER_MACHINE_LASER):
		weapon_name = "MACHINE LASER"
		weapon_color = game.CRUISER_LASER_COLOR
	game.weapon_label.text = "WEAPON %d: %s" % [game.selected_weapon, weapon_name]
	if game.weapon_label.get_theme_color("font_color") != weapon_color:
		game.weapon_label.add_theme_color_override("font_color", weapon_color)
	game.credits_label.text = "CREDITS  %d" % game.missions.board.credits
	_refresh_status_bar(game.shield_readout, game.player_shield, game._player_max_shield())
	_refresh_status_bar(game.hull_readout, game.player_hull, game._player_max_hull())
	game.speed_label.text = game._format_speed(game.velocity.length())
	if game.debug_sandbox:
		var average: String = game._format_speed(game.debug_tuning.average_speed())
		var peak: String = game._format_speed(game.debug_tuning.peak_speed)
		game.debug_speed_label.text = "AVG (5 SIM S) %s  ·  PEAK %s" % [average, peak]
		game.debug_turn_label.text = "TURN %+.1f°/s  ·  THROTTLE %.0f%%" % [rad_to_deg(game.angular_velocity), game.thrust * 100.0]

func _refresh_status_bar(readout: Dictionary, value: float, capacity: float) -> void:
	var bar: ProgressBar = readout.bar
	bar.max_value = maxf(capacity, 1.0)
	bar.value = value
	readout.amount.text = str(ceili(value))

func _format_speed(world_units_per_second: float) -> String:
	var metres_per_second = world_units_per_second / game.MODULES.WORLD_UNITS_PER_METER * game.DISPLAY_SPEED_SCALE
	if metres_per_second >= 1000.0:
		return "%.2f km/s" % (metres_per_second / 1000.0)
	return "%.1f m/s" % metres_per_second

func _draw_resources(size: Vector2, font: Font) -> void:
	var origin = Vector2(size.x - 300, size.y - 170)
	var cargo: Dictionary = game._selected_ship_cargo()
	var panel = Rect2(origin, Vector2(270, 132))
	game.draw_rect(panel, Color(0.025, 0.06, 0.1, 0.92))
	game.draw_rect(panel, Color(0.23, 0.39, 0.48, 0.65), false, 1.0)
	if cargo.is_empty():
		game.draw_string(font, origin + Vector2(18, 24), "SELECT A SHIP TO VIEW CARGO", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("88a7b9"))
		return
	game.draw_string(font, origin + Vector2(18, 22), cargo.name, HORIZONTAL_ALIGNMENT_LEFT, 234, 14, Color("c4d5dd"))
	var freight := int(cargo.get("contracts", 0))
	var hold := "CARGO  %d / %d" % [cargo.iron + cargo.tritium + freight, cargo.capacity]
	if freight > 0:
		hold += "  ·  %d freight" % freight
	game.draw_string(font, origin + Vector2(18, 42), hold, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("88a7b9"))
	game.draw_line(origin + Vector2(18, 52), origin + Vector2(252, 52), Color(0.4, 0.6, 0.7, 0.18), 1.0)
	var iron_icon = origin + Vector2(25, 74)
	game.draw_colored_polygon(PackedVector2Array([iron_icon + Vector2(0, -7), iron_icon + Vector2(7, 0), iron_icon + Vector2(0, 7), iron_icon + Vector2(-7, 0)]), Color("d39b73"))
	game.draw_string(font, origin + Vector2(42, 79), "IRON", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c4d5dd"))
	game.draw_string(font, origin + Vector2(154, 79), "%d" % cargo.iron, HORIZONTAL_ALIGNMENT_RIGHT, 96, 17, Color("f1d3b8"))
	var tritium_icon = origin + Vector2(25, 107)
	game.draw_arc(tritium_icon, 7.0, 0.0, TAU, 24, Color("c994ff"), 1.5, true)
	game.draw_circle(tritium_icon, 2.5, Color("e7cdff"))
	game.draw_string(font, origin + Vector2(42, 112), "TRITIUM", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("c4d5dd"))
	game.draw_string(font, origin + Vector2(154, 112), "%d" % cargo.tritium, HORIZONTAL_ALIGNMENT_RIGHT, 96, 17, Color("dfb8ff"))

