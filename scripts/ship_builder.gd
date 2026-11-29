extends Control

const BINDINGS := preload("res://scripts/key_bindings.gd")

signal closed
signal deploy(parts: Array)
signal library_requested
const MODULES := preload("res://scripts/ship_modules.gd")
const HULL_EDGES := preload("res://scripts/ship_hull_edges.gd")
const DECALS := preload("res://scripts/ship_decal_editor.gd")
enum DecalTool { BRUSH, FILL, ERASER, LINE, RECTANGLE, PICKER, CIRCLE }
const DECAL_MAX_SIZE := DECALS.MAX_DIAMETER
const DECAL_PALETTE_PATH := "user://decal_palette.cfg"
const DECAL_SWATCH_LIMIT := 12
const DECAL_PALETTES := {
	"Fleet markings": ["edf3f7", "a5b3bf", "536373", "171e29", "6bcaff", "246bcc", "42c5a1", "81af51", "f1d560", "f79748", "d34858", "9d79d4"],
	"Industrial": ["f4e5bd", "d2b58c", "aa8667", "63493e", "d99747", "e86438", "b9373f", "efbc28", "828d56", "4b625b", "617188", "252b32"],
	"High contrast": ["ffffff", "0c1017", "00dfff", "285cff", "a36bff", "f453ca", "ff4364", "ff8538", "ffe439", "a9ea3f", "00e5a1", "009897"],
}
const RANDOMIZER := preload("res://scripts/ship_randomizer.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")
const MENU_STYLE := preload("res://scripts/fleet_order_panel.gd")
const INSPECTOR := preload("res://scripts/ship_builder_inspector.gd")
const UI_BACKGROUND := Color("091319")
const UI_SHELL := Color("101c24")
const UI_GRID := Color("0c1720")
const UI_MARGIN := 16.0
const UI_GAP := 12.0
const STEP := MODULES.HULL_SUBDIVISIONS
const MIRROR_X := STEP - 1
const DEFAULT_ZOOM := 2.5
const GRID_ZOOM_STEP := 1.2
const TRACKPAD_PIXELS_PER_ZOOM_STEP := 32.0
const HISTORY_LIMIT := 50
# Edge shading is only 0.32 cells wide; skip it at blueprint overview zoom.
const MIN_EDGE_BAND_SPACING := 1.0
var initial_parts: Array = []
var performance_profile: Callable
var speed_unit := 1.0
var close_caption := "Return to flight"
var parts: Array = []:
	set(value):
		parts = value
		_invalidate_layout()
var layout_cache: Dictionary = {}
var validated_error: Variant = null
var preview_key: Array = []
var cached_preview: Dictionary = {}
var hull_mesh: ArrayMesh
var hull_mesh_dirty := true
var can_check_hull_additions: Variant = null
var saved_parts: Array = []
var exit_dialog: ConfirmationDialog
var saving_before_exit := false
var selected_type := "retro_plain"
var interior_view := false
var delete_all: Button
var part_rotation := 0
var part_flipped := false
var grid_zoom := DEFAULT_ZOOM
var grid_pan := Vector2.ZERO
var panning := false
var pan_last_position := Vector2.ZERO
var cursor_cell := Vector2i.ZERO
var cursor_position := Vector2.ZERO
var show_cursor := false
var painting := false
var erasing := false
var navigation_redraw_time := 0.0
var erase_area_active := false
var erase_area_start := Vector2i.ZERO
var erase_area_end := Vector2i.ZERO
var last_paint_cell := Vector2i.ZERO
var last_erase_cell := Vector2i.ZERO
var stretching := false
var stretch_start := Vector2i.ZERO
var stretch_end := Vector2i.ZERO
var stretch_index := -1
var stretch_rotation := 0
var status := "Start with Hull: click to place a tile, drag to build a panel, or choose Generate…"
var palette_buttons: Dictionary = {}
var category_labels: Dictionary = {}
var select_mode := false
var paint_mode := false
var symmetry_enabled := false
var selected_parts: Array[Dictionary] = []
var marquee_active := false
var marquee_start := Vector2i.ZERO
var marquee_end := Vector2i.ZERO
var moving_selection := false
var move_anchor := Vector2i.ZERO
var move_delta := Vector2i.ZERO
var select_button: Button
var light_tools: VBoxContainer
var light_colour_picker: ColorPickerButton
var light_pattern: OptionButton
var light_original_colour: Color
var last_light_phase := false
var interior_button: Button
var circle_button: Button
var paint_button: Button
var paint_picker: ColorPickerButton
var triangle_paint_button: Button
var triangle_paint_corner := 0
var triangle_paint_drag := false
var triangle_paint_start := Vector2i.ZERO
var triangle_paint_end := Vector2i.ZERO
var panel_button: Button
var reroll_panels_button: Button
var panel_style_picker: OptionButton
var panel_seed := 0
var panel_style: int = MODULES.HULL_PANELS.Style.STAGGERED
var decal_button: Button
var decal_panel: ScrollContainer
var decal_tools: VBoxContainer
var decal_colour: ColorPickerButton
var decal_size: HSlider
var decal_palette: OptionButton
var decal_swatches: GridContainer
var decal_custom: Array[Color] = []
var decal_mode := false
var decal_tool := DecalTool.BRUSH
var decal_stroke: DECALS
var decal_stroke_erases := false
var decal_last := Vector2.INF
var decal_shape_start := Vector2.INF
var decal_shape_end := Vector2.INF
var symmetry_button: Button
var undo_button: Button
var undo_history: Array[Dictionary] = []
var gesture_before: Variant = null
var rng := RandomNumberGenerator.new()
var random_class: OptionButton
var design_dialog: AcceptDialog
var design_name: LineEdit
var design_message: Label
var design_summary: Label
var saved_design_name := ""
var library_read_only := false
var existing_design_names: Array = []
var overwrite_name := ""
var palette_scroll: ScrollContainer
var palette_search: LineEdit
var palette_empty: Label
var palette_body: VBoxContainer
var sidebar: PanelContainer
var sidebar_column: VBoxContainer
var sidebar_title: Label
var paint_controls: HBoxContainer
var finish_controls: HBoxContainer
var tools: HFlowContainer
var actions: HFlowContainer
var header: PanelContainer
var toolbar: PanelContainer
var footer: PanelContainer
var mode_caption: Label
var status_label: Label
var shortcut_label: Label
var inspector: INSPECTOR
var stats_button: Button
var build_button: Button
var exterior_button: Button
var inspector_override := -1
var grid_view := Rect2()
var generator_dialog: ConfirmationDialog
var clear_dialog: ConfirmationDialog

func _ready() -> void:
	BINDINGS.ensure_setup()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	parts = MODULES.to_fine_grid(initial_parts)
	for part: Dictionary in parts:
		part.erase(MODULES.HULL_PANELS.FIELD)
		part.erase(MODULES.HULL_PANELS.STYLE_FIELD)
	rng.randomize()
	panel_seed = _new_panel_seed() if initial_parts.is_empty() else MODULES.HULL_PANELS.design_seed(initial_parts)
	panel_style = MODULES.HULL_PANELS.design_style(initial_parts)
	saved_parts = _packed_design()
	theme = MENU_STYLE.make_theme()
	_create_shell()
	_create_toolbar()
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	palette_scroll.add_child(column)
	palette_empty = MENU_STYLE.label(column, "No matching components", 13, MENU_STYLE.MUTED)
	palette_empty.hide()
	var category := ""
	for id in MODULES.ORDER:
		var item: Dictionary = MODULES.TYPES[id]
		if item.category != category:
			category = item.category
			var label := Label.new()
			label.text = category
			label.add_theme_font_size_override("font_size", 11)
			label.add_theme_color_override("font_color", MENU_STYLE.ACCENT)
			column.add_child(label)
			category_labels[category] = label
		var button := Button.new()
		button.text = item.name
		button.tooltip_text = item.name
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.custom_minimum_size = Vector2(0, 33)
		button.add_theme_font_size_override("font_size", 13)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.button_pressed = id == selected_type
		if MODULES.WINDOW_ICONS.has(id):
			button.icon = MODULES.WINDOW_ICONS[id]
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 26)
		elif id in ["retro_wedge", "light_wedge"]:
			button.icon = MODULES.RETRO_WEDGE_ICON
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 26)
		elif MODULES.HULL_TEXTURES.has(id) or MODULES.DECORATION_TEXTURES.has(id) or id in MODULES.CARGO_HOLD_TYPES or id == "crew_quarters":
			button.icon = MODULES.HULL_TEXTURES.get(id, MODULES.DECORATION_TEXTURES.get(id, MODULES.CARGO_TEXTURES.get(id, MODULES.SYSTEM_TEXTURES.get(id))))
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 26)
		button.pressed.connect(_select_part.bind(id))
		palette_buttons[id] = button
		column.add_child(button)
	_sync_view_tools()
	resized.connect(_layout)
	header.minimum_size_changed.connect(_layout)
	toolbar.minimum_size_changed.connect(_layout)
	_layout()
	if not parts.is_empty():
		_frame_design.call_deferred()
	exit_dialog = ConfirmationDialog.new()
	exit_dialog.title = "Unsaved ship design"
	exit_dialog.dialog_text = "Save this design before leaving the builder?"
	exit_dialog.get_ok_button().text = "Save design"
	exit_dialog.get_cancel_button().text = "Keep editing"
	if library_read_only:
		exit_dialog.dialog_text = "Discard these unlaunched changes?"
		exit_dialog.get_ok_button().text = "Discard changes"
		exit_dialog.confirmed.connect(func(): closed.emit())
	else:
		exit_dialog.add_button("Leave without saving", false, "discard")
		exit_dialog.confirmed.connect(_save_before_exit)
	exit_dialog.custom_action.connect(_exit_action)
	add_child(exit_dialog)

func _shell_panel(fill: Color, padding_x: int, padding_y: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MENU_STYLE.surface(fill, MENU_STYLE.EDGE, 10, padding_x, padding_y))
	add_child(panel)
	return panel

func _create_shell() -> void:
	header = _shell_panel(UI_SHELL, 16, 10)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 18)
	header.add_child(heading)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	heading.add_child(titles)
	MENU_STYLE.label(titles, "Ship builder", 24, MENU_STYLE.INK)
	mode_caption = MENU_STYLE.label(titles, "", 12, MENU_STYLE.MUTED)
	mode_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	actions = HFlowContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.size_flags_stretch_ratio = 3.0
	actions.alignment = FlowContainer.ALIGNMENT_END
	actions.add_theme_constant_override("h_separation", 7)
	heading.add_child(actions)
	_toolbar_button(close_caption, actions).pressed.connect(request_close)
	_toolbar_button("Ship library", actions).pressed.connect(func(): library_requested.emit())
	if not library_read_only:
		var save := _toolbar_button("Save design", actions)
		save.tooltip_text = "Save this blueprint to the ship library."
		save.pressed.connect(_open_save_dialog)
	var launch := _toolbar_button("Launch design", actions)
	launch.theme_type_variation = &"FleetPrimary"
	launch.pressed.connect(_deploy)

	toolbar = _shell_panel(UI_SHELL, 9, 7)
	sidebar = _shell_panel(UI_SHELL, 11, 11)
	sidebar_column = VBoxContainer.new()
	sidebar_column.add_theme_constant_override("separation", 8)
	sidebar.add_child(sidebar_column)
	sidebar_title = MENU_STYLE.label(sidebar_column, "Components", 19, MENU_STYLE.INK)
	palette_body = VBoxContainer.new()
	palette_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	palette_body.add_theme_constant_override("separation", 7)
	sidebar_column.add_child(palette_body)
	palette_search = LineEdit.new()
	palette_search.placeholder_text = "Find a component…"
	palette_search.clear_button_enabled = true
	palette_search.custom_minimum_size.y = 34
	palette_search.add_theme_stylebox_override("normal", MENU_STYLE.surface(Color("14232c"), MENU_STYLE.EDGE, 6, 10, 5))
	palette_search.add_theme_stylebox_override("focus", MENU_STYLE.surface(Color.TRANSPARENT, MENU_STYLE.ACCENT, 6, 0, 0))
	palette_search.text_changed.connect(func(_value: String): _update_palette())
	palette_search.text_submitted.connect(_choose_search_result)
	palette_body.add_child(palette_search)
	paint_controls = _tool_group(palette_body)
	finish_controls = _tool_group(palette_body)
	palette_scroll = ScrollContainer.new()
	palette_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	palette_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	palette_body.add_child(palette_scroll)
	inspector = INSPECTOR.new()
	add_child(inspector)
	footer = _shell_panel(UI_SHELL, 12, 8)
	var captions := VBoxContainer.new()
	captions.add_theme_constant_override("separation", 2)
	footer.add_child(captions)
	status_label = MENU_STYLE.label(captions, "", 14, MENU_STYLE.INK)
	shortcut_label = MENU_STYLE.label(captions, "", 12, MENU_STYLE.MUTED)
	for caption in [status_label, shortcut_label]:
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.custom_minimum_size.y = 18

func _layout() -> void:
	var width := maxf(1.0, size.x - 2.0 * UI_MARGIN)
	header.position = Vector2(UI_MARGIN, UI_MARGIN)
	header.size = Vector2(width, 0)
	toolbar.position = Vector2(UI_MARGIN, header.position.y + header.size.y + UI_GAP)
	toolbar.size = Vector2(width, 0)
	var top := toolbar.position.y + toolbar.size.y + UI_GAP
	var bottom := size.y - UI_MARGIN
	var side_width := clampf(width * 0.20, 208.0, 258.0)
	var stats_width := clampf(width * 0.20, 218.0, 272.0)
	var show_stats := width >= 1000.0 if inspector_override < 0 else inspector_override == 1
	inspector.visible = show_stats
	stats_button.set_pressed_no_signal(show_stats)
	sidebar.position = Vector2(UI_MARGIN, top)
	sidebar.size = Vector2(side_width, maxf(1.0, bottom - top))
	inspector.position = Vector2(UI_MARGIN + width - stats_width, top)
	inspector.size = Vector2(stats_width, maxf(1.0, bottom - top))
	var left := sidebar.position.x + sidebar.size.x + UI_GAP
	var right := inspector.position.x - UI_GAP if show_stats else UI_MARGIN + width
	var canvas_width := maxf(1.0, right - left)
	footer.size = Vector2(canvas_width, 0)
	footer.position = Vector2(left, bottom - footer.size.y)
	grid_view = Rect2(left, top, canvas_width, maxf(1.0, footer.position.y - UI_GAP - top))
	queue_redraw()

func request_close() -> void:
	if design_dialog.visible:
		design_dialog.hide()
	elif exit_dialog.visible:
		exit_dialog.hide()
	elif generator_dialog.visible:
		generator_dialog.hide()
	elif clear_dialog.visible:
		clear_dialog.hide()
	elif not has_unsaved_changes():
		closed.emit()
	else:
		painting = false
		erasing = false
		erase_area_active = false
		exit_dialog.popup_centered()

func _save_before_exit() -> void:
	exit_dialog.hide()
	saving_before_exit = true
	_open_save_dialog()

func _exit_action(action: StringName) -> void:
	if action == "discard":
		exit_dialog.hide()
		closed.emit()

func _tool_group(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	return row

func _toolbar_button(label: String, parent: Control) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 34
	button.focus_mode = Control.FOCUS_NONE
	parent.add_child(button)
	return button

func _create_toolbar() -> void:
	tools = HFlowContainer.new()
	tools.add_theme_constant_override("h_separation", 18)
	tools.add_theme_constant_override("v_separation", 6)
	toolbar.add_child(tools)
	var views := _tool_group(tools)
	exterior_button = _toolbar_button("Exterior", views)
	exterior_button.toggle_mode = true
	exterior_button.pressed.connect(_choose_view.bind(false))
	interior_button = _toolbar_button("Interior", views)
	interior_button.toggle_mode = true
	interior_button.pressed.connect(_choose_view.bind(true))
	var modes := _tool_group(tools)
	build_button = _toolbar_button("Build", modes)
	build_button.toggle_mode = true
	build_button.pressed.connect(func():
		_reset_edit_gesture()
		_sync_mode_controls()
		status = "Place equipment on the hull footprint." if interior_view else "Choose a component to place."
		queue_redraw()
	)
	select_button = _toolbar_button("Select", modes)
	select_button.toggle_mode = true
	select_button.toggled.connect(func(enabled: bool):
		select_mode = enabled
		if enabled and paint_mode:
			paint_button.button_pressed = false
		if enabled and decal_mode:
			decal_button.button_pressed = false
		painting = false
		erasing = false
		_sync_light_tools(enabled)
		var target := "armour panels" if _armour_selected() else "parts"
		status = "Drag a box over %s, then drag the selection to move it." % target if enabled else "Choose a component to place."
		_sync_mode_controls()
		queue_redraw()
	)
	paint_button = _toolbar_button("Paint", modes)
	paint_button.toggle_mode = true
	paint_button.toggled.connect(func(enabled: bool):
		paint_mode = enabled
		_sync_light_tools()
		if enabled and select_mode:
			select_button.button_pressed = false
		if enabled and decal_mode:
			decal_button.button_pressed = false
		painting = false
		erasing = false
		triangle_paint_button.disabled = not enabled
		status = _hull_paint_hint() if enabled else "Choose a component to place."
		_sync_mode_controls()
		queue_redraw()
	)
	decal_button = _toolbar_button("Decals", modes)
	decal_button.toggle_mode = true
	decal_button.tooltip_text = "Add fine markings without recolouring hull blocks."
	decal_button.toggled.connect(_toggle_decals)
	var workspace := _tool_group(tools)
	symmetry_button = _toolbar_button("Symmetry", workspace)
	symmetry_button.toggle_mode = true
	symmetry_button.tooltip_text = "Mirror placement, removal and paint across the centre line."
	symmetry_button.toggled.connect(func(enabled: bool):
		symmetry_enabled = enabled
		status = "Symmetry on. Edits mirror across the centre line." if enabled else "Symmetry off."
		queue_redraw()
	)
	undo_button = _toolbar_button("Undo", workspace)
	undo_button.tooltip_text = "Undo last edit (%s)" % BINDINGS.label("builder_undo")
	undo_button.disabled = true
	undo_button.pressed.connect(_undo_edit)
	_toolbar_button("Fit view", workspace).pressed.connect(_reset_grid_view)
	stats_button = _toolbar_button("Ship stats", workspace)
	stats_button.toggle_mode = true
	stats_button.tooltip_text = "Show or hide ship stats and flight readiness."
	stats_button.toggled.connect(func(enabled: bool):
		inspector_override = int(enabled)
		_layout()
	)

	circle_button = _toolbar_button("Circle", palette_body)
	palette_body.move_child(circle_button, paint_controls.get_index())
	circle_button.toggle_mode = true
	circle_button.tooltip_text = "Build a disk from square hull blocks. Drag to set the diameter."
	circle_button.pressed.connect(func(): _select_part(MODULES.CIRCLE_HULL if circle_button.button_pressed else "retro_plain"))
	paint_picker = ColorPickerButton.new()
	paint_picker.custom_minimum_size = Vector2(90, 34)
	paint_picker.text = "Colour"
	paint_picker.edit_alpha = false
	paint_picker.color = Color("a6a6a6")
	paint_picker.focus_mode = Control.FOCUS_NONE
	paint_controls.add_child(paint_picker)
	paint_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paint_picker.color_changed.connect(func(_colour: Color): queue_redraw())
	triangle_paint_button = _toolbar_button("Triangle", paint_controls)
	triangle_paint_button.toggle_mode = true
	triangle_paint_button.disabled = true
	triangle_paint_button.tooltip_text = "Click to paint half a hull slot, or drag to size the triangle. Press %s to rotate." % BINDINGS.label("builder_rotate")
	triangle_paint_button.toggled.connect(func(_enabled: bool):
		status = _hull_paint_hint()
		queue_redraw()
	)
	panel_button = _toolbar_button("Auto Panels", finish_controls)
	panel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_button.toggle_mode = true
	panel_button.tooltip_text = "Add metal panel seams and shade variation across the hull. Cosmetic only."
	panel_button.toggled.connect(func(enabled: bool): _set_panel_seed(_new_panel_seed() if enabled else 0))
	reroll_panels_button = _toolbar_button("Reroll", finish_controls)
	reroll_panels_button.tooltip_text = "Generate a new pattern in the selected style without changing any parts or paint."
	reroll_panels_button.pressed.connect(func(): _set_panel_seed(_new_panel_seed()))
	panel_style_picker = OptionButton.new()
	panel_style_picker.custom_minimum_size.y = 34
	panel_style_picker.focus_mode = Control.FOCUS_NONE
	panel_style_picker.tooltip_text = "Compare five neutral-grey panel styles on this hull."
	for style in MODULES.HULL_PANELS.STYLE_NAMES:
		panel_style_picker.add_item(style)
	panel_style_picker.item_selected.connect(func(style: int): _set_panel_finish(panel_seed, style))
	palette_body.add_child(panel_style_picker)
	palette_body.move_child(panel_style_picker, finish_controls.get_index() + 1)
	_create_palette_actions()
	_create_light_tools()
	_create_decal_tools()
	_create_save_dialog()

func _create_palette_actions() -> void:
	var operations := _tool_group(palette_body)
	var generate := _toolbar_button("Generate…", operations)
	generate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	generate.tooltip_text = "Generate a flight-ready ship in a class of your choice."
	generate.pressed.connect(func(): generator_dialog.popup_centered())
	generator_dialog = ConfirmationDialog.new()
	generator_dialog.title = "Generate a ship"
	generator_dialog.get_ok_button().text = "Generate ship"
	generator_dialog.get_ok_button().theme_type_variation = &"FleetPrimary"
	generator_dialog.confirmed.connect(_randomize_ship)
	add_child(generator_dialog)
	var form := VBoxContainer.new()
	form.custom_minimum_size.x = 310
	form.add_theme_constant_override("separation", 8)
	generator_dialog.add_child(form)
	MENU_STYLE.label(form, "Ship class", 13, MENU_STYLE.MUTED)
	random_class = OptionButton.new()
	form.add_child(random_class)
	for index in RANDOMIZER.CLASS_NAMES.size():
		if index == 0 or index == RANDOMIZER.COMBAT_COUNT:
			random_class.add_separator("Combat & Military" if index == 0 else "Industrial & Logistics")
		var band: Vector2i = RANDOMIZER.RANGES[index]
		random_class.add_item(RANDOMIZER.CLASS_NAMES[index], index)
		random_class.set_item_tooltip(random_class.item_count - 1, "%d–%d m" % [band.x, band.y])
	var current_class := RANDOMIZER.CLASS_NAMES.find(RANDOMIZER.class_for_design(parts, _design_dimensions().y))
	random_class.select(random_class.get_item_index(maxi(0, current_class)))
	MENU_STYLE.label(form, "Replaces this blueprint. Undo brings it back.", 13, MENU_STYLE.MUTED)
	delete_all = _toolbar_button("Clear…", operations)
	delete_all.name = "DeleteAll"
	delete_all.tooltip_text = "Remove every component from this blueprint."
	delete_all.pressed.connect(func():
		if not parts.is_empty():
			clear_dialog.popup_centered()
	)
	clear_dialog = ConfirmationDialog.new()
	clear_dialog.title = "Clear blueprint?"
	clear_dialog.dialog_text = "Remove all components? You can undo this in the builder."
	clear_dialog.get_ok_button().text = "Clear blueprint"
	clear_dialog.confirmed.connect(_delete_all_parts)
	add_child(clear_dialog)

func _create_light_tools() -> void:
	light_tools = VBoxContainer.new()
	light_tools.add_theme_constant_override("separation", 5)
	palette_body.add_child(light_tools)
	palette_body.move_child(light_tools, palette_scroll.get_index())
	light_colour_picker = ColorPickerButton.new()
	light_colour_picker.text = "Light colour"
	light_colour_picker.tooltip_text = "Set the colour of selected lights or the next light you place."
	light_colour_picker.focus_mode = Control.FOCUS_NONE
	light_colour_picker.edit_alpha = false
	light_colour_picker.color = Color(MODULES.DEFAULT_LIGHT_COLOUR)
	light_colour_picker.pressed.connect(func(): light_original_colour = light_colour_picker.color)
	light_colour_picker.popup_closed.connect(func():
		if light_colour_picker.color != light_original_colour:
			_apply_light_setting("light_colour", light_colour_picker.color.to_html(false), MODULES.DEFAULT_LIGHT_COLOUR)
	)
	light_tools.add_child(light_colour_picker)
	light_pattern = OptionButton.new()
	light_pattern.focus_mode = Control.FOCUS_NONE
	light_pattern.tooltip_text = "Set the pattern of selected lights or the next light you place."
	light_pattern.add_item("Light: Steady")
	light_pattern.add_item("Light: Blinking")
	light_pattern.item_selected.connect(func(index: int): _apply_light_setting("light_blinks", index == 1, false))
	light_tools.add_child(light_pattern)

func _sync_light_tools(read_selection := false) -> void:
	var selected_lights := _selected_lights()
	light_tools.visible = not interior_view and not decal_mode and not paint_mode and (selected_type in MODULES.LIGHT_TYPES or not selected_lights.is_empty())
	if read_selection and not selected_lights.is_empty():
		var light: Dictionary = selected_lights[0]
		light_colour_picker.color = Color(light.get("light_colour", MODULES.DEFAULT_LIGHT_COLOUR))
		light_pattern.select(1 if light.get("light_blinks", false) else 0)

func _selected_lights() -> Array:
	return selected_parts.filter(func(part: Dictionary) -> bool: return part.type in MODULES.LIGHT_TYPES) if select_mode else []

func _apply_light_setting(field: String, value: Variant, fallback: Variant) -> void:
	var lights := _selected_lights().filter(func(part: Dictionary) -> bool: return part.get(field, fallback) != value)
	if not lights.is_empty():
		_finish_gesture()
		_push_undo(parts.duplicate(true))
		for light in lights:
			light[field] = value
		status = "Updated %d selected lights." % lights.size()
		_invalidate_layout()
	preview_key.clear()
	queue_redraw()

func _create_decal_tools() -> void:
	decal_panel = ScrollContainer.new()
	decal_panel.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	decal_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sidebar_column.add_child(decal_panel)
	decal_panel.hide()
	decal_tools = VBoxContainer.new()
	decal_tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	decal_tools.add_theme_constant_override("separation", 8)
	decal_panel.add_child(decal_tools)
	var group := ButtonGroup.new()
	var shapes := GridContainer.new()
	shapes.columns = 2
	decal_tools.add_child(shapes)
	for index in [DecalTool.BRUSH, DecalTool.LINE, DecalTool.RECTANGLE, DecalTool.CIRCLE, DecalTool.FILL, DecalTool.ERASER, DecalTool.PICKER]:
		var button := Button.new()
		button.text = ["Brush", "Fill", "Eraser", "Line", "Rectangle", "Eyedropper", "Circle"][index]
		button.name = "Decal" + button.text
		button.add_theme_font_size_override("font_size", 13)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if index == DecalTool.CIRCLE:
			button.tooltip_text = "Drag from the centre to the edge to draw a hollow circle up to 5,000 px across."
		button.custom_minimum_size.y = 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == DecalTool.BRUSH
		shapes.add_child(button)
		button.pressed.connect(_set_decal_tool.bind(index))
	decal_colour = ColorPickerButton.new()
	decal_colour.text = "Decal colour"
	decal_colour.color = Color("6bcaff")
	decal_colour.edit_alpha = false
	decal_colour.focus_mode = Control.FOCUS_NONE
	decal_colour.custom_minimum_size.y = 34
	decal_colour.color_changed.connect(func(_colour: Color): _update_decal_colour())
	MENU_STYLE.label(decal_tools, "STROKE SIZE", 11, MENU_STYLE.ACCENT)
	var size_row := HBoxContainer.new()
	decal_tools.add_child(size_row)
	decal_size = HSlider.new()
	decal_size.min_value = 1
	decal_size.max_value = DECAL_MAX_SIZE
	decal_size.step = 1
	decal_size.exp_edit = true
	decal_size.value = 4
	decal_size.focus_mode = Control.FOCUS_NONE
	decal_size.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_row.add_child(decal_size)
	var size_field := SpinBox.new()
	size_field.min_value = 1
	size_field.max_value = DECAL_MAX_SIZE
	size_field.value = decal_size.value
	size_field.suffix = "px"
	size_row.add_child(size_field)
	size_field.value_changed.connect(func(value: float): decal_size.value = value)
	decal_size.value_changed.connect(func(value: float):
		size_field.value = value
		queue_redraw()
	)
	_create_decal_palette()
	var hint := Label.new()
	hint.text = "Paint stays on the hull. Zoom in for detail, or turn on Symmetry to paint both sides."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color("9db6c4"))
	decal_tools.add_child(hint)

func _create_decal_palette() -> void:
	var config := ConfigFile.new()
	if config.load(DECAL_PALETTE_PATH) == OK:
		var saved: Variant = config.get_value("palette", "swatches", [])
		if saved is Array:
			for colour in saved:
				if colour is Color and decal_custom.size() < DECAL_SWATCH_LIMIT:
					decal_custom.append(colour)
	MENU_STYLE.label(decal_tools, "PALETTE", 11, MENU_STYLE.ACCENT)
	decal_tools.add_child(decal_colour)
	var row := HBoxContainer.new()
	decal_tools.add_child(row)
	decal_palette = OptionButton.new()
	decal_palette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	decal_palette.clip_text = true
	decal_palette.focus_mode = Control.FOCUS_NONE
	for caption: String in DECAL_PALETTES:
		decal_palette.add_item(caption)
	decal_palette.add_item("My colours")
	decal_palette.select(0)
	decal_palette.item_selected.connect(func(_index: int): _refresh_decal_swatches())
	row.add_child(decal_palette)
	var add_swatch := Button.new()
	add_swatch.text = "+ Swatch"
	add_swatch.tooltip_text = "Save the current decal colour to My colours."
	add_swatch.focus_mode = Control.FOCUS_NONE
	add_swatch.pressed.connect(_add_decal_swatch)
	row.add_child(add_swatch)
	decal_swatches = GridContainer.new()
	decal_swatches.columns = 6
	decal_tools.add_child(decal_swatches)
	_refresh_decal_swatches()

func _refresh_decal_swatches() -> void:
	for child in decal_swatches.get_children():
		decal_swatches.remove_child(child)
		child.queue_free()
	var custom := decal_palette.selected == DECAL_PALETTES.size()
	var colours: Array = decal_custom if custom else DECAL_PALETTES.values()[decal_palette.selected]
	for index in colours.size():
		var colour: Color = colours[index] if custom else Color(colours[index])
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(24, 28)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.toggle_mode = true
		swatch.set_meta("colour", colour)
		swatch.tooltip_text = "#" + colour.to_html(false).to_upper() + (" · Right-click to remove" if custom else "")
		swatch.pressed.connect(_choose_decal_colour.bind(colour))
		if custom:
			swatch.gui_input.connect(_remove_decal_swatch.bind(index))
		decal_swatches.add_child(swatch)
		var chip := ColorRect.new()
		chip.color = colour
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_child(chip)
		chip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		chip.offset_left = 5
		chip.offset_top = 5
		chip.offset_right = -5
		chip.offset_bottom = -5
	if colours.is_empty():
		var message := Label.new()
		message.text = "Use + Swatch to save a colour."
		decal_swatches.add_child(message)
	_update_decal_colour()

func _choose_decal_colour(colour: Color) -> void:
	decal_colour.color = colour
	_update_decal_colour()

func _update_decal_colour() -> void:
	for swatch in decal_swatches.get_children():
		if swatch is Button:
			var colour: Color = swatch.get_meta("colour")
			swatch.set_pressed_no_signal(colour.to_rgba32() == decal_colour.color.to_rgba32())
	queue_redraw()

func _add_decal_swatch() -> void:
	var colour := Color(decal_colour.color.to_html())
	decal_palette.select(DECAL_PALETTES.size())
	if not decal_custom.any(func(swatch: Color) -> bool: return swatch.to_rgba32() == colour.to_rgba32()):
		if decal_custom.size() < DECAL_SWATCH_LIMIT:
			decal_custom.append(colour)
			_save_decal_swatches()
		else:
			status = "My colours is full. Right-click a swatch to remove it."
	_refresh_decal_swatches()

func _remove_decal_swatch(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		decal_custom.remove_at(index)
		_save_decal_swatches()
		_refresh_decal_swatches()

func _save_decal_swatches() -> void:
	var config := ConfigFile.new()
	config.set_value("palette", "swatches", decal_custom)
	status = "Updated My colours." if config.save(DECAL_PALETTE_PATH) == OK else "Couldn't save My colours."

func _set_decal_tool(tool: DecalTool) -> void:
	decal_tool = tool
	status = ["Drag to paint a decal.", "Click to fill a connected area of matching decal colour.",
		"Drag to erase decals without altering the hull.", "Drag to preview a straight line. Release to paint it.",
		"Drag from corner to corner to paint an outline.", "Click a painted decal pixel to pick its colour.",
		"Drag from the centre to the edge. Release to paint a circle outline up to 5,000 px across."][tool]
	queue_redraw()

func _toggle_decals(enabled: bool) -> void:
	if enabled:
		_reset_edit_gesture(false)
	elif decal_stroke != null:
		_finish_gesture()
		edit_trigger = null
	decal_mode = enabled
	_sync_light_tools()
	_sync_mode_controls()
	show_cursor = false
	if enabled:
		_set_decal_tool(decal_tool)
	else:
		status = "Choose a component to place."
	queue_redraw()

func _packed_design() -> Array:
	var design := parts.duplicate(true)
	if not design.is_empty() and panel_seed > 0:
		design[0][MODULES.HULL_PANELS.FIELD] = panel_seed
		if panel_style != MODULES.HULL_PANELS.Style.STAGGERED:
			design[0][MODULES.HULL_PANELS.STYLE_FIELD] = panel_style
	return design

func has_unsaved_changes() -> bool:
	return _packed_design() != saved_parts

func _new_panel_seed() -> int:
	var next := rng.randi_range(1, MODULES.HULL_PANELS.MAX_SEED)
	return (next % MODULES.HULL_PANELS.MAX_SEED) + 1 if next == panel_seed else next

func _set_panel_seed(next: int) -> void:
	_set_panel_finish(next, panel_style)

func _set_panel_finish(seed: int, style: int) -> void:
	if seed == panel_seed and style == panel_style:
		return
	_reset_edit_gesture(false)
	_push_undo(parts.duplicate(true))
	panel_seed = seed
	panel_style = style
	_sync_panel_tools()
	_invalidate_layout()
	status = "Hull panels: %s." % MODULES.HULL_PANELS.STYLE_NAMES[panel_style] if panel_seed > 0 else "Hull panels off."
	queue_redraw()

func _sync_panel_tools() -> void:
	panel_button.set_pressed_no_signal(panel_seed > 0)
	panel_button.disabled = interior_view
	reroll_panels_button.disabled = interior_view or panel_seed == 0
	panel_style_picker.disabled = reroll_panels_button.disabled
	panel_style_picker.select(panel_style)

func _sync_view_tools() -> void:
	for button in [select_button, paint_button, decal_button]:
		button.disabled = interior_view
	undo_button.disabled = undo_history.is_empty()
	_sync_panel_tools()
	_sync_light_tools()
	_update_palette()
	_sync_mode_controls()

func _sync_mode_controls() -> void:
	var building := not select_mode and not paint_mode and not decal_mode
	build_button.set_pressed_no_signal(building)
	exterior_button.set_pressed_no_signal(not interior_view)
	interior_button.set_pressed_no_signal(interior_view)
	palette_body.visible = not decal_mode
	palette_scroll.visible = not decal_mode
	decal_panel.visible = decal_mode
	sidebar_title.text = "Decal tools" if decal_mode else ("Hull & detail paint" if paint_mode else "Components")
	paint_controls.visible = paint_mode and not interior_view and not decal_mode
	finish_controls.visible = not interior_view and not decal_mode
	panel_style_picker.visible = finish_controls.visible
	_update_circle_tool()

func _choose_view(interior: bool) -> void:
	if interior_view != interior:
		_toggle_view()
	else:
		_sync_mode_controls()

func _reset_edit_gesture(exit_decals := true) -> void:
	_finish_gesture()
	painting = false
	erasing = false
	erase_area_active = false
	stretching = false
	stretch_index = -1
	marquee_active = false
	moving_selection = false
	move_delta = Vector2i.ZERO
	edit_trigger = null
	show_cursor = false
	selected_parts.clear()
	select_button.button_pressed = false
	paint_button.button_pressed = false
	if exit_decals:
		decal_button.button_pressed = false

func _update_palette() -> void:
	var query := palette_search.text.strip_edges().to_lower()
	var shown_categories := {}
	for kind in palette_buttons:
		var item: Dictionary = MODULES.TYPES[kind]
		var matches: bool = MODULES.can_place_on_layer(kind, interior_view) and (query.is_empty() or query in item.name.to_lower() or query in item.category.to_lower())
		palette_buttons[kind].visible = matches
		if matches:
			shown_categories[item.category] = true
	for category in category_labels:
		category_labels[category].visible = shown_categories.has(category)
	palette_empty.visible = shown_categories.is_empty()
	palette_scroll.scroll_vertical = 0
	_update_shape_tool()

func _choose_search_result(_query: String) -> void:
	for kind in palette_buttons:
		if palette_buttons[kind].visible:
			_select_part(kind)
			palette_search.release_focus()
			return

func _update_shape_tool() -> void:
	var round_hull := selected_type == MODULES.CIRCLE_HULL
	for kind in palette_buttons:
		palette_buttons[kind].set_pressed_no_signal(kind == ("retro_plain" if round_hull else selected_type))
	_update_circle_tool()
	circle_button.set_pressed_no_signal(round_hull)

func _update_circle_tool() -> void:
	var available := not interior_view and not decal_mode and not paint_mode and not select_mode and selected_type in ["retro_plain", MODULES.CIRCLE_HULL]
	circle_button.visible = available
	circle_button.disabled = not available

func _toggle_view() -> void:
	_reset_edit_gesture()
	interior_view = not interior_view
	_invalidate_layout()
	palette_search.clear()
	selected_type = "reactor" if interior_view else "retro_plain"
	select_mode = false
	select_button.button_pressed = false
	select_button.disabled = interior_view
	paint_mode = false
	paint_button.button_pressed = false
	paint_button.disabled = interior_view
	paint_picker.disabled = interior_view
	selected_parts.clear()
	painting = false
	erasing = false
	_sync_view_tools()
	status = "Place equipment on the hull footprint." if interior_view else "Choose a component to place."
	queue_redraw()

func _create_save_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	design_dialog = dialog
	dialog.title = "Save ship"
	dialog.theme = MENU_STYLE.make_theme()
	dialog.dialog_hide_on_ok = false
	dialog.get_ok_button().text = "Save"
	dialog.get_ok_button().theme_type_variation = &"FleetPrimary"
	dialog.confirmed.connect(_save_named_design)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			saving_before_exit = false
	)
	add_child(dialog)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 320
	column.add_theme_constant_override("separation", 6)
	dialog.add_child(column)
	design_summary = MENU_STYLE.label(column, "", 13, MENU_STYLE.MUTED)
	design_name = LineEdit.new()
	design_name.placeholder_text = "Design name"
	design_name.max_length = 60
	design_name.custom_minimum_size.y = 32
	design_name.add_theme_stylebox_override("normal", MENU_STYLE.surface(Color("14232c"), MENU_STYLE.EDGE, 6, 10, 5))
	design_name.add_theme_stylebox_override("focus", MENU_STYLE.surface(Color.TRANSPARENT, MENU_STYLE.ACCENT, 6, 0, 0))
	design_name.text_changed.connect(_update_save_action)
	column.add_child(design_name)
	dialog.register_text_enter(design_name)
	design_message = MENU_STYLE.label(column, "", 13, MENU_STYLE.MUTED)
	# Keep the popup's minimum height independent of the label's layout width.
	design_message.clip_text = true
	design_message.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	design_message.mouse_filter = Control.MOUSE_FILTER_PASS

func _open_save_dialog() -> void:
	painting = false
	erasing = false
	erase_area_active = false
	var dimensions := _design_dimensions()
	var state := "Flight-ready" if MODULES.validate(parts) == "" else "Draft"
	design_summary.text = "%s · %d parts · %.1f m long × %.1f m wide" % [state, parts.size(), dimensions.y, dimensions.x]
	var entries: Variant = LIBRARY.read()
	existing_design_names = entries.keys() if entries is Dictionary else []
	design_name.text = saved_design_name
	_update_save_action(design_name.text)
	design_dialog.reset_size()
	design_dialog.popup_centered()
	design_name.grab_focus()
	design_name.select_all()

func _update_save_action(value: String) -> void:
	overwrite_name = ""
	var title := value.strip_edges()
	var exists := title in existing_design_names
	var save_button := design_dialog.get_ok_button()
	save_button.disabled = title.is_empty()
	save_button.text = "Overwrite…" if exists else "Save"
	design_message.tooltip_text = ""
	design_message.text = "This name is already in the library." if exists else ("Save this design before leaving." if saving_before_exit else "")

func _save_named_design() -> void:
	var entries: Variant = LIBRARY.read()
	if entries == null:
		design_message.text = "Couldn't read the library, so it cannot be changed."
		return
	var design_title := design_name.text.strip_edges()
	if design_title.is_empty():
		design_message.text = "Enter a name for this design."
		return
	var error := MODULES.validate(parts, false, false)
	if not LIBRARY.is_draft_result(error):
		design_message.text = error
		design_message.tooltip_text = error
		return
	if entries.has(design_title) and overwrite_name != design_title:
		overwrite_name = design_title
		design_message.text = "Replace this design? This can’t be undone."
		design_dialog.get_ok_button().text = "Confirm overwrite"
		return
	entries[design_title] = _packed_design()
	if not LIBRARY.write(entries):
		design_message.text = "Couldn't save the design. Please try again."
		return
	saved_parts = entries[design_title]
	saved_design_name = design_title
	status = "Saved design: %s." % design_title
	var leave := saving_before_exit
	design_dialog.hide()
	if leave:
		closed.emit()
	else:
		queue_redraw()

func _randomize_ship() -> void:
	for attempt in 4:
		var roll := RANDOMIZER.generate(rng, random_class.get_selected_id())
		if MODULES.validate(roll.parts) != "":
			continue
		_push_undo(parts.duplicate(true))
		parts = roll.parts
		_invalidate_layout()
		validated_error = ""
		selected_parts.clear()
		_sync_light_tools()
		status = "%s %s · %.1f m. Undo restores your previous design." % [roll.family, roll.class, roll.length]
		_frame_design()
		return
	status = "Could not generate a flight-ready design. Please try again."
	queue_redraw()

func _delete_all_parts() -> void:
	if parts.is_empty():
		return
	_push_undo(parts.duplicate(true))
	parts = []
	_invalidate_layout()
	selected_parts.clear()
	_sync_light_tools()
	painting = false
	erasing = false
	erase_area_active = false
	stretching = false
	stretch_index = -1
	marquee_active = false
	moving_selection = false
	move_delta = Vector2i.ZERO
	status = "Cleared the ship. Undo restores your design."
	queue_redraw()

func _push_undo(before: Array) -> void:
	undo_history.append({"parts": before, "panel_seed": panel_seed, "panel_style": panel_style})
	if undo_history.size() > HISTORY_LIMIT:
		undo_history.pop_front()
	undo_button.disabled = false

func _finish_gesture() -> void:
	triangle_paint_drag = false
	if gesture_before != null and gesture_before != parts:
		_push_undo(gesture_before)
		if decal_stroke == null:
			_invalidate_layout()
		else:
			preview_key.clear()
	gesture_before = null
	decal_stroke = null
	decal_last = Vector2.INF
	decal_shape_start = Vector2.INF
	decal_shape_end = Vector2.INF

func _undo_edit() -> void:
	if decal_stroke != null:
		edit_trigger = null
	_finish_gesture()
	stretching = false
	stretch_index = -1
	painting = false
	erasing = false
	erase_area_active = false
	marquee_active = false
	moving_selection = false
	move_delta = Vector2i.ZERO
	if not undo_history.is_empty():
		var before: Dictionary = undo_history.pop_back()
		parts = before.parts
		panel_seed = before.panel_seed
		panel_style = before.panel_style
		_sync_panel_tools()
		_invalidate_layout()
		selected_parts.clear()
		_sync_light_tools()
		undo_button.disabled = undo_history.is_empty()
		status = "Undid the last edit."
	queue_redraw()

func _process(delta: float) -> void:
	if interior_view:
		return
	var light_phase := MODULES.light_phase(Time.get_ticks_msec() / 1000.0)
	if light_phase != last_light_phase:
		last_light_phase = light_phase
		if (selected_type in MODULES.LIGHT_TYPES and light_pattern.selected == 1) or MODULES.has_blinking_lights(parts):
			queue_redraw()
	navigation_redraw_time -= delta
	if navigation_redraw_time <= 0.0:
		navigation_redraw_time = 0.08
		if parts.any(func(part: Dictionary) -> bool: return part.get("type", "") == "navigation_lights"):
			queue_redraw()

func _select_part(id: String) -> void:
	if MODULES.is_armour(id) != _armour_selected():
		selected_parts.clear()
	selected_type = id
	if paint_mode:
		paint_button.button_pressed = false
	if decal_mode:
		decal_button.button_pressed = false
	select_button.button_pressed = false
	select_mode = false
	_update_shape_tool()
	_sync_light_tools()
	_sync_mode_controls()
	if id in MODULES.LIGHT_TYPES:
		status = "Click or drag to place a light. Use Select to change a placed light’s colour or pattern."
	elif id == MODULES.CIRCLE_HULL:
		status = "Drag to build a circle from square hull blocks. Use Resize over an existing circle to adjust it."
	elif id == "retro_bridge":
		part_rotation -= part_rotation % 2
		status = "Place the bridge over an exterior block. Use Erase to remove it."
	elif id == "command_deck":
		part_rotation -= part_rotation % 2
		status = "Click the left of three free equipment slots. R reverses the deck."
	elif id == "command_station":
		status = "Place the command station in one free equipment slot."
	elif MODULES.POWER_ADJACENCY_BONUS.has(id):
		status = "Place a %s on a free hull slot. Matching modules that share an edge improve spare power." % MODULES.TYPES[id].name.to_lower()
	elif id == "wedge_half":
		status = "Click to place a half-width angled hull in one slot. R rotates · F flips."
	elif MODULES.can_fill_wedge_slot(id):
		status = "Click or drag to place. Rotate triangles to fit a matching gap. Use Resize to adjust existing pieces."
	elif MODULES.is_armour(id):
		status = "Drag %s over existing hull. Use Resize, Rotate or Flip to adjust placement." % MODULES.TYPES[id].name.to_lower()
	elif id in MODULES.SURFACE_DECORATIONS:
		status = "Click or drag on flat hull to place %s. Use Paint to recolour it." % MODULES.TYPES[id].name.to_lower()
	elif id == "crew_quarters":
		status = "Place quarters on a free interior floor slot to add four crew berths."
	elif id in ["cargo_interior", "cargo_exterior"]:
		status = "%d storage per equipment cell. Click or drag to place %s." % [MODULES.TYPES[id].cargo, "on free interior flooring" if id == "cargo_interior" else "along an exterior hull edge"]
	elif MODULES.DECORATION_TEXTURES.has(id):
		status = "Click anywhere to place the antenna. Use Rotate, Flip or Erase to adjust details." if id == "retro_antenna" else "Click a hull block. Use Rotate, Flip or Erase to adjust details."
	elif id in MODULES.MAIN_ENGINE_TYPES:
		status = "Aim at the hull edge to attach the engine. R rotates its mounting edge."
	elif MODULES.can_stretch(id):
		status = "Click or drag to place %s. Use Resize over an existing piece to adjust it." % MODULES.TYPES[id].name
	elif id in MODULES.TURRETS:
		var degrees_per_second := int(round(rad_to_deg(MODULES.TYPES[id].turret_turn_speed)))
		status = "Mount %s on a turret base. Turn speed: %d°/s." % [MODULES.TYPES[id].name, degrees_per_second]
	else:
		status = "Selected %s. Use Rotate, Flip or Erase to adjust placement." % MODULES.TYPES[id].name
	queue_redraw()

func _deploy() -> void:
	var error := MODULES.validate(parts)
	if error != "":
		status = error
		queue_redraw()
		return
	deploy.emit(_packed_design())

func _grid_viewport() -> Rect2:
	return grid_view

func _grid_center() -> Vector2:
	return _grid_viewport().get_center() + grid_pan - Vector2.ONE * MIRROR_X * 0.5 * _grid_spacing()

func _build_grid() -> Rect2i:
	return MODULES.grid_bounds(true)

func _engine_anchor_at(position: Vector2, rotation: int) -> Vector2i:
	# The pointer marks the middle of the engine's mounting edge, not a corner
	# of its footprint. This lets the nozzle line up with the fine hull edge.
	var local := (position - _grid_center()) / _grid_spacing()
	var cell := _cell_at(position)
	if rotation % 2 == 0:
		cell.x = floori(local.x - MIRROR_X * 0.5 + 0.5)
		if rotation == 2:
			cell.y -= MIRROR_X
	else:
		cell.y = floori(local.y - MIRROR_X * 0.5 + 0.5)
		if rotation == 1:
			cell.x -= MIRROR_X
	return cell

func _size_delta(delta: Vector2i, step: int) -> Vector2i:
	return Vector2i((Vector2(delta) / step).round()) * step

func _new_piece(kind: String, cell: Vector2i, layer := "exterior") -> Dictionary:
	var part := {"type":kind, "fine_grid":true, "layer":layer, "x":cell.x, "y":cell.y, "rotation":part_rotation, "flip_x":part_flipped}
	if kind in MODULES.LIGHT_TYPES:
		part.light_colour = light_colour_picker.color.to_html(false)
		part.light_blinks = light_pattern.selected == 1
	return part

func _frame_design() -> void:
	grid_zoom = DEFAULT_ZOOM
	grid_pan = Vector2.ZERO
	if parts.is_empty():
		queue_redraw()
		return
	var bounds := MODULES.bounds(parts)
	var available := (_grid_viewport().size - Vector2.ONE * 64.0).max(Vector2.ONE)
	var cells := bounds.size / MODULES.FINE_CELL
	var fit := minf(available.x / cells.x, available.y / cells.y)
	# Keep the usual small-ship working zoom; only zoom out when necessary.
	grid_zoom = minf(DEFAULT_ZOOM, fit / _base_grid_spacing())
	var design_center := (bounds.get_center() + Vector2.ONE * MODULES.FINE_OFFSET) / MODULES.FINE_CELL
	grid_pan = (Vector2.ONE * MIRROR_X * 0.5 - design_center) * _grid_spacing()
	queue_redraw()

func _reset_grid_view() -> void:
	_frame_design()
	status = "View fitted. Zoom: %s / %s or two-finger drag · Pan: %s" % [BINDINGS.label("builder_zoom_in"), BINDINGS.label("builder_zoom_out"), BINDINGS.label("builder_pan")]
	queue_redraw()

func _zoom_grid_at(position: Vector2, factor: float) -> void:
	var grid_position := (position - _grid_center()) / _grid_spacing()
	# The minimum must be able to show the entire capital-sized workspace.
	var view_size := (_grid_viewport().size - Vector2.ONE * 64.0).max(Vector2.ONE)
	var min_spacing := minf(view_size.x, view_size.y) / MODULES.BLUEPRINT_CELLS
	grid_zoom = clampf(grid_zoom * factor, minf(DEFAULT_ZOOM, min_spacing / _base_grid_spacing()), 12.0)
	grid_pan = position - _grid_viewport().get_center() - (grid_position - Vector2.ONE * MIRROR_X * 0.5) * _grid_spacing()
	cursor_position = position
	cursor_cell = _cell_at(position)
	queue_redraw()

func _grid_spacing() -> float:
	return grid_zoom * _base_grid_spacing()

func _base_grid_spacing() -> float:
	var workspace := _grid_viewport().size
	var available_width := maxf(29.0, workspace.x - 30.0)
	var available_height := maxf(21.0, workspace.y - 10.0)
	# Preserve the scale of the old small-ship editing view, independent of bounds.
	var core := MODULES.grid_bounds().size * STEP
	return minf(10.0, minf(available_width / core.x, available_height / core.y))

func _cell_at(position: Vector2) -> Vector2i:
	var local := (position - _grid_center()) / _grid_spacing()
	return Vector2i(roundi(local.x), roundi(local.y))

func _index_at(cell: Vector2i, layer: String = "", pointer: Variant = null) -> int:
	var wanted := ("interior" if interior_view else "exterior") if layer == "" else layer
	var first := -1
	for i in range(parts.size()):
		var part: Dictionary = parts[i]
		if part.get("layer", "exterior") != wanted or not MODULES.occupies(part, cell):
			continue
		if not pointer is Vector2:
			return i
		if first < 0:
			first = i
		else:
			# If the slot is shared, pick the half directly under the pointer.
			var point: Vector2 = (pointer - _grid_center()) / _grid_spacing()
			var shape := MODULES.hull_polygon(part, Vector2(MODULES.footprint(part).position), 1.0)
			if Geometry2D.is_point_in_polygon(point, shape):
				return i
	return first

func _armour_selected() -> bool:
	return not interior_view and MODULES.is_armour(selected_type)

func _paint_index_at(cell: Vector2i, pointer: Variant = null) -> int:
	if not triangle_paint_button.button_pressed:
		var detail := _index_at(cell, "decoration")
		if detail >= 0:
			return detail
	var index := _index_at(cell, MODULES.ARMOUR_LAYER) if _armour_selected() else -1
	return index if index >= 0 else _index_at(cell, "exterior", pointer)

func _mirrored_part(part: Dictionary) -> Dictionary:
	var area := MODULES.footprint(part)
	var mirror := part.duplicate()
	mirror.x = STEP - area.end.x
	mirror.rotation = posmod(-int(part.rotation), 4)
	mirror.flip_x = not part.get("flip_x", false)
	MODULES.copy_cutouts(part, mirror, true)
	return mirror

func _mirror_index(part: Dictionary) -> int:
	var original := MODULES.footprint(part)
	var area := Rect2i(STEP - original.end.x, original.position.y, original.size.x, original.size.y)
	if area == original:
		return -1
	for i in range(parts.size()):
		var other: Dictionary = parts[i]
		if other.type == part.type and other.get("layer", "exterior") == part.get("layer", "exterior") and MODULES.footprint(other) == area:
			return i
	return -1

func _start_stretch(cell: Vector2i, resize: bool, position: Vector2) -> bool:
	stretch_index = -1
	stretch_rotation = part_rotation
	if resize:
		if _armour_selected():
			stretch_index = _index_at(cell, MODULES.ARMOUR_LAYER)
		else:
			stretch_index = _index_at(cell, "decoration") if not interior_view else -1
			if stretch_index < 0 and not _decoration_tool():
				stretch_index = _index_at(cell, "", position)
		if stretch_index < 0 or not MODULES.can_stretch(parts[stretch_index].type):
			return false
	elif not MODULES.can_stretch(selected_type) or (not _armour_selected() and selected_type not in MODULES.MAIN_ENGINE_TYPES and not MODULES.can_fill_wedge_slot(selected_type) and _index_at(cell, "decoration" if _decoration_tool() else "") >= 0):
		return false
	if not resize and _decoration_tool() and selected_type not in MODULES.SURFACE_DECORATIONS:
		var placement := _decoration_plan(cell)
		if placement.error != "":
			status = placement.error
			return true
		stretch_rotation = int(placement.details[0].rotation)
	stretching = true
	stretch_start = _engine_anchor_at(position, stretch_rotation) if not resize and selected_type in MODULES.MAIN_ENGINE_TYPES else cell
	stretch_end = stretch_start
	return true

func _resized_footprint(area: Rect2i) -> Rect2i:
	var low := area.position
	var high := area.end - Vector2i.ONE
	var kind: String = parts[stretch_index].type
	var step := MODULES.size_step(kind)
	var delta := _size_delta(stretch_end - stretch_start, step)
	for axis in range(2):
		var distance_to_low := stretch_start[axis] - low[axis]
		var distance_to_high := high[axis] - stretch_start[axis]
		var move_low := distance_to_low < distance_to_high or (distance_to_low == distance_to_high and delta[axis] < 0)
		if move_low:
			low[axis] = mini(low[axis] + delta[axis], high[axis] - step + 1)
		else:
			high[axis] = maxi(high[axis] + delta[axis], low[axis] + step - 1)
	if MODULES.is_circle_hull(kind):
		var dominant := 0 if absi(delta.x) >= absi(delta.y) else 1
		var other := 1 - dominant
		var diameter := high[dominant] - low[dominant] + 1
		if 2 * (stretch_start[other] - area.position[other]) < area.size[other] - 1:
			high[other] = area.end[other] - 1
			low[other] = high[other] - diameter + 1
		else:
			low[other] = area.position[other]
			high[other] = low[other] + diameter - 1
	return Rect2i(low, high - low + Vector2i.ONE)

func _is_free_placement_hull(kind: String) -> bool:
	return MODULES.HULL_TEXTURES.has(kind) or MODULES.is_circle_hull(kind) or kind in MODULES.WINDOW_TYPES or kind in MODULES.LIGHT_TYPES or kind == "wedge_half"

func _touches_existing_hull(piece: Dictionary) -> bool:
	for cell in MODULES.occupied_cells(piece):
		var existing := _index_at(cell, "exterior")
		if existing >= 0 and MODULES.wedges_share_slot(piece, parts[existing], cell):
			return true
		for direction: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var neighbor := cell + direction
			var index := _index_at(neighbor, "exterior")
			if index >= 0 and MODULES.shares_edge(piece, parts[index], cell, direction):
				return true
	return false

func _stretch_plan(hover: bool = false) -> Dictionary:
	var resizing := not hover and stretch_index >= 0
	var hover_cell := _engine_anchor_at(cursor_position, part_rotation) if selected_type in MODULES.MAIN_ENGINE_TYPES else cursor_cell
	var start_cell := hover_cell if hover else stretch_start
	var end_cell := hover_cell if hover else stretch_end
	var rotation := part_rotation if hover else stretch_rotation
	var layer := MODULES.ARMOUR_LAYER if _armour_selected() else ("interior" if interior_view else ("decoration" if _decoration_tool() else "exterior"))
	var piece: Dictionary = parts[stretch_index].duplicate() if resizing else _new_piece(selected_type, start_cell, layer)
	if not resizing:
		piece.rotation = rotation
	var old_area := MODULES.footprint(piece)
	var step := MODULES.size_step(piece.type)
	var a := start_cell
	var delta := _size_delta(end_cell - start_cell, step)
	if MODULES.is_circle_hull(piece.type) and not resizing:
		var extent := maxi(absi(delta.x), absi(delta.y))
		delta = Vector2i(-extent if delta.x < 0 else extent, -extent if delta.y < 0 else extent)
	var b := a + delta
	var low := a.min(b)
	var high := a.max(b) + Vector2i.ONE * (step - 1)
	if resizing:
		var area := _resized_footprint(old_area)
		low = area.position
		high = area.end - Vector2i.ONE
	if symmetry_enabled and step == 1 and low.x <= MIRROR_X - low.x and high.x >= MIRROR_X - high.x and not MODULES.is_full_wedge(piece.type):
		low.x = mini(low.x, MIRROR_X - high.x)
		high.x = MIRROR_X - low.x
		if MODULES.is_circle_hull(piece.type):
			var diameter := high.x - low.x + 1
			if end_cell.y < start_cell.y:
				low.y = high.y - diameter + 1
			else:
				high.y = low.y + diameter - 1
	piece.merge({"x":low.x, "y":low.y, "width":high.x - low.x + 1, "height":high.y - low.y + 1}, true)
	if resizing:
		MODULES.copy_cutouts(parts[stretch_index], piece)
	var pieces: Array[Dictionary] = [piece]
	var replaced: Array[int] = []
	if resizing:
		replaced.append(stretch_index)
	var error := ""
	if symmetry_enabled:
		var mirror := _mirrored_part(piece)
		if resizing:
			var mirror_index := _mirror_index(parts[stretch_index])
			if mirror_index >= 0:
				replaced.append(mirror_index)
				MODULES.copy_cutouts(parts[mirror_index], mirror)
				if parts[mirror_index].has("paint"):
					mirror.paint = parts[mirror_index].paint
				else:
					mirror.erase("paint")
				if mirror.type in MODULES.LIGHT_TYPES:
					mirror.light_colour = parts[mirror_index].get("light_colour", MODULES.DEFAULT_LIGHT_COLOUR)
					mirror.light_blinks = parts[mirror_index].get("light_blinks", false)
		if mirror.x != piece.x:
			pieces.append(mirror)
		elif MODULES.is_full_wedge(piece.type) or piece.type == "cargo_corner" or (piece.type == "cargo_edge" and int(piece.rotation) % 2 == 0):
			error = "This orientation cannot be mirrored on the center line."
	var layout: Array = []
	for i in range(parts.size()):
		if i not in replaced:
			layout.append(parts[i])
	layout.append_array(pieces)
	if error == "":
		var free_hull := _is_free_placement_hull(piece.type) and not interior_view
		if parts.is_empty() and (MODULES.is_armour_overlay(piece) or (not free_hull and not MODULES.supports_interior(piece.type))):
			error = "Place a hull block first."
		else:
			var fast_error: Variant = _plain_hull_addition_error(pieces) if free_hull and not resizing and piece.type == "retro_plain" else null
			var require_connected: bool = not free_hull and piece.type not in MODULES.SURFACE_DECORATIONS
			error = MODULES.validate(layout, false, false, require_connected) if fast_error == null else fast_error
			if error != "" and LIBRARY.is_draft_result(error):
				# Detached hull is valid in a draft; mounts and other geometry still have to pass validation.
				if interior_view or MODULES.is_armour_overlay(piece) or (resizing and MODULES.validate(parts, false, false) == error) or (not resizing and pieces.all(_touches_existing_hull)):
					error = ""
	return {"pieces":pieces, "layout":layout, "error":error, "size":MODULES.footprint(piece).size, "replaced":replaced}

# Adding a plain rectangle cannot invalidate mounts or floors under surface details.
# Other decorations may require empty slots, so keep the full check for those.
func _plain_hull_addition_error(pieces: Array[Dictionary]) -> Variant:
	if parts.is_empty() or not parts[0].get("fine_grid", false):
		return null
	if can_check_hull_additions == null:
		var has_other_details := parts.any(func(part: Dictionary) -> bool: return MODULES.is_decoration(part) and part.type not in MODULES.SURFACE_DECORATIONS)
		can_check_hull_additions = not has_other_details and MODULES.validate(parts, false, false, false).is_empty()
	if not can_check_hull_additions:
		return null
	if parts.size() + pieces.size() > MODULES.MAX_COMPONENTS:
		return "A ship needs 1–%d connected components." % MODULES.MAX_COMPONENTS
	var areas: Array[Rect2i] = []
	var grid := _build_grid()
	for piece in pieces:
		var area := MODULES.footprint(piece)
		if not grid.encloses(area):
			return "A component is outside the build area."
		for other_area in areas:
			if area.intersects(other_area):
				return "Components cannot overlap."
		areas.append(area)
	for part in parts:
		if not MODULES.is_exterior_structure(part):
			continue
		for area in areas:
			if MODULES.occupies_rect(part, area):
				return "Components cannot overlap."
	return ""

func _stretch_cell_at(position: Vector2) -> Vector2i:
	var grid := _build_grid()
	return _cell_at(position).clamp(grid.position, grid.end - Vector2i.ONE)

func _stretch_end_at(position: Vector2) -> Vector2i:
	if stretch_index < 0 and selected_type in MODULES.MAIN_ENGINE_TYPES:
		return _engine_anchor_at(position, stretch_rotation)
	return _stretch_cell_at(position)

func _finish_stretch(position: Vector2) -> void:
	if _grid_viewport().has_point(position):
		var resizing := stretch_index >= 0
		stretch_end = _stretch_end_at(position)
		if not resizing or stretch_end != stretch_start:
			var plan := _cached_stretch_plan(false)
			if plan.error == "":
				parts = plan.layout
				selected_parts.clear()
				status = "%s %s at %d × %d slots." % [MODULES.TYPES[plan.pieces[0].type].name, "resized" if resizing else "placed", plan.size.x, plan.size.y]
			else:
				status = plan.error
	stretching = false
	stretch_index = -1
	queue_redraw()

func _interior_placement_error(anchors: Array[Vector2i], kind: String) -> String:
	if kind in MODULES.COMMAND_TYPES and MODULES.has_command_deck(parts):
		return "A ship can have only one command deck."
	if parts.size() + anchors.size() > MODULES.MAX_COMPONENTS:
		return "A ship can have up to %d components." % MODULES.MAX_COMPONENTS
	for anchor in anchors:
		var piece := _new_piece(kind, anchor, "interior")
		if not _build_grid().encloses(MODULES.footprint(piece)):
			return "The module would extend outside the grid."
		for location in MODULES.occupied_cells(piece):
			var hull_index := _index_at(location, "exterior")
			if hull_index < 0 or not MODULES.has_interior_floor(parts[hull_index], location):
				return "The command deck needs three adjacent flat hull slots." if kind == "command_deck" else "Place this module on a fully covered hull slot."
			if _index_at(location, "interior") >= 0:
				return "That interior cell is occupied."
	return ""

func _hull_paint_hint() -> String:
	if triangle_paint_button.button_pressed:
		return "Click to paint half a slot, or drag to size a triangle. Press %s to rotate." % BINDINGS.label("builder_rotate")
	return "Paint hull slots or entire decorations. Toggle Triangle to paint half a hull slot."

func _paint_at(cell: Vector2i, restore: bool = false, pointer: Variant = null) -> void:
	if interior_view:
		return
	var locations: Array[Vector2i] = [cell]
	if symmetry_enabled:
		locations.append(Vector2i(MIRROR_X - cell.x, cell.y))
	var changed := 0
	var triangle := triangle_paint_corner if triangle_paint_button.button_pressed else -1
	var colour := "" if restore else paint_picker.color.to_html(false)
	for location in locations:
		var mirrored := location != cell
		var index := _paint_index_at(location, _mirror_pointer(pointer) if mirrored else pointer)
		if index < 0 or not MODULES.can_paint(parts[index].type):
			continue
		var part: Dictionary = parts[index]
		if triangle >= 0:
			if not MODULES.can_triangle_paint(part):
				continue
			MODULES.paint_triangle(part, location, triangle ^ 1 if mirrored else triangle, colour)
			changed += 1
			continue
		if MODULES.is_decoration(part):
			if restore:
				part.erase("paint")
			else:
				part.paint = colour
		else:
			MODULES.paint_square(part, MODULES.footprint(part), location, colour)
		changed += 1
	if changed > 0:
		# Colour changes affect the mesh and resize previews, but not flight stats.
		hull_mesh_dirty = true
		preview_key.clear()
		status = "Original colour restored." if restore else "Colour applied."
	else:
		status = "Triangle paint works on modular hull faces." if triangle >= 0 else "Paint works on hull blocks and decorations."

func _triangle_paint_bounds() -> Rect2i:
	var low := triangle_paint_start.min(triangle_paint_end)
	return Rect2i(low, triangle_paint_start.max(triangle_paint_end) - low + Vector2i.ONE)

func _mirrored_triangle_bounds(bounds: Rect2i) -> Rect2i:
	return Rect2i(Vector2i(STEP - bounds.end.x, bounds.position.y), bounds.size)

func _finish_triangle_paint(position: Vector2) -> void:
	if not _grid_viewport().has_point(position):
		return
	triangle_paint_end = _stretch_cell_at(position)
	var bounds := _triangle_paint_bounds()
	if bounds.size == Vector2i.ONE:
		_paint_at(bounds.position, false, position)
		return
	var colour := paint_picker.color.to_html(false)
	var mirror := _mirrored_triangle_bounds(bounds)
	var changed := false
	for part: Dictionary in parts:
		if not MODULES.can_triangle_paint(part):
			continue
		if MODULES.paint_triangle_area(part, bounds, triangle_paint_corner, colour):
			changed = true
		if symmetry_enabled and MODULES.paint_triangle_area(part, mirror, triangle_paint_corner ^ 1, colour):
			changed = true
	status = "Painted a %d × %d slot triangle." % [bounds.size.x, bounds.size.y] if changed else "Triangle paint works on modular hull faces."

func _decoration_tool() -> bool:
	return not interior_view and not select_mode and not paint_mode and not decal_mode and MODULES.DECORATION_TEXTURES.has(selected_type)

func _decoration_placement_error(detail: Dictionary) -> String:
	if not MODULES.on_grid(MODULES.footprint(detail), true):
		return "The decoration needs to fit inside the build area."
	var slot_detail := detail.duplicate()
	for cell in MODULES.occupied_cells(detail):
		if _index_at(cell, "decoration") >= 0:
			return "That slot already has a decoration."
		slot_detail.x = cell.x
		slot_detail.y = cell.y
		var mount_index := _index_at(MODULES.decoration_mount(slot_detail), "exterior")
		var support: Dictionary = parts[mount_index] if mount_index >= 0 else {}
		var error := MODULES.decoration_mount_error(slot_detail, support, _index_at(cell, "exterior") >= 0)
		if not error.is_empty():
			return error
	return ""

func _decoration_plan(cell: Vector2i) -> Dictionary:
	if selected_type == "retro_bridge" and MODULES.has_command_deck(parts):
		return {"error":"A ship can have only one command deck or bridge."}
	var detail := _new_piece(selected_type, cell, "decoration")
	var area := MODULES.footprint(detail)
	var mirror := _mirrored_part(detail)
	var mirror_area := MODULES.footprint(mirror)
	var mirrored := symmetry_enabled and area != mirror_area and selected_type != "retro_bridge"
	if mirrored and area.intersects(mirror_area):
		return {"error":"Centre the panel on the symmetry line or place it to one side."}
	if parts.size() + (2 if mirrored else 1) > MODULES.MAX_COMPONENTS:
		return {"error":"A ship can have up to %d components." % MODULES.MAX_COMPONENTS}
	var error := ""
	for offset in range(4 if selected_type in MODULES.EDGE_DECORATIONS else 1):
		detail.rotation = posmod(part_rotation + offset, 4)
		var primary_error := _decoration_placement_error(detail)
		if primary_error != "":
			if error.is_empty():
				error = primary_error
			continue
		if not mirrored:
			return {"details":[detail], "error":""}
		mirror = _mirrored_part(detail)
		if _decoration_placement_error(mirror) == "":
			return {"details":[detail, mirror], "error":""}
		error = "The mirrored detail needs a matching hull mount and a free slot."
	return {"error":error}

func _place_at(cell: Vector2i) -> void:
	_invalidate_layout()
	if not _build_grid().has_point(cell):
		return
	if not MODULES.can_place_on_layer(selected_type, interior_view):
		return
	if _armour_selected():
		return
	if MODULES.DECORATION_TEXTURES.has(selected_type):
		var plan := _decoration_plan(cell)
		if plan.error == "":
			parts.append_array(plan.details)
			status = "%s placed." % MODULES.TYPES[selected_type].name
		else:
			status = plan.error
		return
	var piece := _new_piece(selected_type, cell, "interior" if interior_view else "exterior")
	var reflected := _mirrored_part(piece)
	var mirror_cell := MODULES.footprint(reflected).position
	var self_mirrored := cell == mirror_cell
	if symmetry_enabled and self_mirrored:
		var directional := selected_type == "triangle" or MODULES.ENGINE_NOZZLE_OFFSETS.has(selected_type)
		var asymmetric := selected_type in ["wedge", "retro_wedge", "light_wedge", "wedge_half", "wing", "cargo_corner"] or (selected_type == "cargo_edge" and part_rotation % 2 == 0) or (directional and part_rotation % 2 != 0)
		if asymmetric:
			status = "This orientation cannot be mirrored on the center line."
			return
	if interior_view:
		var locations: Array[Vector2i] = [cell]
		if symmetry_enabled and not self_mirrored and selected_type not in MODULES.COMMAND_TYPES:
			locations.append(mirror_cell)
		var placement_error := _interior_placement_error(locations, selected_type)
		if placement_error != "":
			status = placement_error
			return
		if locations.size() == 2 and MODULES.footprint(piece).intersects(MODULES.footprint(reflected)):
			status = "Mirrored modules cannot overlap."
			return
		parts.append(piece)
		if locations.size() == 2:
			parts.append(reflected)
		status = "%s installed inside the hull." % MODULES.TYPES[selected_type].name
		return
	if selected_type in MODULES.TURRETS:
		var locations: Array[Vector2i] = [cell]
		if symmetry_enabled:
			var other_cell := Vector2i(MIRROR_X - cell.x, cell.y)
			if _index_at(other_cell) != _index_at(cell):
				locations.append(other_cell)
		for location in locations:
			var index := _index_at(location)
			if index < 0 or parts[index].type not in MODULES.TURRET_BASE_TYPES or parts[index].has("turret"):
				status = "Place turrets on empty turret bases."
				return
		for location in locations:
			parts[_index_at(location)].turret = selected_type
		status = "%s mounted." % MODULES.TYPES[selected_type].name
		return
	if _index_at(cell) >= 0:
		return
	if _index_at(cell, "decoration") >= 0 and parts[_index_at(cell, "decoration")].type != "retro_antenna":
		status = "Remove the decoration before building in this slot."
		return
	if selected_type == "cockpit" and (parts.any(func(part: Dictionary) -> bool: return part.type == "cockpit") or (symmetry_enabled and not self_mirrored)):
		status = "Only one exterior cockpit is allowed. In symmetry mode, place it on the center line."
		return
	var placements := {cell:piece}
	if symmetry_enabled and not self_mirrored:
		if _index_at(mirror_cell) >= 0:
			status = "The mirrored cell is occupied."
			return
		if _index_at(mirror_cell, "decoration") >= 0 and parts[_index_at(mirror_cell, "decoration")].type != "retro_antenna":
			status = "Remove the decoration from the mirrored slot first."
			return
		placements[mirror_cell] = reflected
	if parts.size() + placements.size() > MODULES.MAX_COMPONENTS:
		status = "A ship can have up to %d components." % MODULES.MAX_COMPONENTS
		return
	var free_hull := _is_free_placement_hull(selected_type)
	var starting_component := free_hull or (placements.size() == 1 and (MODULES.supports_interior(selected_type) or selected_type == "cockpit"))
	if parts.is_empty() and not starting_component:
		status = "Place a hull block first."
		return
	var layout := parts + placements.values()
	var error := MODULES.validate(layout, false, false)
	if error != "" and not (LIBRARY.is_draft_result(error) and (free_hull or placements.values().all(_touches_existing_hull))):
		status = error
		return
	parts = layout
	status = "%s placed." % MODULES.TYPES[selected_type].name

func _hull_removal_error(cell: Vector2i) -> String:
	if _index_at(cell, MODULES.ARMOUR_LAYER) >= 0:
		return "Remove the armour over this block first."
	if _index_at(cell, "interior") >= 0:
		return "Remove the interior equipment beneath this block first."
	for part in parts:
		if MODULES.is_decoration(part):
			for slot in MODULES.occupied_cells(part):
				var detail: Dictionary = part.duplicate()
				detail.x = slot.x
				detail.y = slot.y
				if detail.type != "retro_antenna" and MODULES.decoration_mount(detail) == cell:
					return "Remove the detail attached to this block first."
	return ""

func _remove_blocks(index: int, cell: Vector2i, pointer: Variant = null) -> void:
	var part: Dictionary = parts[index]
	var kind: String = part.type
	var targets := {cell:index}
	if symmetry_enabled:
		var reflected := Vector2i(MIRROR_X - cell.x, cell.y)
		var mirror := _index_at(reflected, part.get("layer", "exterior"), _mirror_pointer(pointer))
		if mirror >= 0 and parts[mirror].type == kind:
			targets[reflected] = mirror
	if MODULES.is_exterior_structure(part):
		for slot in targets:
			var error := _hull_removal_error(slot)
			if error != "":
				status = error
				return
	var affected: Array[int] = []
	for slot in targets:
		var target: int = targets[slot]
		MODULES.remove_block(parts[target], slot)
		if target not in affected:
			affected.append(target)
	affected.sort()
	affected.reverse()
	for target in affected:
		if MODULES.occupied_rows(parts[target]).is_empty():
			selected_parts.erase(parts[target])
			parts.remove_at(target)
	status = "%s block removed." % MODULES.TYPES[kind].name if targets.size() == 1 else "Mirrored %s blocks removed." % MODULES.TYPES[kind].name.to_lower()
	if not interior_view and not parts.is_empty():
		var error := MODULES.validate(parts, false)
		if error != "":
			status += " " + error

func _mirror_pointer(pointer: Variant) -> Variant:
	if not pointer is Vector2:
		return null
	var axis := _grid_center().x + MIRROR_X * 0.5 * _grid_spacing()
	return Vector2(2.0 * axis - pointer.x, pointer.y)

func _remove_at(cell: Vector2i, pointer: Variant = null) -> void:
	_invalidate_layout()
	var index := _index_at(cell, "", pointer)
	if not interior_view:
		var armour_index := _index_at(cell, MODULES.ARMOUR_LAYER)
		if _armour_selected():
			if armour_index >= 0:
				_remove_blocks(armour_index, cell)
			return
		var detail_index := _index_at(cell, "decoration")
		if detail_index >= 0:
			var detail: Dictionary = parts[detail_index]
			if detail.type in MODULES.SURFACE_DECORATIONS or detail.type in ["armour_panel", "retro_bridge"]:
				var mirror_index := _mirror_index(detail) if symmetry_enabled and detail.type != "retro_bridge" else -1
				if mirror_index >= 0:
					parts.remove_at(mirror_index)
				parts.erase(detail)
				status = "%s removed." % MODULES.TYPES[detail.type].name
				return
			if MODULES.footprint(detail).get_area() > 1:
				if symmetry_enabled and cell.x != 0:
					var reflected := Vector2i(-cell.x, cell.y)
					var mirror := _index_at(reflected, "decoration")
					if mirror >= 0 and parts[mirror].type == detail.type:
						var mirror_detail: Dictionary = parts[mirror]
						MODULES.remove_block(mirror_detail, reflected)
						if MODULES.occupied_cells(mirror_detail).is_empty():
							parts.erase(mirror_detail)
				MODULES.remove_block(detail, cell)
				if MODULES.occupied_cells(detail).is_empty():
					parts.erase(detail)
				status = "%s block removed." % MODULES.TYPES[detail.type].name
				return
			if symmetry_enabled and cell.x != 0:
				var mirror := _index_at(Vector2i(-cell.x, cell.y), "decoration")
				if mirror >= 0 and parts[mirror].type == detail.type:
					parts.remove_at(mirror)
			parts.erase(detail)
			status = "%s removed." % MODULES.TYPES[detail.type].name
			return
		if _decoration_tool():
			return
		if armour_index >= 0:
			_remove_blocks(armour_index, cell)
			return
	if index < 0:
		return
	var part: Dictionary = parts[index]
	var kind: String = part.type
	if MODULES.can_stretch(kind) and kind not in MODULES.MAIN_ENGINE_TYPES:
		_remove_blocks(index, cell, pointer)
		return
	var indices: Array[int] = [index]
	if symmetry_enabled and kind not in MODULES.COMMAND_TYPES:
		var mirror := _mirror_index(part)
		if mirror >= 0:
			indices.append(mirror)
	if not interior_view:
		for remove_index in indices:
			for slot in MODULES.occupied_cells(parts[remove_index]):
				var error := _hull_removal_error(slot)
				if error != "":
					status = error
					return
	var removing_turret: bool = part.has("turret")
	var removed_name: String = MODULES.TYPES[part.get("turret", kind)].name
	indices.sort()
	indices.reverse()
	for remove_index in indices:
		selected_parts.erase(parts[remove_index])
		if removing_turret:
			parts[remove_index].erase("turret")
		else:
			parts.remove_at(remove_index)
	var error := "" if interior_view else MODULES.validate(parts, false)
	status = "%s removed." % removed_name if error == "" else "%s removed. %s" % [removed_name, error]

func _surface_moves_with_selection(detail: Dictionary) -> bool:
	for cell in MODULES.occupied_cells(detail):
		var support_index := _index_at(cell, "exterior")
		if support_index < 0 or not selected_parts.has(parts[support_index]):
			return false
	return true

func _decoration_moves_with_selection(detail: Dictionary) -> bool:
	if detail.type in MODULES.SURFACE_DECORATIONS or detail.type in ["armour_panel", "retro_bridge"]:
		return _surface_moves_with_selection(detail)
	var mount_index := _index_at(MODULES.decoration_mount(detail), "exterior")
	return mount_index >= 0 and selected_parts.has(parts[mount_index])

func _finish_selection(release_position: Vector2) -> void:
	var cell := _cell_at(release_position)
	if marquee_active:
		marquee_end = cell
		var low := marquee_start.min(cell)
		var selection := Rect2i(low, marquee_start.max(cell) - low + Vector2i.ONE)
		selected_parts.clear()
		for part in parts:
			var selectable := MODULES.is_armour_overlay(part) if _armour_selected() else MODULES.is_exterior_structure(part)
			if selectable and MODULES.occupies_rect(part, selection):
				selected_parts.append(part)
		marquee_active = false
		_sync_light_tools(true)
		status = "%d parts selected. Drag the selection to move it." % selected_parts.size() if not selected_parts.is_empty() else "No parts selected."
	elif moving_selection:
		move_delta = cell - move_anchor
		var layout: Array = []
		var moving: Array[Dictionary] = []
		var equipment := parts.filter(MODULES.is_interior)
		for part in parts:
			var moves := selected_parts.has(part)
			if moves and MODULES.is_exterior_structure(part):
				for module in equipment:
					var overlap := MODULES.footprint(module).intersection(MODULES.footprint(part))
					if not MODULES.occupies_rect(part, overlap):
						continue
					if module.has("cutouts") and not MODULES.occupied_cells(module).any(func(slot: Vector2i) -> bool: return MODULES.occupies(part, slot)):
						continue
					status = "Remove interior equipment before moving its hull piece."
					moving_selection = false
					move_delta = Vector2i.ZERO
					queue_redraw()
					return
			elif MODULES.is_armour_overlay(part):
				moves = moves or _surface_moves_with_selection(part)
			elif MODULES.is_decoration(part):
				moves = _decoration_moves_with_selection(part)
			if moves:
				moving.append(part)
				var moved: Dictionary = part.duplicate()
				moved.x += move_delta.x
				moved.y += move_delta.y
				layout.append(moved)
			else:
				layout.append(part)
		var error := MODULES.validate(layout, false, false)
		if error in ["", "Every component must connect to the ship."]:
			for part in moving:
				part.x += move_delta.x
				part.y += move_delta.y
			status = "Selection moved." if error == "" else "Selection moved. " + error
		else:
			status = error
		moving_selection = false
		move_delta = Vector2i.ZERO
	queue_redraw()

func _drag_line(start: Vector2i, target: Vector2i, erase: bool) -> void:
	# Include skipped cells and take orthogonal steps so diagonal drags stay connected.
	var grid := _build_grid()
	var end := target.clamp(grid.position, grid.end - Vector2i.ONE)
	var current := start
	var dx := absi(end.x - current.x)
	var dy := absi(end.y - current.y)
	var step_x := signi(end.x - current.x)
	var step_y := signi(end.y - current.y)
	var x_steps := 0
	var y_steps := 0
	while x_steps < dx or y_steps < dy:
		if x_steps < dx and (y_steps >= dy or (1 + 2 * x_steps) * dy <= (1 + 2 * y_steps) * dx):
			current.x += step_x
			x_steps += 1
		else:
			current.y += step_y
			y_steps += 1
		var pointer: Variant = cursor_position if current == target else null
		if erase:
			_remove_at(current, pointer)
			if not erasing:
				break
		elif paint_mode:
			_paint_at(current, false, pointer)
		else:
			_place_at(current)
	if erase:
		last_erase_cell = end
	else:
		last_paint_cell = end

func _finish_erase_area(release_position: Vector2) -> void:
	erase_area_end = _stretch_cell_at(release_position)
	var low := erase_area_start.min(erase_area_end)
	var high := erase_area_start.max(erase_area_end)
	var visited := {}
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, y)
			if visited.has(cell):
				continue
			var reflected := Vector2i(MIRROR_X - x, y)
			var before: Array = []
			if symmetry_enabled:
				for layer in (["interior"] if interior_view else ["exterior", MODULES.ARMOUR_LAYER, "decoration"]):
					var index := _index_at(reflected, layer)
					if index >= 0:
						var part: Dictionary = parts[index]
						before.append({"part": part, "layer": layer, "turret": part.get("turret", "")})
			_remove_at(cell)
			for snapshot in before:
				var index := _index_at(reflected, snapshot.layer)
				if index < 0 or not is_same(parts[index], snapshot.part) or parts[index].get("turret", "") != snapshot.turret:
					visited[reflected] = true
					break
	erase_area_active = false
	queue_redraw()

var pan_trigger: InputEvent
var edit_trigger: InputEvent
var last_pointer := Vector2.INF

func _decal_pixel(position: Vector2) -> Vector2:
	return ((position - _grid_center()) / _grid_spacing() + Vector2.ONE * 0.5) * DECALS.SIDE

func _decal_canvas_has_point(position: Vector2) -> bool:
	return _grid_viewport().has_point(position) and _build_grid().has_point(_cell_at(position))

func _decal_shape_path() -> PackedVector2Array:
	var a := decal_shape_start
	var b := decal_shape_end
	if decal_tool == DecalTool.RECTANGLE:
		return PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), a])
	return PackedVector2Array([a, b])

func _continue_decal(position: Vector2, released := false) -> void:
	if not _decal_canvas_has_point(position):
		decal_last = Vector2.INF
		decal_shape_end = Vector2.INF
		return
	if decal_shape_start.is_finite():
		decal_shape_end = position
		if released:
			if decal_tool == DecalTool.CIRCLE:
				decal_stroke.circle(_decal_pixel(decal_shape_start), _decal_pixel(decal_shape_end), int(decal_size.value), decal_colour.color, symmetry_enabled)
			else:
				var pixels := PackedVector2Array()
				for point in _decal_shape_path():
					pixels.append(_decal_pixel(point))
				decal_stroke.path(pixels, int(decal_size.value), decal_colour.color, symmetry_enabled)
		return
	if decal_tool == DecalTool.FILL and not decal_stroke_erases:
		return
	var point := _decal_pixel(position)
	if point == decal_last:
		return
	var colour := DECALS.BLANK if decal_stroke_erases else decal_colour.color
	decal_stroke.stroke(decal_last if decal_last.is_finite() else point, point, int(decal_size.value), colour, symmetry_enabled)
	decal_last = point

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventMouse:
		last_pointer = get_global_transform_with_canvas().affine_inverse() * event.position
	if decal_stroke != null and event is InputEventMouseMotion:
		cursor_position = _pointer()
		show_cursor = _decal_canvas_has_point(cursor_position)
		_continue_decal(cursor_position)
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if decal_mode and show_cursor and event is InputEventMouseMotion and not _grid_viewport().has_point(_pointer()):
		show_cursor = false
		queue_redraw()
	if panning and event is InputEventMouseMotion:
		var position := _pointer()
		grid_pan += position - pan_last_position
		pan_last_position = position
		show_cursor = false
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if BINDINGS.released_trigger(event, pan_trigger):
		panning = false
		pan_trigger = null
		get_viewport().set_input_as_handled()
		return
	if triangle_paint_drag and event is InputEventMouseMotion:
		triangle_paint_end = _stretch_cell_at(_pointer())
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if BINDINGS.released_trigger(event, edit_trigger):
		var position := _pointer()
		if triangle_paint_drag:
			_finish_triangle_paint(position)
			queue_redraw()
		if decal_stroke != null:
			_continue_decal(position, true)
			queue_redraw()
		if stretching:
			_finish_stretch(position)
		if marquee_active or moving_selection:
			_finish_selection(position)
		if erase_area_active:
			_finish_erase_area(position)
		painting = false
		erasing = false
		edit_trigger = null
		_finish_gesture()
		get_viewport().set_input_as_handled()
		return
	if design_dialog.visible or exit_dialog.visible or generator_dialog.visible or clear_dialog.visible or not event is InputEventKey:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if _edit_shortcut(event):
		get_viewport().set_input_as_handled()
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if (hovered == self or hovered == null) and _grid_action(event, _pointer()):
		get_viewport().set_input_as_handled()

func _pointer() -> Vector2:
	return last_pointer if last_pointer.is_finite() else get_local_mouse_position()

func _edit_shortcut(event: InputEvent) -> bool:
	if BINDINGS.pressed(event, "builder_undo"):
		_undo_edit()
	elif BINDINGS.pressed(event, "builder_rotate"):
		if paint_mode:
			if triangle_paint_button.button_pressed:
				triangle_paint_corner = (triangle_paint_corner + 1) % 4
		else:
			part_rotation = (part_rotation + (2 if selected_type in ["command_deck", "retro_bridge"] else 1)) % 4
	elif BINDINGS.pressed(event, "builder_flip") and not paint_mode:
		part_flipped = not part_flipped
	else:
		return false
	queue_redraw()
	return true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_finish_gesture()
		painting = false
		erasing = false
		erase_area_active = false
		panning = false
		stretching = false
		stretch_index = -1
		marquee_active = false
		moving_selection = false
		move_delta = Vector2i.ZERO
		pan_trigger = null
		edit_trigger = null
		last_pointer = Vector2.INF

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		cursor_position = event.position
		cursor_cell = _cell_at(event.position)
		show_cursor = _grid_viewport().has_point(event.position) and _build_grid().has_point(cursor_cell)
		if erase_area_active:
			erase_area_end = _stretch_cell_at(event.position)
		elif marquee_active:
			marquee_end = cursor_cell
		elif moving_selection:
			move_delta = cursor_cell - move_anchor
		elif stretching:
			stretch_end = _stretch_end_at(event.position)
		elif painting:
			var mods := int(BINDINGS.describe(edit_trigger).get("mods", 0))
			if paint_mode or (event.get_modifiers_mask() & mods) == mods:
				_drag_line(last_paint_cell, cursor_cell, false)
			else:
				painting = false
		elif erasing:
			_drag_line(last_erase_cell, cursor_cell, true)
		queue_redraw()
	elif event is InputEventPanGesture:
		if not panning and edit_trigger == null and _grid_viewport().has_point(event.position) and not is_zero_approx(event.delta.y):
			var steps: float = -event.delta.y / TRACKPAD_PIXELS_PER_ZOOM_STEP
			_zoom_grid_at(event.position, pow(GRID_ZOOM_STEP, steps))
			accept_event()
	elif event is InputEventMouseButton and (_edit_shortcut(event) or _grid_action(event, event.position)):
		accept_event()

func _grid_action(event: InputEvent, position: Vector2) -> bool:
	if not event.is_pressed() or event.is_echo() or not _grid_viewport().has_point(position):
		return false
	if BINDINGS.pressed(event, "builder_zoom_in") or BINDINGS.pressed(event, "builder_zoom_out"):
		if decal_stroke == null:
			_zoom_grid_at(position, GRID_ZOOM_STEP if BINDINGS.pressed(event, "builder_zoom_in") else 1.0 / GRID_ZOOM_STEP)
		return true
	if BINDINGS.pressed(event, "builder_pan"):
		if edit_trigger == null:
			panning = true
			pan_trigger = event
			pan_last_position = position
		return true
	var cell := _cell_at(position)
	if panning or not _build_grid().has_point(cell):
		return false
	var resize := BINDINGS.pressed(event, "builder_resize")
	var erase_area := BINDINGS.pressed(event, "builder_erase_area")
	var erase := erase_area or BINDINGS.pressed(event, "builder_erase")
	if not erase and not resize and not BINDINGS.pressed(event, "builder_place"):
		return false
	if palette_search.has_focus():
		palette_search.release_focus()
	if edit_trigger != null:
		if erase and stretching:
			stretching = false
			stretch_index = -1
			queue_redraw()
		return true
	_finish_gesture()
	if decal_mode and decal_tool == DecalTool.PICKER and not erase:
		var colour := DECALS.new(parts).sample(Vector2i(_decal_pixel(position).floor()))
		if colour.a > 0.0:
			_choose_decal_colour(colour)
			status = "Picked decal colour #%s." % colour.to_html(false).to_upper()
		else:
			status = "No decal colour here. Click a painted pixel."
		queue_redraw()
		return true
	gesture_before = parts.duplicate(true)
	edit_trigger = event
	if decal_mode:
		decal_stroke = DECALS.new(parts)
		decal_stroke_erases = erase or decal_tool == DecalTool.ERASER
		if decal_tool in [DecalTool.LINE, DecalTool.RECTANGLE, DecalTool.CIRCLE] and not decal_stroke_erases:
			decal_shape_start = position
			decal_shape_end = position
		elif decal_tool == DecalTool.FILL and not decal_stroke_erases:
			var changed := decal_stroke.fill(Vector2i(_decal_pixel(position).floor()), decal_colour.color, symmetry_enabled)
			status = "Decal area filled." if changed else "Nothing to fill here. Choose a different colour or click on hull."
		else:
			_continue_decal(position)
	elif erase:
		erase_area_active = erase_area
		erasing = not erase_area_active
		last_erase_cell = cell
		if erase_area_active:
			erase_area_start = cell
			erase_area_end = cell
		else:
			_remove_at(cell, position)
	elif paint_mode:
		if triangle_paint_button.button_pressed:
			triangle_paint_drag = true
			triangle_paint_start = cell
			triangle_paint_end = cell
		else:
			painting = true
			last_paint_cell = cell
			_paint_at(cell, false, position)
	elif resize and _start_stretch(cell, true, position):
		pass
	elif select_mode:
		var index := _index_at(cell, MODULES.ARMOUR_LAYER if _armour_selected() else "", position)
		if index >= 0 and selected_parts.has(parts[index]):
			moving_selection = true
			move_anchor = cell
			move_delta = Vector2i.ZERO
		else:
			marquee_active = true
			marquee_start = cell
			marquee_end = cell
	elif not _start_stretch(cell, false, position):
		painting = resize and selected_type != "armour_panel"
		last_paint_cell = cell
		_place_at(cell)
	queue_redraw()
	return true

func _design_dimensions() -> Vector2:
	return MODULES.design_dimensions_meters(parts)

func _flight_performance() -> Dictionary:
	if parts.is_empty() or not performance_profile.is_valid():
		return {"acceleration": 0.0, "speed": 0.0, "turn": 0.0, "boost": 0.0, "hyperdrive": 0.0}
	var profile: Dictionary = performance_profile.call(parts)
	return {"acceleration": float(profile.travel_acceleration) / speed_unit,
		"speed": float(profile.normal_speed) / speed_unit, "turn": rad_to_deg(float(profile.turn_rate)),
		"boost": float(profile.boost) / speed_unit, "hyperdrive": float(profile.hyperdrive) / speed_unit}

func _invalidate_layout() -> void:
	validated_error = null
	can_check_hull_additions = null
	hull_mesh_dirty = true
	layout_cache.clear()
	preview_key.clear()

func _cached_stretch_plan(hover: bool) -> Dictionary:
	var anchor := _engine_anchor_at(cursor_position, part_rotation) if hover and selected_type in MODULES.MAIN_ENGINE_TYPES else cursor_cell
	var key := [hover, selected_type, interior_view, symmetry_enabled, part_rotation, part_flipped, parts.size()]
	if hover:
		key.append(anchor)
	else:
		key.append_array([stretch_start, stretch_end, stretch_index, stretch_rotation])
	if key != preview_key:
		preview_key = key
		cached_preview = _stretch_plan(hover)
	return cached_preview

func _connection_points(window: Rect2i) -> Array:
	# At edit zoom, only cells in or just beside the viewport can show a marker.
	# Clip before expanding the hull rows, even if the design spans 3,000 cells.
	var occupied := {}
	var points := {}
	var lookup := window.grow(1)
	for part in parts:
		if not MODULES.is_exterior_structure(part) or not MODULES.footprint(part).intersects(lookup):
			continue
		var rows := MODULES.occupied_rows(part)
		for y in range(lookup.position.y, lookup.end.y):
			for span: Vector2i in rows.get(y, []):
				for x in range(maxi(span.x, lookup.position.x), mini(span.y, lookup.end.x)):
					var cell := Vector2i(x, y)
					# Complementary wedges fill the slot and expose all four edges.
					occupied[cell] = null if occupied.has(cell) else part
	var directions := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	for cell: Vector2i in occupied:
		for direction: Vector2i in directions:
			var neighbor := cell + direction
			if window.has_point(neighbor) and not occupied.has(neighbor) and (occupied[cell] == null or MODULES.touches_edge(occupied[cell], cell, direction)):
				points[neighbor] = true
	return points.keys()

func _refresh_layout_cache() -> void:
	if not layout_cache.is_empty() and layout_cache.count == parts.size():
		return
	layout_cache = {
		"count": parts.size(), "totals": MODULES.stats(parts), "flight": _flight_performance(),
		"dimensions": _design_dimensions(), "error": MODULES.validate(parts) if validated_error == null else validated_error,
		"clearance": MODULES.clearance_issues(parts),
		"armour": MODULES.armour_borders(parts), "glass": MODULES.window_render_context(parts),
	}
	_refresh_inspector()

func _refresh_inspector() -> void:
	var totals: Dictionary = layout_cache.totals
	var flight: Dictionary = layout_cache.flight
	var dimensions: Vector2 = layout_cache.dimensions
	inspector.update_readout([
		RANDOMIZER.class_for_design(parts, dimensions.y) if not parts.is_empty() else "—",
		"%.1f m" % dimensions.y, "%.1f m" % dimensions.x, str(parts.size()), str(int(totals.mass)), str(int(totals.health)),
		"%.2f km/s²" % flight.acceleration, "%.2f km/s" % flight.speed, "%.1f°/s max" % flight.turn,
		"%.2f km/s" % flight.boost, "%.2f km/s" % flight.hyperdrive, "%+d" % int(totals.power),
		str(int(totals.shield)), "%.1f HP/s" % totals.shield_recharge,
		str(int(totals.weapon)), str(int(totals.cargo)), "%s / sec" % str(totals.mining),
		"%d / %d%s" % [totals.crew_required, totals.crew_capacity, " (short)" if totals.crew_required > totals.crew_capacity else ""],
	], layout_cache.error, totals.power < 0.0)

func _draw_edge_bands(bands: Array, center: Vector2, spacing: float) -> void:
	for band in bands:
		var screen := PackedVector2Array()
		for point: Vector2 in band.polygon:
			screen.append(center + point * spacing)
		draw_colored_polygon(screen, band.color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI_BACKGROUND)
	var center := _grid_center()
	var spacing := _grid_spacing()
	var part_scale := spacing / MODULES.FINE_CELL
	var grid := _build_grid()
	var view := _grid_viewport()
	draw_rect(view, UI_GRID)
	_refresh_layout_cache()
	var origin := center + Vector2.ONE * MIRROR_X * 0.5 * spacing
	var placement_hover := show_cursor and not select_mode and not paint_mode and not decal_mode and not panning and not erasing
	var armour_hover := placement_hover and _armour_selected()
	var engine_hover := placement_hover and selected_type in MODULES.MAIN_ENGINE_TYPES
	var outlined_hull := selected_type in MODULES.WINDOW_TYPES or selected_type in MODULES.LIGHT_TYPES or selected_type == MODULES.CIRCLE_HULL
	var shaped_hover := placement_hover and not interior_view and (MODULES.can_fill_wedge_slot(selected_type) or (outlined_hull and _index_at(cursor_cell) < 0))
	var preview_plan := _cached_stretch_plan(false) if stretching else (_cached_stretch_plan(true) if (armour_hover or engine_hover or shaped_hover) else {})
	var valid_preview: bool = not preview_plan.is_empty() and preview_plan.error == ""
	var armour_layout: Array = preview_plan.layout if valid_preview else parts
	if not interior_view and moving_selection and not valid_preview:
		armour_layout = parts.duplicate()
		for index in range(parts.size()):
			var part: Dictionary = parts[index]
			if selected_parts.has(part) or (MODULES.is_armour_overlay(part) and _surface_moves_with_selection(part)):
				var moved := part.duplicate()
				moved.x += move_delta.x
				moved.y += move_delta.y
				armour_layout[index] = moved
	var placed_count: int = armour_layout.size() - (preview_plan.pieces.size() if valid_preview else 0)
	var armour_borders: Dictionary = {}
	var glass: Dictionary = {}
	if not interior_view:
		var glazing_changed: bool = moving_selection or (valid_preview and preview_plan.pieces[0].type in MODULES.WINDOW_TYPES)
		glass = MODULES.window_render_context(armour_layout) if glazing_changed else layout_cache.glass
		if valid_preview or moving_selection:
			armour_borders = MODULES.armour_borders(armour_layout) if not layout_cache.armour.is_empty() or (valid_preview and MODULES.is_armour(preview_plan.pieces[0].type)) else {}
		else:
			armour_borders = layout_cache.armour
	var totals: Dictionary = layout_cache.totals
	var power_bonus_by_cell: Dictionary = totals.power_bonus_by_cell
	var grid_rect := Rect2(center + (Vector2(grid.position) - Vector2.ONE * 0.5) * spacing, Vector2(grid.size) * spacing)
	var fine_line := Color(0.23, 0.4, 0.5, 0.18)
	var coarse_line := Color(0.32, 0.53, 0.66, 0.35)
	var visible_grid := view.intersection(grid_rect)
	if visible_grid.has_area():
		var stride := 1 if spacing >= 3.0 else STEP if spacing * STEP >= 3.0 else STEP * 5
		var lo := (visible_grid.position - grid_rect.position) / spacing
		var hi := (visible_grid.end - grid_rect.position) / spacing
		for x in range(ceili(lo.x / stride) * stride, floori(hi.x) + 1, stride):
			var grid_x := grid_rect.position.x + x * spacing
			draw_line(Vector2(grid_x, visible_grid.position.y), Vector2(grid_x, visible_grid.end.y), coarse_line if x % STEP == 0 else fine_line)
		for y in range(ceili(lo.y / stride) * stride, floori(hi.y) + 1, stride):
			var grid_y := grid_rect.position.y + y * spacing
			draw_line(Vector2(visible_grid.position.x, grid_y), Vector2(visible_grid.end.x, grid_y), coarse_line if y % STEP == 0 else fine_line)
		if symmetry_enabled and origin.x >= visible_grid.position.x and origin.x <= visible_grid.end.x:
			draw_line(Vector2(origin.x, visible_grid.position.y), Vector2(origin.x, visible_grid.end.y), Color(0.42, 0.75, 1.0, 0.3), 2.0)
	var origin_rect := Rect2(origin - Vector2.ONE * spacing * STEP * 0.5, Vector2.ONE * spacing * STEP)
	draw_rect(origin_rect, Color(0.18, 0.70, 0.92, 0.12))
	draw_rect(origin_rect, Color(0.35, 0.85, 1.0, 0.6), false, 2.0)
	if not interior_view and not stretching and spacing >= 3.0:
		var low := Vector2i(((view.position - center) / spacing).floor())
		var high := Vector2i(((view.end - center) / spacing).ceil()) + Vector2i.ONE
		var window := Rect2i(low, high - low).intersection(grid)
		if layout_cache.get("connection_window") != window:
			layout_cache.connection_window = window
			layout_cache.connection_points = _connection_points(window)
		for cell in layout_cache.connection_points:
			var point := center + Vector2(cell) * spacing
			if view.has_point(point):
				draw_circle(point, minf(3.0, spacing * 0.14), Color(0.3, 0.8, 1.0, 0.55))
	var batch_hull: bool = not interior_view and not moving_selection and (not valid_preview or preview_plan.replaced.is_empty())
	if batch_hull:
		if hull_mesh_dirty:
			hull_mesh = MODULES.tiled_hull_mesh(parts, Vector2.ONE * (MODULES.FINE_CELL - MODULES.CELL) * 0.5, 1.0, panel_seed, panel_style)
			hull_mesh_dirty = false
		if hull_mesh != null:
			draw_mesh(hull_mesh, MODULES.hull_mesh_texture(hull_mesh), Transform2D(0.0, Vector2.ONE * part_scale, 0.0, center))
	var mounted_turrets: Array[Dictionary] = []
	var layout_index := -1
	for i in range(parts.size()):
		if valid_preview and i in preview_plan.replaced:
			continue
		layout_index += 1
		var part: Dictionary = parts[i]
		if not MODULES.is_exterior_structure(part):
			continue
		var area_in_cells := MODULES.footprint(part)
		var chosen := selected_parts.has(part)
		var draw_cell := area_in_cells.position + move_delta if chosen and moving_selection else area_in_cells.position
		var part_position := center + Vector2(draw_cell) * spacing
		if part.has("turret"):
			mounted_turrets.append({"type": part.turret, "position": part_position + Vector2.ONE * MIRROR_X * 0.5 * spacing})
		var piece_rect := Rect2(part_position - Vector2.ONE * spacing * 0.5, Vector2(area_in_cells.size) * spacing)
		if part.type not in MODULES.MAIN_ENGINE_TYPES and not piece_rect.grow(spacing).intersects(view):
			continue
		if chosen:
			draw_rect(piece_rect, Color(0.25, 0.68, 1.0, 0.28))
		if interior_view:
			if MODULES.supports_interior(part.type) or part.type in ["window_wedge", "light_wedge"]:
				if part.type == MODULES.LEGACY_CIRCLE_HULL:
					MODULES.draw_part(self, part, part_position, part_scale, 0.28)
				if part.has("cutouts") or part.type in ["window_wedge", "light_wedge"] or MODULES.is_circle_hull(part.type):
					var floor_rows := MODULES.occupied_rows(part)
					for y: int in floor_rows:
						for span: Vector2i in floor_rows[y]:
							# Wedge windows only support equipment on cells entirely inside the triangle.
							if part.type in ["window_wedge", "light_wedge"]:
								while span.x < span.y and not MODULES.has_interior_floor(part, Vector2i(span.x, y)):
									span.x += 1
								while span.x < span.y and not MODULES.has_interior_floor(part, Vector2i(span.y - 1, y)):
									span.y -= 1
							if span.x >= span.y:
								continue
							var floor_position := piece_rect.position + Vector2(Vector2i(span.x, y) - area_in_cells.position) * spacing
							var floor_run := Rect2(floor_position, Vector2(span.y - span.x, 1) * spacing)
							if floor_run.intersects(view):
								draw_rect(floor_run, Color("4a5860"))
								if spacing >= 3.0:
									draw_rect(floor_run, Color("61737d"), false, 1.0)
									var start := maxi(1, ceili((view.position.x - floor_run.position.x) / spacing))
									var end := mini(span.y - span.x, ceili((view.end.x - floor_run.position.x) / spacing))
									for x in range(start, end):
										var top := floor_run.position + Vector2(x * spacing, 0)
										draw_line(top, top + Vector2(0, spacing), Color("61737d"))
				else:
					draw_rect(piece_rect, Color("4a5860"))
					draw_rect(piece_rect, Color("82949a"), false, 1.0)
					if spacing >= 3.0:
						for x in range(1, area_in_cells.size.x):
							var top := piece_rect.position + Vector2(x * spacing, 0)
							draw_line(top, top + Vector2(0, piece_rect.size.y), Color("61737d"))
						for y in range(1, area_in_cells.size.y):
							var left := piece_rect.position + Vector2(0, y * spacing)
							draw_line(left, left + Vector2(piece_rect.size.x, 0), Color("61737d"))
			else:
				MODULES.draw_part(self, part, part_position, part_scale, 0.28)
		else:
			if not batch_hull or part.type not in MODULES.TILED_HULL_TYPES:
				MODULES.draw_builder_part(self, armour_layout[layout_index], part_position, part_scale, view, 1.0, glass, panel_seed, panel_style)
			else:
				MODULES.draw_decals(self, part, part_position, part_scale)
			if armour_borders.has(layout_index):
				MODULES.draw_armour_border(self, armour_borders[layout_index], center, spacing)
		if chosen:
			draw_rect(piece_rect, Color(0.47, 0.84, 1.0, 0.95), false, 2.0)
	if interior_view:
		for i in range(parts.size()):
			var part: Dictionary = parts[i]
			if MODULES.is_interior(part):
				if valid_preview and i in preview_plan.replaced:
					continue
				var fills_cell: bool = part.type in MODULES.COMMAND_TYPES or part.type in MODULES.CARGO_HOLD_TYPES or part.type == "crew_quarters"
				var interior_scale := part_scale if fills_cell else part_scale * 0.83
				var cell := Vector2i(int(part.x), int(part.y))
				var part_position := center + Vector2(cell) * spacing
				var mount_offset := Vector2.ONE * MIRROR_X * 0.5 * spacing
				MODULES.draw_part(self, part, part_position + mount_offset * (0.0 if fills_cell else 0.17), interior_scale)
				if MODULES.POWER_ADJACENCY_BONUS.has(part.type) and power_bonus_by_cell.has(cell):
					var half_size := Vector2.ONE * spacing * STEP * 0.44
					draw_rect(Rect2(part_position + mount_offset - half_size, half_size * 2.0), Color("8ce1c4"), false, 1.5)
	else:
		if spacing >= MIN_EDGE_BAND_SPACING and not moving_selection and (not valid_preview or preview_plan.replaced.is_empty()):
			if not layout_cache.has("edge_bands"):
				layout_cache.edge_bands = HULL_EDGES.hull_edge_bands(parts)
			_draw_edge_bands(layout_cache.edge_bands, center, spacing)
		for index in range(armour_layout.size()):
			var panel: Dictionary = armour_layout[index]
			if not MODULES.is_armour_overlay(panel):
				continue
			var footprint := MODULES.footprint(panel)
			var position_on_grid := center + Vector2(footprint.position) * spacing
			var alpha := 0.62 if index >= placed_count else 1.0
			MODULES.draw_part(self, panel, position_on_grid, part_scale, alpha)
			MODULES.draw_armour_border(self, armour_borders.get(index, []), center, spacing, alpha)
			if not valid_preview and selected_parts.has(parts[index]):
				draw_rect(Rect2(position_on_grid - Vector2.ONE * spacing * 0.5, Vector2(footprint.size) * spacing), Color(0.47, 0.84, 1.0, 0.95), false, 2.0)
		for detail in parts:
			if not MODULES.is_decoration(detail):
				continue
			if valid_preview and parts.find(detail) in preview_plan.replaced:
				continue
			var cell := Vector2(detail.x, detail.y)
			if moving_selection and _decoration_moves_with_selection(detail):
				cell += Vector2(move_delta)
			var brightness := MODULES.navigation_light_brightness(Time.get_ticks_msec() / 1000.0) if detail.type == "navigation_lights" else 1.0
			MODULES.draw_part(self, detail, center + cell * spacing, part_scale, 1.0, Color.WHITE, brightness)
	if marquee_active or erase_area_active:
		var start := erase_area_start if erase_area_active else marquee_start
		var end := erase_area_end if erase_area_active else marquee_end
		var low := Vector2(mini(start.x, end.x), mini(start.y, end.y))
		var high := Vector2(maxi(start.x, end.x), maxi(start.y, end.y))
		var rect := Rect2(center + (low - Vector2.ONE * 0.5) * spacing, (high - low + Vector2.ONE) * spacing)
		draw_rect(rect, Color(1.0, 0.35, 0.29, 0.16) if erase_area_active else Color(0.25, 0.7, 1.0, 0.16))
		draw_rect(rect, Color(1.0, 0.45, 0.38, 0.95) if erase_area_active else Color(0.45, 0.85, 1.0, 0.95), false, 2.0)
	# Corner brackets remain visible around components placed on the center cell.
	var corner := spacing * STEP * 0.5
	var arm := maxf(5.0, spacing * STEP * 0.20)
	for x_sign in [-1.0, 1.0]:
		for y_sign in [-1.0, 1.0]:
			var p := origin + Vector2(x_sign * corner, y_sign * corner)
			draw_line(p, p + Vector2(-x_sign * arm, 0), Color("76ecff"), 2.5, true)
			draw_line(p, p + Vector2(0, -y_sign * arm), Color("76ecff"), 2.5, true)
	var clearance: Array = [] if interior_view else layout_cache.clearance
	for issue in clearance:
		var part: Dictionary = issue.part
		var part_center := center + Vector2(part.x, part.y) * spacing
		draw_rect(Rect2(part_center - Vector2.ONE * spacing * 0.48, Vector2.ONE * spacing * 0.96), Color(1.0, 0.35, 0.29, 0.95), false, 2.0)
		var blocked_center := center + Vector2(issue.blocked_at) * spacing
		draw_line(part_center, blocked_center, Color(1.0, 0.35, 0.29, 0.7), 2.0, true)
	for turret in mounted_turrets:
		MODULES.draw_mounted_turret(self, turret.type, turret.position, part_scale, 0.28 if interior_view else 1.0)
	if decal_mode and decal_shape_start.is_finite() and decal_shape_end.is_finite():
		var pixel_scale := spacing / DECALS.SIDE
		if decal_tool == DecalTool.CIRCLE:
			_draw_decal_circle_preview(pixel_scale)
		else:
			var shape := _decal_shape_path()
			var width := maxf(1.0, decal_size.value * pixel_scale)
			_draw_decal_shape_preview(shape, width)
			if symmetry_enabled:
				for index in shape.size():
					shape[index] = _mirror_pointer(shape[index])
				_draw_decal_shape_preview(shape, width)
	elif decal_mode and show_cursor:
		var erase_decal := decal_tool == DecalTool.ERASER or (decal_stroke != null and decal_stroke_erases)
		var targeted := decal_tool in [DecalTool.FILL, DecalTool.PICKER, DecalTool.CIRCLE] and not erase_decal
		var radius := 5.0 if targeted else maxf(2.0, decal_size.value * spacing / (2.0 * DECALS.SIDE))
		var colour := Color.WHITE if erase_decal else decal_colour.color
		_draw_decal_cursor(cursor_position, radius, colour)
		if symmetry_enabled and decal_tool != DecalTool.PICKER:
			_draw_decal_cursor(_mirror_pointer(cursor_position), radius, colour)
	if triangle_paint_drag:
		var bounds := _triangle_paint_bounds()
		var top_left := center - Vector2.ONE * spacing * 0.5
		_draw_triangle_brush(Rect2(top_left + Vector2(bounds.position) * spacing, Vector2(bounds.size) * spacing), triangle_paint_corner)
		if symmetry_enabled:
			var mirror := _mirrored_triangle_bounds(bounds)
			_draw_triangle_brush(Rect2(top_left + Vector2(mirror.position) * spacing, Vector2(mirror.size) * spacing), triangle_paint_corner ^ 1)
	elif paint_mode and show_cursor:
		var paint_index := _paint_index_at(cursor_cell, cursor_position)
		if paint_index >= 0 and MODULES.can_paint(parts[paint_index].type):
			var paint_position := center + (Vector2(cursor_cell) - Vector2.ONE * 0.5) * spacing
			var brush := Rect2(paint_position, Vector2.ONE * spacing)
			if not triangle_paint_button.button_pressed:
				draw_rect(brush, paint_picker.color, false, 3.0)
			elif MODULES.can_triangle_paint(parts[paint_index]):
				_draw_triangle_brush(brush, triangle_paint_corner)
				if symmetry_enabled:
					var mirrored_cell := Vector2i(MIRROR_X - cursor_cell.x, cursor_cell.y)
					var other := _paint_index_at(mirrored_cell, _mirror_pointer(cursor_position))
					if other >= 0 and MODULES.can_triangle_paint(parts[other]):
						brush.position.x += (mirrored_cell.x - cursor_cell.x) * spacing
						_draw_triangle_brush(brush, triangle_paint_corner ^ 1)
	if not preview_plan.is_empty():
		var color := Color("76ecff") if valid_preview else Color("ff8d83")
		var preview_index := placed_count
		for piece: Dictionary in preview_plan.pieces:
			var position_on_grid := center + Vector2(piece.x, piece.y) * spacing
			if (stretching or engine_hover or shaped_hover) and (not valid_preview or not MODULES.is_armour_overlay(piece)):
				MODULES.draw_builder_part(self, piece, position_on_grid, part_scale, view, 0.62, glass if valid_preview else {}, panel_seed, panel_style)
				if valid_preview and armour_borders.has(preview_index):
					MODULES.draw_armour_border(self, armour_borders[preview_index], center, spacing, 0.62)
			if not valid_preview or (piece.type not in MODULES.WINDOW_TYPES and piece.type != MODULES.CIRCLE_HULL):
				for shape in MODULES.material_polygons(piece, position_on_grid, spacing):
					shape.append(shape[0])
					draw_polyline(shape, color, 1.5, true)
			preview_index += 1
	elif show_cursor and _decoration_tool():
		var plan := _decoration_plan(cursor_cell)
		if plan.error == "":
			for detail in plan.details:
				MODULES.draw_part(self, detail, center + Vector2(detail.x, detail.y) * spacing, part_scale, 0.7)
		else:
			var size := MODULES.footprint(_new_piece(selected_type, cursor_cell, "decoration")).size
			var top_left := center + (Vector2(cursor_cell) - Vector2.ONE * 0.5) * spacing
			draw_rect(Rect2(top_left, Vector2(size) * spacing), Color("ff8d83"), false, 1.5)
	elif show_cursor and not paint_mode and not select_mode and not decal_mode:
		var anchor := cursor_cell
		var anchor_position := center + Vector2(anchor) * spacing
		var piece := _new_piece(selected_type, anchor, "interior" if interior_view else "exterior")
		if interior_view:
			var anchors: Array[Vector2i] = [anchor]
			var available := _interior_placement_error(anchors, selected_type) == ""
			var footprint := Rect2(anchor_position - Vector2.ONE * spacing * 0.5, Vector2(MODULES.footprint(piece).size) * spacing)
			if available:
				MODULES.draw_part(self, piece, anchor_position, part_scale, 0.55)
			draw_rect(footprint, Color("76ecff") if available else Color("ff8d83"), false, 1.5)
		elif selected_type in MODULES.TURRETS:
			var index := _index_at(anchor)
			if index >= 0 and parts[index].type in MODULES.TURRET_BASE_TYPES and not parts[index].has("turret"):
				var mount := Vector2(MODULES.footprint(parts[index]).position) + Vector2.ONE * MIRROR_X * 0.5
				MODULES.draw_mounted_turret(self, selected_type, center + mount * spacing, part_scale, 0.55)
		elif _index_at(anchor) < 0:
			MODULES.draw_builder_part(self, piece, anchor_position, part_scale, view, 0.4, {}, panel_seed, panel_style)
			if symmetry_enabled:
				var reflected := _mirrored_part(piece)
				var mirror := MODULES.footprint(reflected).position
				if mirror != anchor and _index_at(mirror) < 0:
					MODULES.draw_builder_part(self, reflected, center + Vector2(mirror) * spacing, part_scale, view, 0.4, {}, panel_seed, panel_style)
	var hovered_part := -1
	if show_cursor and not stretching and not paint_mode and not decal_mode:
		var layer := "decoration" if _decoration_tool() else (MODULES.ARMOUR_LAYER if _armour_selected() else "")
		hovered_part = _index_at(cursor_cell, layer, cursor_position)
		if hovered_part >= 0 and MODULES.can_stretch(parts[hovered_part].type) and MODULES.footprint(parts[hovered_part]).get_area() > 1:
			var hovered_center := center + Vector2(cursor_cell) * spacing
			draw_rect(Rect2(hovered_center - Vector2.ONE * spacing * 0.5, Vector2.ONE * spacing), Color(0.46, 0.85, 1.0, 0.85), false, 1.5)
	var current_status := status
	if stretching:
		current_status = "%d × %d slots" % [preview_plan.size.x, preview_plan.size.y]
		if not valid_preview:
			current_status += "  ·  " + str(preview_plan.error)
	elif (armour_hover or engine_hover) and not valid_preview:
		current_status = str(preview_plan.error)
	_draw_chrome(hovered_part, current_status)

func _draw_triangle_brush(rect: Rect2, corner: int) -> void:
	var shape := MODULES.triangle_brush_polygon(rect, corner)
	draw_colored_polygon(shape, Color(paint_picker.color, 0.35))
	shape.append(shape[0])
	draw_polyline(shape, paint_picker.color, 2.0, true)

func _draw_decal_circle_preview(pixel_scale: float) -> void:
	var start := _decal_pixel(decal_shape_start)
	var pixel_radii := DECALS.circle_radii(start, _decal_pixel(decal_shape_end), int(decal_size.value))
	var radii := pixel_radii * pixel_scale
	var center := decal_shape_start + (DECALS.circle_anchor(start, pixel_radii.x) - start) * pixel_scale
	if radii.x <= radii.y:
		_draw_decal_cursor(center, 5.0, decal_colour.color)
		return
	var colour := Color(decal_colour.color, 0.55)
	var segments := clampi(ceili(TAU * radii.x / 4.0), 24, 512)
	var radius := (radii.x + radii.y) * 0.5
	var width := radii.x - radii.y
	draw_arc(center, radius, 0.0, TAU, segments, colour, maxf(1.0, width), true)
	if symmetry_enabled:
		draw_arc(_mirror_pointer(center), radius, 0.0, TAU, segments, colour, maxf(1.0, width), true)

func _draw_decal_shape_preview(shape: PackedVector2Array, width: float) -> void:
	var colour := Color(decal_colour.color, 0.55)
	if shape.size() == 2:
		if shape[0] != shape[1]:
			draw_line(shape[0], shape[1], colour, width, true)
		_draw_decal_cursor(shape[0], maxf(2.0, width * 0.5), decal_colour.color)
		if shape[0] != shape[1]:
			_draw_decal_cursor(shape[1], maxf(2.0, width * 0.5), decal_colour.color)
	elif shape[0] != shape[2]:
		draw_polyline(shape, colour, width, true)
	else:
		_draw_decal_cursor(shape[0], maxf(2.0, width * 0.5), decal_colour.color)

func _draw_decal_cursor(position: Vector2, radius: float, colour: Color) -> void:
	if _grid_viewport().has_point(position):
		draw_arc(position, radius, 0.0, TAU, 24, Color("08111e"), 3.0, true)
		draw_arc(position, radius, 0.0, TAU, 24, colour, 1.5, true)

func _draw_chrome(hovered_part: int, current_status: String) -> void:
	# Mask canvas commands outside the blueprint frame without blocking mouse input.
	var view := _grid_viewport()
	draw_rect(Rect2(0, 0, size.x, view.position.y), UI_BACKGROUND)
	draw_rect(Rect2(0, view.end.y, size.x, maxf(0.0, size.y - view.end.y)), UI_BACKGROUND)
	draw_rect(Rect2(0, view.position.y, view.position.x, view.size.y), UI_BACKGROUND)
	draw_rect(Rect2(view.end.x, view.position.y, maxf(0.0, size.x - view.end.x), view.size.y), UI_BACKGROUND)
	draw_rect(view, MENU_STYLE.EDGE, false, 1.0)
	var mode := "Decals" if decal_mode else ("Paint" if paint_mode else ("Select" if select_mode else "Build"))
	_set_caption(mode_caption, "%s  /  %s  ·  %s" % ["Interior" if interior_view else "Exterior", mode, saved_design_name if not saved_design_name.is_empty() else "Untitled design"])
	if interior_view and hovered_part >= 0:
		var kind: String = parts[hovered_part].type
		if MODULES.POWER_ADJACENCY_BONUS.has(kind):
			var bonus: float = layout_cache.totals.power_bonus_by_cell.get(cursor_cell, 0.0)
			current_status = "%+d power" % int(float(MODULES.TYPES[kind].power) + bonus)
			current_status += "  ·  +%d from adjacency" % int(bonus) if bonus > 0.0 else "  ·  Match an edge for a bonus"
	var controls := "Place %s  ·  Resize %s  ·  Erase %s  ·  Rotate %s  ·  Flip %s" % [BINDINGS.label("builder_place"), BINDINGS.label("builder_resize"), BINDINGS.label("builder_erase"), BINDINGS.label("builder_rotate"), BINDINGS.label("builder_flip")]
	if decal_mode:
		controls = "Use tool %s  ·  Erase decals %s  ·  Undo %s" % [BINDINGS.label("builder_place"), BINDINGS.label("builder_erase"), BINDINGS.label("builder_undo")]
	elif paint_mode:
		controls = "Paint %s  ·  Undo %s" % [BINDINGS.label("builder_place"), BINDINGS.label("builder_undo")]
		if triangle_paint_button.button_pressed:
			controls += "  ·  Rotate triangle %s" % BINDINGS.label("builder_rotate")
	elif select_mode:
		controls = "Drag to select or move  ·  Undo %s" % BINDINGS.label("builder_undo")
	_set_caption(status_label, current_status)
	_set_caption(shortcut_label, controls)

func _set_caption(label: Label, caption: String) -> void:
	if label.text != caption:
		label.text = caption
		label.tooltip_text = caption
