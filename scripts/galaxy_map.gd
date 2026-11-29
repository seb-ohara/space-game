extends CanvasLayer

signal jump_requested(destination: int)

const SYSTEM_SUMMARY := preload("res://scripts/galaxy_system_summary.gd")

class StarChart extends Control:
	signal picked(index: int)
	signal view_changed(zoom: float)

	const CLOUD := preload("res://scripts/galaxy_cloud.gd")
	const GALAXY := preload("res://scripts/galaxy_generator.gd")
	const CLOUD_COMPOSITE := preload("res://scripts/galaxy_cloud_cache.gdshader")
	const CLOUD_MOTION_PIXELS := 1280
	const CLOUD_DETAIL_PIXELS := 3200
	const CLOUD_OVERSCAN := 0.14
	const CLOUD_SETTLE_SECONDS := 0.18
	const MAX_ZOOM := 25.0
	const ZOOM_STEP := 1.18
	const LABEL_ZOOM := 12.5
	const MAX_LABELS := 48
	const CURRENT_COLOR := Color("76eccb")
	const SELECTED_COLOR := Color("a6e5ff")
	const MARKER_OUTLINE := Color("080e19", 0.98)
	var systems: Array[Dictionary] = []
	var bounds := Rect2()
	var current := -1
	var selected := -1
	var hovered := -1
	var travel_from := -1
	var travel_to := -1
	var travel_progress := 0.0
	var drive_charge := 0.0
	var zoom := 1.0
	var focus_point := Vector2.ZERO
	var drag_button := MOUSE_BUTTON_NONE
	var drag_start := Vector2.ZERO
	var last_pointer := Vector2.ZERO
	var dragged := false
	var cloud := CLOUD.new()
	var cloud_cache := SubViewport.new()
	var cloud_space := Node2D.new()
	var cloud_display := TextureRect.new()
	var cloud_settle := Timer.new()
	var cloud_cache_active := false
	var cloud_cached_camera := Transform2D.IDENTITY
	var cloud_cached_area := Rect2()
	var route_layer := Node2D.new()
	var dots := Node2D.new()
	var markers := Node2D.new()
	var names := Node2D.new()
	var dot_texture: ImageTexture
	var dot_radius := 2.0
	var system_points := PackedVector2Array()
	var visible_indices := PackedInt32Array()
	var marker_colors := PackedColorArray()
	var background_stars := PackedVector2Array()
	var layout: Dictionary

	func _ready() -> void:
		clip_contents = true
		_setup_cloud_cache()
		dot_texture = _make_marker_texture()
		dots.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(route_layer)
		add_child(dots)
		add_child(markers)
		add_child(names)
		route_layer.draw.connect(_draw_route)
		dots.draw.connect(_draw_system_dots)
		markers.draw.connect(_draw_markers)
		names.draw.connect(_draw_visible_names)
		resized.connect(_refresh_view)
		resized.connect(queue_redraw)
		mouse_exited.connect(func(): _set_hover(-1))
		var rng := RandomNumberGenerator.new()
		rng.seed = 31575
		for i in 380:
			background_stars.append(Vector2(rng.randf(), rng.randf()))

	func _setup_cloud_cache() -> void:
		cloud_cache.size = Vector2i(2, 2)
		cloud_cache.disable_3d = true
		cloud_cache.transparent_bg = true
		cloud_cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(cloud_cache)
		cloud_cache.add_child(cloud_space)
		cloud_space.add_child(cloud)
		cloud.atmosphere.set_shader_parameter("atlas_detail", true)
		var composite := ShaderMaterial.new()
		composite.shader = CLOUD_COMPOSITE
		cloud_display.material = composite
		cloud_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cloud_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cloud_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		cloud_display.texture = cloud_cache.get_texture()
		add_child(cloud_display)
		cloud_display.hide()
		cloud_settle.one_shot = true
		cloud_settle.timeout.connect(func(): _render_cloud_cache(CLOUD_DETAIL_PIXELS))
		add_child(cloud_settle)

	func set_cloud_cache_active(active: bool) -> void:
		cloud_cache_active = active
		cloud_settle.stop()
		cloud_display.visible = active and cloud.configured
		if cloud_display.visible:
			_update_cloud_view(_layout_points())
		else:
			cloud_cache.render_target_update_mode = SubViewport.UPDATE_DISABLED
			cloud_cache.size = Vector2i(2, 2)
			cloud_cached_area = Rect2()

	func _update_cloud_view(camera: Transform2D) -> void:
		if not cloud_cache_active or not cloud.configured or size.x < 2.0 or size.y < 2.0:
			return
		# Reproject the cached patch while panning or making a small zoom step.
		# Overscan means most camera moves only change a textured quad, not the shader.
		var ratio := camera.x.x / cloud_cached_camera.x.x
		var origin := camera.origin - cloud_cached_camera.origin * ratio
		var reprojection := Rect2(origin + cloud_cached_area.position * ratio, cloud_cached_area.size * ratio)
		if cloud_cached_area.has_area() and ratio >= 0.74 and ratio <= 1.40 and reprojection.encloses(Rect2(Vector2.ZERO, size).grow(1.0)):
			cloud_display.position = reprojection.position
			cloud_display.size = reprojection.size
		else:
			_render_cloud_cache(CLOUD_MOTION_PIXELS)
		cloud_settle.start(CLOUD_SETTLE_SECONDS)

	func _render_cloud_cache(max_dimension: int) -> void:
		if not cloud_cache_active or not cloud.configured or size.x < 2.0 or size.y < 2.0:
			return
		var margin := (size * CLOUD_OVERSCAN).ceil()
		cloud_cached_area = Rect2(-margin, size + margin * 2.0)
		cloud_cached_camera = _layout_points()
		var pixels := get_viewport().get_stretch_transform().basis_xform(cloud_cached_area.size).abs()
		var factor := minf(1.0, float(max_dimension) / maxf(2.0, maxf(pixels.x, pixels.y)))
		var target_size := Vector2i((pixels * factor).round()).max(Vector2i(2, 2))
		if cloud_cache.size != target_size:
			cloud_cache.size = target_size
		cloud_space.scale = Vector2(target_size) / cloud_cached_area.size
		cloud_space.position = margin * cloud_space.scale
		cloud.show_cloud(cloud_cached_camera, 1.75, 1.31)
		cloud_display.position = cloud_cached_area.position
		cloud_display.size = cloud_cached_area.size
		# Hover, jump animation and idle frames all reuse this texture unchanged.
		cloud_cache.render_target_update_mode = SubViewport.UPDATE_ONCE

	func configure(data: Dictionary) -> void:
		if is_same(data, layout):
			return
		layout = data
		systems = data.systems
		marker_colors.clear()
		for system in systems:
			marker_colors.append(_system_marker_color(system))
		cloud.configure(data)
		cloud_cached_area = Rect2()
		cloud_display.visible = cloud_cache_active and cloud.configured
		var first: Vector2 = systems[0].center
		var extent := Rect2(first, Vector2.ZERO)
		for system in systems:
			extent = extent.expand(system.center)
		if cloud.configured:
			var half_cloud: Vector2 = cloud.galaxy_scale * 1.06
			extent = extent.merge(Rect2(cloud.galaxy_center - half_cloud, half_cloud * 2.0))
		elif systems.size() == 1:
			extent = Rect2(Vector2.ZERO, data.world_size)
		bounds = extent.grow(maxf(extent.size.length() * 0.04, 1.0))
		fit()

	func fit() -> void:
		zoom = 1.0
		focus_point = bounds.get_center()
		_refresh_view()

	func _layout_points() -> Transform2D:
		var room := (size - Vector2(60, 60)).max(Vector2.ONE)
		var scale_factor := minf(room.x / bounds.size.x, room.y / bounds.size.y) * zoom
		return Transform2D(0.0, Vector2.ONE * scale_factor, 0.0, size * 0.5 - focus_point * scale_factor)

	func _refresh_view() -> void:
		if systems.is_empty():
			return
		var camera := _layout_points()
		_update_cloud_view(camera)
		_project_systems(camera)
		if not dragged:
			_set_hover(_star_at(get_local_mouse_position()) if get_viewport().gui_get_hovered_control() == self else -1)
		route_layer.queue_redraw()
		dots.queue_redraw()
		markers.queue_redraw()
		names.queue_redraw()
		view_changed.emit(zoom)

	func zoom_at(multiplier: float, pointer: Vector2) -> void:
		var next_zoom := clampf(zoom * multiplier, 1.0, MAX_ZOOM)
		if is_equal_approx(next_zoom, zoom):
			return
		var scale_factor := _layout_points().x.x
		var ratio := next_zoom / zoom
		focus_point += (pointer - size * 0.5) / scale_factor * (1.0 - 1.0 / ratio)
		focus_point = focus_point.clamp(bounds.position, bounds.end)
		zoom = next_zoom
		_refresh_view()

	func _pan(pixels: Vector2) -> void:
		var next_focus := (focus_point - pixels / _layout_points().x.x).clamp(bounds.position, bounds.end)
		if next_focus != focus_point:
			focus_point = next_focus
			_refresh_view()

	func reveal(index: int, obscured := Rect2()) -> void:
		var point: Vector2 = systems[index].center
		var screen_point := _layout_points() * point
		if not Rect2(Vector2.ZERO, size).grow(-40.0).has_point(screen_point) or obscured.has_point(screen_point):
			focus_point = point
			_refresh_view()

	func frame_route(source: int, destination: int) -> void:
		var start: Vector2 = systems[source].center
		var end: Vector2 = systems[destination].center
		var inset := Rect2(Vector2.ZERO, size).grow(-44.0)
		var camera := _layout_points()
		if inset.has_point(camera * start) and inset.has_point(camera * end):
			return
		var span := (end - start).abs().max(Vector2.ONE)
		var room := (size - Vector2(110.0, 110.0)).max(Vector2.ONE)
		zoom = clampf(minf(room.x / span.x, room.y / span.y) / (camera.x.x / zoom), 1.0, zoom)
		focus_point = start.lerp(end, 0.5)
		_refresh_view()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("070910"))
		for i in background_stars.size():
			var position_on_chart := background_stars[i] * size
			var color := Color("f3c7ad") if i % 6 == 0 else Color("b4cce6")
			if i % 23 == 0:
				draw_circle(position_on_chart, 2.1, Color(color, 0.14), true, -1.0, true)
				draw_circle(position_on_chart, 0.95, Color(color, 0.58), true, -1.0, true)
			else:
				draw_circle(position_on_chart, 0.48 if i % 3 == 0 else 0.66, Color(color, 0.30 if i % 7 == 0 else 0.15), true, -1.0, true)

	func _make_marker_texture() -> ImageTexture:
		# Shared antialiased sprite: batch the points without tessellating two circles per star.
		const EDGE := 40
		var image := Image.create_empty(EDGE, EDGE, false, Image.FORMAT_RGBA8)
		var center := Vector2.ONE * (EDGE - 1) * 0.5
		for y in EDGE:
			for x in EDGE:
				var r := Vector2(x, y).distance_to(center) / center.x
				var shade := lerpf(0.038, 1.0, 1.0 - smoothstep(0.61, 0.72, r))
				image.set_pixel(x, y, Color(shade, shade, shade, 1.0 - smoothstep(0.86, 1.0, r)))
		return ImageTexture.create_from_image(image)

	func _highlight_radius() -> float:
		return dot_radius / 0.665 + 5.5

	func _pick_radius() -> float:
		return maxf(12.0, _highlight_radius() + 2.0)

	func _project_systems(camera: Transform2D) -> void:
		var overview_radius := maxf(1.65, 2.5 - log(maxf(1.0, systems.size() / 30.0)) * 0.25)
		dot_radius = overview_radius + 1.1 * log(zoom) / log(2.0)
		var padded := Rect2(Vector2.ZERO, size).grow(_pick_radius() + 2.0)
		system_points.resize(systems.size())
		visible_indices.clear()
		for index in systems.size():
			var point: Vector2 = camera * systems[index].center
			system_points[index] = point
			if padded.has_point(point):
				visible_indices.append(index)

	func _draw_system_dots() -> void:
		var half := Vector2.ONE * (dot_radius / 0.665)
		for index in visible_indices:
			dots.draw_texture_rect(dot_texture, Rect2(system_points[index] - half, half * 2.0), false, marker_colors[index])

	func _draw_visible_names() -> void:
		if hovered >= 0 or zoom >= LABEL_ZOOM:
			_draw_system_labels(_layout_system_labels(system_points, visible_indices, Rect2(Vector2.ZERO, size), dot_radius))

	func _draw_route() -> void:
		var source := travel_from if travel_from >= 0 else current
		var destination := travel_to if travel_to >= 0 else selected
		if not system_points.is_empty() and source >= 0 and destination >= 0 and source != destination:
			route_layer.draw_dashed_line(system_points[source], system_points[destination], Color("8cd5f2", 0.55), 1.3, 4.0)

	func _draw_markers() -> void:
		if system_points.is_empty():
			return
		var ring_radius := _highlight_radius()
		var padded := Rect2(Vector2.ZERO, size).grow(ring_radius + 2.0)
		var source := travel_from if travel_from >= 0 else current
		var destination := travel_to if travel_to >= 0 else selected
		var highlights := [current]
		if selected >= 0 and selected != current:
			highlights.append(selected)
		if hovered >= 0 and hovered not in highlights:
			highlights.append(hovered)
		for index in highlights:
			if index < 0 or not padded.has_point(system_points[index]):
				continue
			var tint := CURRENT_COLOR if index == current else SELECTED_COLOR if index == selected else Color("eef7ff")
			markers.draw_arc(system_points[index], ring_radius, 0.0, TAU, 32, MARKER_OUTLINE, 3.4, true)
			markers.draw_arc(system_points[index], ring_radius, 0.0, TAU, 32, tint, 1.4, true)
		if source >= 0:
			var start := system_points[source]
			var end := system_points[destination] if destination >= 0 else start
			var direction := start.direction_to(end) if start != end else Vector2.UP
			var point := start.lerp(end, pow(travel_progress, 2.1)) if travel_to >= 0 else start
			if padded.has_point(point):
				_draw_ship(point, direction, start)

	func _system_marker_color(system: Dictionary) -> Color:
		match int(system.kind):
			GALAXY.BodyKind.RED_DWARF: return Color("ff635d")
			GALAXY.BodyKind.RED_GIANT: return Color("ff9c60")
			GALAXY.BodyKind.RED_SUPERGIANT: return Color("ff7482")
			GALAXY.BodyKind.BLUE_DWARF, GALAXY.BodyKind.BLUE_GIANT: return Color("7ab7ff")
			GALAXY.BodyKind.BLUE_SUPERGIANT: return Color("93deff")
			GALAXY.BodyKind.WHITE_DWARF: return Color("f4f6ff")
			GALAXY.BodyKind.NEUTRON_STAR: return Color("d8a9ff")
			_: return system.color # Main-sequence stars keep their temperature-based tint.

	func _layout_system_labels(positions: PackedVector2Array, visible_indices: PackedInt32Array, area: Rect2, dot_size: float) -> Array[Dictionary]:
		var labels: Array[Dictionary] = []
		var ring_gap := _highlight_radius() + 4.0
		if hovered >= 0 and area.has_point(positions[hovered]):
			_place_system_label(hovered, positions[hovered], ring_gap, area, labels, true)
		if zoom < LABEL_ZOOM:
			return labels
		var priority := [current] if current == selected else [current, selected]
		for index: int in priority:
			if index >= 0 and index != hovered and area.has_point(positions[index]):
				_place_system_label(index, positions[index], ring_gap, area, labels)
		for index in visible_indices:
			if labels.size() >= MAX_LABELS:
				break
			if index != hovered and index != current and index != selected and area.has_point(positions[index]):
				_place_system_label(index, positions[index], dot_size / 0.665 + 4.0, area, labels)
		return labels

	func _place_system_label(index: int, point: Vector2, gap: float, area: Rect2, labels: Array[Dictionary], highlight := false) -> void:
		var font := ThemeDB.fallback_font
		var font_size := 15 if highlight else 13
		var name_text: String = systems[index].name
		var text_size := font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var label_size := text_size + Vector2(10.0, 4.0)
		var top := -label_size.y * 0.5
		var left := -gap - label_size.x
		var bounds := area.grow(-6.0)
		for offset: Vector2 in [Vector2(gap, top), Vector2(left, top), Vector2(gap, gap), Vector2(left, gap), Vector2(gap, -gap - label_size.y), Vector2(left, -gap - label_size.y)]:
			var rect := Rect2(point + offset, label_size)
			if not bounds.encloses(rect) or labels.any(func(label: Dictionary) -> bool: return (label.rect as Rect2).intersects(rect)):
				continue
			labels.append({"index": index, "text": name_text, "rect": rect, "size": font_size, "highlight": highlight})
			return
		if highlight and bounds.size.x >= label_size.x and bounds.size.y >= label_size.y:
			var position := (point + Vector2(gap, top)).clamp(bounds.position, bounds.end - label_size)
			labels.append({"index": index, "text": name_text, "rect": Rect2(position, label_size), "size": font_size, "highlight": true})

	func _draw_system_labels(labels: Array[Dictionary]) -> void:
		var font := ThemeDB.fallback_font
		for label in labels:
			var rect: Rect2 = label.rect
			var baseline := rect.position + Vector2(5.0, 2.0 + font.get_ascent(label.size))
			if label.highlight:
				names.draw_rect(rect, Color("0a1423", 0.96))
			names.draw_string_outline(font, baseline, label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.size, 5, MARKER_OUTLINE)
			names.draw_string(font, baseline, label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.size, Color("f4f7fd") if label.highlight else Color("d0deec"))

	func _draw_ship(point: Vector2, direction: Vector2, start: Vector2) -> void:
		var side := direction.orthogonal()
		if drive_charge > 0.0:
			var radius := lerpf(6.0, 19.0, drive_charge)
			markers.draw_circle(point, radius, Color("66cfff", 0.07 * drive_charge), true, -1.0, true)
			markers.draw_arc(point, radius, 0.0, TAU, 32, Color("9fe3ff", 0.46 * drive_charge), 1.25, true)
		if travel_progress > 0.0 and travel_progress < 1.0:
			var trail := minf(point.distance_to(start), 12.0 + travel_progress * 42.0)
			markers.draw_line(point - direction * trail, point, Color("68ccff", 0.55), 1.6, true)
		var icon_scale := lerpf(1.0, 1.42, log(zoom) / log(MAX_ZOOM))
		var hull := PackedVector2Array([point + direction * 7.0 * icon_scale, point + (-direction * 5.0 + side * 4.5) * icon_scale,
			point - direction * 3.0 * icon_scale, point + (-direction * 5.0 - side * 4.5) * icon_scale])
		markers.draw_colored_polygon(hull, Color("e8faff"))

	func _star_at(pointer: Vector2) -> int:
		var nearest := -1
		var radius := _pick_radius()
		var distance := radius * radius
		for index in visible_indices:
			var candidate := system_points[index].distance_squared_to(pointer)
			if candidate < distance:
				nearest = index
				distance = candidate
		return nearest

	func _set_hover(index: int) -> void:
		if not dragged:
			mouse_default_cursor_shape = CURSOR_POINTING_HAND if index >= 0 else CURSOR_DRAG
		if hovered != index:
			hovered = index
			markers.queue_redraw()
			names.queue_redraw()

	func reset_pointer() -> void:
		drag_button = MOUSE_BUTTON_NONE
		dragged = false
		_set_hover(-1)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			reset_pointer()

	func _gui_input(event: InputEvent) -> void:
		if systems.is_empty():
			return
		if event is InputEventMagnifyGesture and event.factor > 0.0:
			zoom_at(event.factor, event.position)
		elif event is InputEventPanGesture and not is_zero_approx(event.delta.y):
			zoom_at(pow(ZOOM_STEP, -event.delta.y / 32.0), event.position)
		elif event is InputEventMouseButton:
			if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var direction := 1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
				zoom_at(pow(ZOOM_STEP, direction * (event.factor if event.factor > 0.0 else 1.0)), event.position)
			elif event.pressed and drag_button == MOUSE_BUTTON_NONE and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE]:
				drag_button = event.button_index
				drag_start = event.position
				last_pointer = event.position
			elif not event.pressed and event.button_index == drag_button:
				var picked_index := _star_at(event.position) if not dragged and drag_button == MOUSE_BUTTON_LEFT and Rect2(Vector2.ZERO, size).has_point(event.position) else -1
				reset_pointer()
				_set_hover(_star_at(event.position))
				if picked_index >= 0:
					picked.emit(picked_index)
			else:
				return
		elif event is InputEventMouseMotion:
			if drag_button != MOUSE_BUTTON_NONE and (dragged or event.position.distance_squared_to(drag_start) >= 25.0):
				var previous := last_pointer if dragged else drag_start
				dragged = true
				_pan(event.position - previous)
				_set_hover(-1)
				mouse_default_cursor_shape = CURSOR_MOVE
			else:
				_set_hover(_star_at(event.position))
			last_pointer = event.position
		else:
			return
		accept_event()

const MAX_SUGGESTIONS := 7
const PAN_SPEED := 600.0

var chart := StarChart.new()
var search := LineEdit.new()
var suggestions_panel := PanelContainer.new()
var suggestions := ItemList.new()
var jump := Button.new()
var status := Label.new()
var current_label := Label.new()
var summary_slot := Control.new()
var system_summary := SYSTEM_SUMMARY.new()
var estimate_jump: Callable
var read_contents: Callable

func _ready() -> void:
	layer = 8
	add_child(chart)
	chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chart.focus_mode = Control.FOCUS_ALL
	chart.picked.connect(_select_system)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	var overlay := VBoxContainer.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(overlay)
	_build_search(overlay)
	summary_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay.add_child(summary_slot)
	summary_slot.add_child(system_summary)
	summary_slot.resized.connect(_layout_system_summary)
	_build_flight_overlay(overlay)
	visibility_changed.connect(func():
		set_process(visible)
		chart.set_cloud_cache_active(visible)
		chart.reset_pointer()
		if not visible:
			suggestions_panel.hide())
	hide()

func _build_search(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	search.placeholder_text = "Search systems…"
	search.custom_minimum_size = Vector2(360.0, 38.0)
	row.add_child(search)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_chart_button(row, "Close", "Close galaxy map", hide)
	search.text_changed.connect(func(_text: String): _refresh_suggestions())
	search.focus_entered.connect(_refresh_suggestions)
	search.focus_exited.connect(suggestions_panel.hide)
	search.text_submitted.connect(func(_text: String):
		if suggestions_panel.visible and suggestions.item_count > 0:
			_choose_suggestion(suggestions.get_selected_items()[0] if suggestions.is_anything_selected() else 0))
	search.gui_input.connect(_search_key_input)
	search.item_rect_changed.connect(_position_suggestions)
	# A top-level control on this layer keeps the dropdown above the chart for both drawing and input.
	add_child(suggestions_panel)
	suggestions_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	suggestions.auto_height = true
	suggestions.focus_mode = Control.FOCUS_NONE
	suggestions.item_selected.connect(_choose_suggestion)
	suggestions_panel.add_child(suggestions)
	suggestions_panel.hide()

func _search_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and event.keycode in [KEY_UP, KEY_DOWN]):
		return
	if not suggestions_panel.visible or suggestions.item_count == 0:
		return
	var selected := suggestions.get_selected_items()
	var row := selected[0] if not selected.is_empty() else -1
	row = clampi(row + (1 if event.keycode == KEY_DOWN else -1), 0, suggestions.item_count - 1)
	suggestions.select(row)
	suggestions.ensure_current_is_visible()
	search.accept_event()

func _process(delta: float) -> void:
	if search.has_focus() or chart.drag_button != MOUSE_BUTTON_NONE:
		return
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if direction != Vector2.ZERO:
		chart._pan(-direction.normalized() * PAN_SPEED * minf(delta, 0.05))

func _build_flight_overlay(parent: Control) -> void:
	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 14)
	parent.add_child(footer)
	var navigation := VBoxContainer.new()
	navigation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_child(navigation)
	current_label.add_theme_font_size_override("font_size", 20)
	current_label.add_theme_color_override("font_color", StarChart.CURRENT_COLOR)
	_style_hud_text(current_label)
	navigation.add_child(current_label)
	var hint := Label.new()
	hint.text = "WASD / drag to pan  ·  Scroll / pinch to zoom"
	hint.add_theme_color_override("font_color", Color("a6bdd3"))
	_style_hud_text(hint)
	navigation.add_child(hint)
	_build_chart_toolbar(navigation)
	var course := VBoxContainer.new()
	course.mouse_filter = Control.MOUSE_FILTER_IGNORE
	course.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	course.alignment = BoxContainer.ALIGNMENT_END
	footer.add_child(course)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.add_theme_font_size_override("font_size", 17)
	status.add_theme_color_override("font_color", StarChart.SELECTED_COLOR)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_style_hud_text(status)
	course.add_child(status)
	jump.text = "Jump"
	jump.custom_minimum_size = Vector2(126, 38)
	jump.size_flags_horizontal = Control.SIZE_SHRINK_END
	jump.pressed.connect(func(): jump_requested.emit(chart.selected))
	course.add_child(jump)

func _style_hud_text(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color("070f1b"))
	label.add_theme_constant_override("outline_size", 5)

func _build_chart_toolbar(parent: Control) -> void:
	var toolbar := HBoxContainer.new()
	toolbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toolbar.add_theme_constant_override("separation", 8)
	parent.add_child(toolbar)
	var minus := _chart_button(toolbar, "−", "Zoom out", func(): chart.zoom_at(1.0 / StarChart.ZOOM_STEP, chart.size * 0.5))
	var percentage := Label.new()
	percentage.custom_minimum_size.x = 50.0
	percentage.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_text(percentage)
	toolbar.add_child(percentage)
	var plus := _chart_button(toolbar, "+", "Zoom in", func(): chart.zoom_at(StarChart.ZOOM_STEP, chart.size * 0.5))
	_chart_button(toolbar, "Fit galaxy", "Show the whole galaxy", chart.fit)
	chart.view_changed.connect(func(value: float):
		percentage.text = "%d%%" % roundi(value * 100.0)
		minus.disabled = is_equal_approx(value, 1.0)
		plus.disabled = is_equal_approx(value, StarChart.MAX_ZOOM))

func _chart_button(parent: Control, text: String, tooltip: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.custom_minimum_size = Vector2(32.0, 32.0)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func open(data: Dictionary, current: int, estimate: Callable, contents: Callable) -> void:
	chart.configure(data)
	estimate_jump = estimate
	read_contents = contents
	system_summary.hide()
	chart.current = current
	chart.selected = -1
	chart.travel_from = -1
	chart.travel_to = -1
	chart.travel_progress = 0.0
	chart.drive_charge = 0.0
	search.editable = true
	search.clear()
	_refresh_suggestions()
	refresh(current)
	show()
	chart.grab_focus()

func refresh(current: int) -> void:
	chart.current = current
	current_label.text = "Current system: %s" % chart.systems[current].name
	chart.route_layer.queue_redraw()
	chart.markers.queue_redraw()
	chart.names.queue_redraw()
	if chart.travel_to >= 0:
		return
	var index := chart.selected
	var estimate: Dictionary = estimate_jump.call(index) if index >= 0 else {}
	var count := int(estimate.get("count", 0))
	jump.disabled = count == 0
	jump.text = "Jump %d Ships" % count if count > 1 else "Jump"
	if index < 0:
		status.text = ""
	elif count == 0:
		status.text = "%s · No selected ship can jump here." % chart.systems[index].name
	else:
		status.text = "%s  ·  Est. %s: %.1f sim s" % [chart.systems[index].name, "fleet arrival" if count > 1 else "jump time", float(estimate.seconds)]

func begin_travel(source: int, destination: int) -> void:
	system_summary.hide()
	chart.travel_from = source
	chart.travel_to = destination
	chart.selected = destination
	chart.frame_route(source, destination)
	chart.route_layer.queue_redraw()
	chart.markers.queue_redraw()
	search.editable = false
	jump.disabled = true
	jump.text = "Jumping…"
	update_travel(0.0, "Calculating jump route")

func update_travel(progress: float, caption: String, charge := 0.0) -> void:
	var next_progress := clampf(progress, 0.0, 1.0)
	if chart.travel_progress != next_progress or chart.drive_charge != charge:
		chart.travel_progress = next_progress
		chart.drive_charge = charge
		chart.markers.queue_redraw()
	status.text = "%s  ·  %s" % [caption, chart.systems[chart.travel_to].name]

func _refresh_suggestions() -> void:
	suggestions.clear()
	var query := search.text.strip_edges().to_lower()
	if query.is_empty() or not search.editable:
		suggestions_panel.hide()
		return
	var matches: Array[int] = []
	var partial: Array[int] = []
	for index in chart.systems.size():
		var lower_name: String = chart.systems[index].name.to_lower()
		if lower_name == query:
			matches.push_front(index)
		elif lower_name.begins_with(query):
			matches.append(index)
		elif query in lower_name:
			partial.append(index)
	matches.append_array(partial)
	for i in mini(MAX_SUGGESTIONS, matches.size()):
		var index := matches[i]
		var row := suggestions.add_item(str(chart.systems[index].name) + ("  ·  Current" if index == chart.current else ""))
		suggestions.set_item_metadata(row, index)
	suggestions_panel.visible = suggestions.item_count > 0
	_position_suggestions()

func _position_suggestions() -> void:
	if not suggestions_panel.visible:
		return
	var bar := search.get_global_rect()
	suggestions_panel.position = Vector2(bar.position.x, bar.end.y + 6.0)
	suggestions_panel.size = Vector2(bar.size.x, 0.0)

func _choose_suggestion(row: int) -> void:
	var index: int = suggestions.get_item_metadata(row)
	_select_system(index)
	var obscured := system_summary.get_global_rect()
	obscured.position -= chart.global_position
	chart.reveal(index, obscured)

func _layout_system_summary() -> void:
	if system_summary.visible:
		system_summary.fit_in(summary_slot.size)

func _select_system(index: int) -> void:
	if chart.travel_to >= 0:
		return
	chart.selected = index
	search.clear()
	suggestions_panel.hide()
	chart.grab_focus()
	system_summary.inspect_system(chart.systems[index], read_contents.call(index), index == chart.current)
	_layout_system_summary()
	refresh(chart.current)
