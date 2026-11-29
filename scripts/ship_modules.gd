extends RefCounted

const HD_LIGHT_CRUISER := "preset_light_cruiser_hd"
const LIGHT_GUNSHIP := "preset_light_gunship"
const CARGO_SHIP := "preset_cargo_ship"
const SMALL_FIGHTER := "preset_small_fighter"
const CRUISER_MACHINE_LASER := "cruiser_machine_laser"
const HD_CRUISER_HULL := preload("res://ship-sprites/starters/light-cruiser-hd-hull.png")
# Mount positions use source image pixels. Each atlas row holds that mount's
# barrels and housing, with its rotation pivot shared by all three layers.
const CRUISER_TURRET_LAYOUTS := {
	HD_LIGHT_CRUISER: {
		"mounts": [Vector2(89.5, 185), Vector2(246.5, 185), Vector2(70.5, 358), Vector2(265.5, 358), Vector2(167.5, 497)],
		"atlas": preload("res://ship-sprites/starters/light-cruiser-hd-turrets.png"),
		"stride": 96.0,
		"pivot": Vector2(38.5, 65),
		"barrels": [Rect2(23, 1, 15, 39), Rect2(39, 1, 16, 39)],
		"housing": Rect2(1, 40, 75, 55),
		"muzzles": [Vector2(-8.5, -57), Vector2(8, -57)],
		"filter": CanvasItem.TEXTURE_FILTER_LINEAR,
	},
}

const PRESET_TEXTURES := {
	"preset_scout": preload("res://ship-sprites/heritage/scout.png"),
	HD_LIGHT_CRUISER: preload("res://ship-sprites/starters/light-cruiser-hd.png"),
	"pixel_custom": preload("res://ship-sprites/starters/armoured-starter.png"),
	"preset_armoured_starter": preload("res://ship-sprites/starters/armoured-starter.png"),
	LIGHT_GUNSHIP: preload("res://ship-sprites/starters/light-gunship.png"),
	CARGO_SHIP: preload("res://ship-sprites/starters/cargo-ship.png"),
	SMALL_FIGHTER: preload("res://ship-sprites/starters/small-fighter.png"),
}
const SHIP_PIXELS_PER_CELL := 8.0
const WORLD_UNITS_PER_METER := 11.25
const PRESET_LENGTHS_METERS := {
	"preset_scout": 25.0,
	"preset_armoured_starter": 13.0,
	HD_LIGHT_CRUISER: 70.0,
	LIGHT_GUNSHIP: 42.0,
	CARGO_SHIP: 60.0,
	SMALL_FIGHTER: 16.0,
}
const MIN_SHIP_LENGTH_METERS := 1.0
const MAX_SHIP_LENGTH_METERS := 10000.0
# The center bell on the Cargo Ship is the reference for standard Main Engine exhaust.
const CARGO_MAIN_ENGINE := {"pixel": Vector2(288, 1121), "plume": Vector2(6.25, 2.6), "mouth_width": 123.0}
const PRESET_ENGINE_LAYOUTS := {
	LIGHT_GUNSHIP: [
		{"pixel": Vector2(124, 1018), "plume": Vector2(2.25, 1.5)},
		{"pixel": Vector2(213, 1029), "plume": Vector2(3.0, 2.1)},
		{"pixel": Vector2(302, 1018), "plume": Vector2(2.25, 1.5)},
	],
	CARGO_SHIP: [
		{"pixel": Vector2(166, 1101), "plume": Vector2(3.4, 1.7)},
		CARGO_MAIN_ENGINE,
		{"pixel": Vector2(408, 1101), "plume": Vector2(3.4, 1.7)},
	],
	SMALL_FIGHTER: [
		{"pixel": Vector2(161, 783), "plume": Vector2(4.6, 2.8)},
		{"pixel": Vector2(397, 783), "plume": Vector2(4.6, 2.8)},
	],
}

static func preset_design(kind: String) -> Array:
	if PRESET_LENGTHS_METERS.has(kind):
		var half_size := Vector2(_default_size({"type": kind})) * 0.5
		return [{"type":kind, "x":-floori(half_size.x), "y":-floori(half_size.y), "rotation":0}]
	return []

const CARGO_TEXTURES := {
	"retro_cargo": preload("res://component-art/retro-kit/retro_cargo.png"),
	"cargo_interior": preload("res://component-art/cargo-interior.svg"),
	"cargo_exterior": preload("res://component-art/cargo-exterior.svg"),

}
const HULL_TEXTURES := {
	"retro_plain": preload("res://component-art/retro-kit/retro_plain.png"),
	"retro_wedge": preload("res://component-art/retro-kit/retro_plain.png"),
	"retro_nose": preload("res://component-art/retro-kit/retro_nose.png"),
	"retro_spine": preload("res://component-art/retro-kit/retro_spine.png"),
	"retro_stern": preload("res://component-art/retro-kit/retro_stern.png"),
	"retro_wing_left": preload("res://component-art/retro-kit/retro_wing_left.png"),
	"retro_wing_right": preload("res://component-art/retro-kit/retro_wing_right.png"),
	"retro_pod_left": preload("res://component-art/retro-kit/retro_pod_left.png"),
	"retro_pod_right": preload("res://component-art/retro-kit/retro_pod_right.png"),

}
const SYSTEM_TEXTURES := {

	"reactor": preload("res://component-art/power-cell.png"),
	"shield": preload("res://component-art/shield-generator.png"),
	"command_deck": preload("res://component-art/command-deck.png"),
	"command_station": preload("res://component-art/command-station.png"),
	"crew_quarters": preload("res://component-art/crew-quarters.svg"),
}
const DECORATION_TEXTURES := {
	"retro_bridge": preload("res://component-art/retro-kit/retro_bridge.png"),
	"retro_antenna": preload("res://component-art/retro-kit/retro_antenna.png"),
	"rivet": preload("res://component-art/rivet.svg"),
	"vent": preload("res://component-art/vent.svg"),
	"bow_fairing": preload("res://component-art/bow-fairing.svg"),
	"comms_relay": preload("res://component-art/comms-relay.svg"),
	"scaffold": preload("res://component-art/scaffold.svg"),
	"lattice_strut": preload("res://component-art/lattice-strut.svg"),
}
const SURFACE_DECORATIONS := ["rivet", "vent", "bow_fairing", "comms_relay", "scaffold", "lattice_strut"]
const RETRO_WEDGE_ICON := preload("res://component-art/retro-kit/retro_wedge_icon.png")
const WINDOW_TYPES := ["window", "window_wedge"]
const LIGHT_TYPES := ["light_block", "light_wedge"]
const DEFAULT_LIGHT_COLOUR := "71dcff"
static var light_halo: GradientTexture2D
static var cargo_bay_texture: CanvasTexture
const WINDOW_GLASS := preload("res://component-art/window-glass.png")
const WINDOW_ICONS := {
	"window": preload("res://component-art/window-square-icon.png"),
	"window_wedge": preload("res://component-art/window-angle-icon.png"),
}
const EDGE_DECORATIONS := []
const ARMOUR_PANEL_SIZE := Vector2i(3, 4)
const MINING_TURRET_TEXTURE := preload("res://component-art/mining-turret-sprite.png")
const MINING_TURRET_MUZZLE_OFFSET := CELL * 20.0 / 32.0
const RETRO_TURRET_BASE_TEXTURE := preload("res://component-art/retro-kit/retro_turret_base.png")
const RETRO_MACHINE_GUN_TEXTURE := preload("res://component-art/retro-kit/retro_machine_gun.png")
const TURRET_BASE_TYPES := ["turret_base", "retro_turret_base"]
const MACHINE_GUN_TEXTURE := preload("res://component-art/laser-turret-32x32.png")
# Muzzle tips in pixels relative to the centre of the 32×32 sprite.
const LONG_MACHINE_GUN_TEXTURE := preload("res://component-art/long-machine-gun.png")
const MACHINE_GUN_MUZZLES := [Vector2(-4.5, -15.0), Vector2(4.5, -15.0)]
const ROCKET_MUZZLE_OFFSET := 20.0
const RAILGUN_MUZZLE_OFFSET := 28.0

const ENGINE_SOURCE := preload("res://engine-art/engine-simple-ridges.png")
# The source has a large transparent canvas; this region contains the selected engine.
const ENGINE_SOURCE_RECT := Rect2i(312, 38, 1029, 569)
const ENGINE_PIXEL_SIZE := Vector2i(34, 19)
const RETRO_ENGINE_TEXTURE := preload("res://component-art/retro-kit/retro_engine.png")
const MAIN_ENGINE_TYPES := ["retro_engine", "engine"]
const ENGINE_NOZZLE_OFFSETS := {
	"retro_engine": 0.45,
	"engine": -0.47 + 0.94 * 19.0 / 34.0,
	"thruster": 0.40,
}
static var pixel_starter_textures := {}
static var engine_texture: ImageTexture = null
static var navigation_lights_dim_texture: ImageTexture = null
static var cruiser_turret_textures := {}

const CELL := 36.0
const HULL_SUBDIVISIONS := 4
const FINE_CELL := CELL / HULL_SUBDIVISIONS
const FINE_CELL_METERS := 0.5
const FINE_OFFSET := (CELL - FINE_CELL) * 0.5
const BASE_TURN_SPEED := 3.1
const GRID_HALF_WIDTH := 21 # Legacy coarse-grid coordinate range.
const GRID_HALF_HEIGHT := 22
const BLUEPRINT_MAX_METERS := 1500
const BLUEPRINT_CELLS := int(BLUEPRINT_MAX_METERS / FINE_CELL_METERS)
const MAX_COMPONENTS := 400
const COMMAND_DECK_WIDTH := 3
const POWER_ADJACENCY_BONUS := {"reactor": 5.0, "shield": 2.0}
const SHIELD_STACK_FACTOR := 0.6
const ARMOUR_MASS := 12.0
const ARMOUR_HEALTH := 65.0
const ARMOUR_LAYER := "armour"
const CIRCLE_HULL := "hull_circle_blocks"
const LEGACY_CIRCLE_HULL := "hull_circle"
# Parts offered by the builder. Retired parts remain in TYPES for existing ships.
const ORDER := [
	"retro_plain", "retro_wedge", "window", "window_wedge",
	"light_block", "light_wedge",
	"rivet", "vent", "bow_fairing", "comms_relay", "scaffold", "lattice_strut",
	"engine",
	"turret_base", "laser", "machine_gun", "retro_machine_gun", "long_machine_gun", "missile", "railgun", "miner",
	"command_deck", "command_station", "reactor", "shield", "crew_quarters", "cargo_interior", "cargo_exterior",
]
const TYPES := {
	"preset_scout": {"name":"Heritage Scout", "category":"PRESET SHIPS", "mass":90.0, "health":220.0, "power":20.0, "thrust":180.0},
	HD_LIGHT_CRUISER: {"name":"HD Light Cruiser", "category":"PRESET SHIPS", "mass":110.0, "health":240.0, "power":25.0, "thrust":220.0, "weapon":20.0},
	"pixel_custom": {"name":"Pixel ship", "category":"PRESET SHIPS", "mass":45.0, "health":110.0, "power":15.0, "thrust":90.0},
	"preset_armoured_starter": {"name":"Armoured Starter", "category":"PRESET SHIPS", "mass":45.0, "health":110.0, "power":15.0, "thrust":90.0},
	LIGHT_GUNSHIP: {"name":"Light Gunship", "category":"PRESET SHIPS", "mass":75.0, "health":185.0, "power":22.0, "thrust":165.0},
	CARGO_SHIP: {"name":"Cargo Ship", "category":"PRESET SHIPS", "mass":120.0, "health":200.0, "power":20.0, "thrust":155.0, "cargo":600.0},
	SMALL_FIGHTER: {"name":"Small Fighter", "category":"PRESET SHIPS", "mass":40.0, "health":95.0, "power":16.0, "thrust":110.0},
	"retro_turret_base": {"name":"Heritage turret mount", "category":"HULL & STRUCTURE", "mass":4.0, "health":20.0},
	"retro_machine_gun": {"name":"Heritage machine gun", "category":"WEAPONS & MINING", "mass":5.0, "health":12.0, "power":-5.0, "weapon":14.0, "turret_turn_speed":3.2},
	"retro_nose": {"name":"Heritage nose", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_plain": {"name":"Hull", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	CIRCLE_HULL: {"name":"Circle hull", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	LEGACY_CIRCLE_HULL: {"name":"Smooth circle hull", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_wedge": {"name":"Right-angle hull", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"window": {"name":"Window", "category":"HULL & STRUCTURE", "mass":6.0, "health":16.0},
	"window_wedge": {"name":"Right-angle window", "category":"HULL & STRUCTURE", "mass":6.0, "health":16.0},
	"light_block": {"name":"Square light", "category":"LIGHTS", "mass":6.0, "health":16.0},
	"light_wedge": {"name":"Right-angle light", "category":"LIGHTS", "mass":6.0, "health":16.0},
	"retro_spine": {"name":"Heritage central hull", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_stern": {"name":"Heritage stern", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_wing_left": {"name":"Heritage left wing", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_wing_right": {"name":"Heritage right wing", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_pod_left": {"name":"Heritage left pod", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_pod_right": {"name":"Heritage right pod", "category":"HULL & STRUCTURE", "mass":8.0, "health":28.0},
	"retro_bridge": {"name":"Heritage bridge", "category":"DETAILS", "mass":10.0, "health":25.0},
	"retro_cargo": {"name":"Heritage cargo module", "category":"SYSTEMS & CARGO", "mass":8.0, "health":16.0, "cargo":200.0},
	"cargo_interior": {"name":"Interior cargo hold", "category":"SYSTEMS & CARGO", "mass":8.0, "health":16.0, "cargo":120.0},
	"cargo_exterior": {"name":"Exterior cargo hold", "category":"SYSTEMS & CARGO", "mass":12.0, "health":22.0, "cargo":240.0},
	"crew_quarters": {"name":"Crew quarters", "category":"SYSTEMS & CARGO", "mass":8.0, "health":16.0, "berths":4},
	"retro_engine": {"name":"Heritage engine nozzle", "category":"PROPULSION", "mass":10.0, "health":18.0, "power":-12.0, "thrust":75.0},
	"retro_antenna": {"name":"Heritage antenna", "category":"DETAILS"},
	"rivet": {"name":"Rivet", "category":"DECORATIONS"},
	"vent": {"name":"Machined vent", "category":"DECORATIONS"},
	"bow_fairing": {"name":"Bow fairing", "category":"DECORATIONS"},
	"comms_relay": {"name":"Communications relay", "category":"DECORATIONS"},
	"scaffold": {"name":"Scaffolding", "category":"DECORATIONS"},
	"lattice_strut": {"name":"Lattice strut", "category":"DECORATIONS"},

	"connector": {"name":"Connector", "category":"HULL & STRUCTURE", "mass":2.0, "health":8.0},
	"turret_base": {"name":"Turret base", "category":"WEAPONS & MINING", "mass":4.0, "health":20.0},
	"engine": {"name":"Main engine", "category":"PROPULSION", "mass":10.0, "health":18.0, "power":-12.0, "thrust":225.0},
	"thruster": {"name":"Small thruster", "category":"PROPULSION", "mass":4.0, "health":10.0, "power":-5.0, "thrust":52.0, "turn":14.0},
	"laser": {"name":"Laser cannon", "category":"WEAPONS & MINING", "mass":5.0, "health":12.0, "power":-7.0, "weapon":18.0, "turret_turn_speed":2.2},
	"long_machine_gun": {"name":"Long machine gun", "category":"WEAPONS & MINING", "mass":5.0, "health":12.0, "power":-5.0, "weapon":14.0, "turret_turn_speed":3.2},
	"machine_gun": {"name":"Machine gun", "category":"WEAPONS & MINING", "mass":5.0, "health":12.0, "power":-5.0, "weapon":14.0, "turret_turn_speed":3.2},
	"missile": {"name":"Rocket launcher", "category":"WEAPONS & MINING", "mass":9.0, "health":16.0, "power":-8.0, "weapon":28.0, "turret_turn_speed":1.5},
	"railgun": {"name":"Railgun", "category":"WEAPONS & MINING", "mass":11.0, "health":18.0, "power":-11.0, "weapon":52.0, "turret_turn_speed":1.7},
	"shield": {"name":"Shield generator", "category":"SYSTEMS & CARGO", "mass":8.0, "health":18.0, "power":-12.0, "shield":60.0},
	"reactor": {"name":"Power cell", "category":"SYSTEMS & CARGO", "mass":12.0, "health":20.0, "power":45.0},
	"command_deck": {"name":"Command deck", "category":"SYSTEMS & CARGO", "mass":10.0, "health":25.0},
	"command_station": {"name":"Command station", "category":"SYSTEMS & CARGO", "mass":4.0, "health":10.0},
	"miner": {"name":"Mining laser", "category":"WEAPONS & MINING", "mass":5.0, "health":12.0, "power":-6.0, "mining":4.0, "turret_turn_speed":1.8},
}

static func default_design() -> Array:
	return preset_design("preset_armoured_starter")

const TURRETS := ["laser", "machine_gun", "retro_machine_gun", "long_machine_gun", "missile", "railgun", "miner"]
const COMMAND_TYPES := ["command_deck", "command_station", "retro_bridge"]
const INTERIOR_ONLY_TYPES := ["reactor", "shield", "command_deck", "command_station", "crew_quarters", "cargo_interior"]
const CARGO_HOLD_TYPES := ["retro_cargo", "cargo_interior", "cargo_exterior"]
const BASE_CARGO := 20.0
const CABIN_CREW_CAPACITY := 3
const CREW_SYSTEM_TYPES := ["reactor", "shield"]
# Advisory first-pass balance, expressed in full-size hull cells and staffed systems.
const HULL_UNITS_PER_CREW := 24.0
const SYSTEMS_PER_CREW := 4.0
const HULL_BASE_COLOR := Color("8b979c")
const ARMOUR_FACE_COLOR := Color("9daab4")

static func is_interior(part: Dictionary) -> bool:
	return part.get("layer", "exterior") == "interior"

static func is_decoration(part: Dictionary) -> bool:
	return part.get("layer", "exterior") == "decoration"

static func is_exterior_structure(part: Dictionary) -> bool:
	return part.get("layer", "exterior") == "exterior"

static func is_armour_overlay(part: Dictionary) -> bool:
	return part.get("layer", "exterior") == ARMOUR_LAYER

static func decoration_mount(part: Dictionary) -> Vector2i:
	var cell := Vector2i(int(part.x), int(part.y))
	if part.type in EDGE_DECORATIONS:
		var inward: Vector2i = [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT][int(part.rotation)]
		return cell + inward
	return cell

static func decoration_mount_error(part: Dictionary, support: Dictionary, slot_has_hull: bool) -> String:
	if part.type == "retro_antenna":
		return ""
	if part.type == "retro_bridge":
		return "" if slot_has_hull else "The bridge needs an exterior block beneath it."
	if part.type == "armour_panel":
		return "" if supports_interior(support.get("type", "")) else "The armour panel needs flat hull beneath every slot."
	if part.type not in EDGE_DECORATIONS:
		var kind: String = support.get("type", "")
		var supported := has_interior_floor(support, decoration_mount(part)) if kind == LEGACY_CIRCLE_HULL else supports_interior(kind)
		return "" if supported else "Place this detail on a flat hull or armour block."
	if slot_has_hull:
		return "Side details need a free slot beside the hull."
	var kind: String = support.get("type", "")
	if supports_interior(kind) or is_full_wedge(kind) or kind == "wedge_half":
		var mount := decoration_mount(part)
		var direction := Vector2i(int(part.x), int(part.y)) - mount
		var edge := _edge_interval(support, mount, direction, true)
		if edge.x <= 0.5 and edge.y >= 0.5 and edge.y > edge.x:
			return ""
	return "Place this detail beside a solid hull edge."

static func can_place_on_layer(kind: String, interior: bool) -> bool:
	if interior:
		return kind in INTERIOR_ONLY_TYPES or kind == "retro_cargo"
	return kind not in INTERIOR_ONLY_TYPES

static func is_circle_hull(kind: String) -> bool:
	return kind in [CIRCLE_HULL, LEGACY_CIRCLE_HULL]

static func is_square_hull(kind: String) -> bool:
	return not is_full_wedge(kind) and HULL_TEXTURES.has(kind)

static func supports_interior(kind: String) -> bool:
	return kind in ["armor", "window", "light_block"] or is_circle_hull(kind) or is_square_hull(kind)

static func has_interior_floor(part: Dictionary, cell: Vector2i) -> bool:
	var kind: String = part.get("type", "")
	if kind.is_empty() or not occupies(part, cell):
		return false
	if kind == LEGACY_CIRCLE_HULL:
		return _circle_covers_cell(footprint(part), cell)
	if kind not in ["window_wedge", "light_wedge"]:
		return supports_interior(kind)
	var area := footprint(part)
	var distance := _wedge_cell_distance(_wedge_corner(part), area, cell)
	# A module can sit below the broad end of a triangular window or light, but not across its diagonal.
	return (distance.x + 1) * area.size.y + (distance.y + 1) * area.size.x <= area.get_area()

static func is_armour(kind: String) -> bool:
	return kind in ["armor", "armor_wedge"]

static func is_full_wedge(kind: String) -> bool:
	return kind in ["wedge", "armor_wedge", "retro_wedge", "window_wedge", "light_wedge"]

static func can_paint(kind: String) -> bool:
	return DECORATION_TEXTURES.has(kind) or HULL_TEXTURES.has(kind) or is_armour(kind) or kind in ["wedge_half", "triangle", "wing", CIRCLE_HULL, LEGACY_CIRCLE_HULL]

const DECAL_PIXELS := preload("res://scripts/ship_decal_pixels.gd")

static func can_decal(part: Dictionary) -> bool:
	# Heritage textured parts and presets have baked silhouettes, not paintable modular faces.
	return part.get("fine_grid", false) and (part.type in TILED_HULL_TYPES or is_armour(part.type) or part.type == "wedge_half") and (is_exterior_structure(part) or is_armour_overlay(part))

static func decal_tile_key(offset: Vector2i) -> String:
	return _block_key(offset)

static func decal_outline(part: Dictionary, center: Vector2, cell_size: float) -> PackedVector2Array:
	if is_full_wedge(part.type) or part.type in ["wedge_half", LEGACY_CIRCLE_HULL]:
		return hull_polygon(part, center, cell_size)
	return PackedVector2Array()

static func draw_decals(canvas: CanvasItem, part: Dictionary, center: Vector2, scale_factor: float, alpha := 1.0, tint := Color.WHITE) -> void:
	var tiles: Dictionary = part.get(DECAL_PIXELS.FIELD, {})
	if tiles.is_empty():
		return
	var cell_size := cell_size_for(part) * scale_factor
	var pixel_size := cell_size / DECAL_PIXELS.SIDE
	var top_left := center - Vector2.ONE * cell_size * 0.5
	var clip: Array[PackedVector2Array] = []
	var outline := decal_outline(part, center, cell_size)
	if part.has("cutouts") or part.type == CIRCLE_HULL:
		clip = material_polygons(part, center, cell_size)
	elif not outline.is_empty():
		clip.append(outline)
	tint.a *= alpha
	for region in DECAL_PIXELS.render_regions(tiles, footprint(part).size):
		var rect := Rect2(top_left + Vector2(region.rect.position) * pixel_size, Vector2(region.rect.size) * pixel_size)
		DECAL_PIXELS.draw_region(canvas, rect, region, tint, clip)

static func can_stretch(kind: String) -> bool:
	return kind in ["engine", CIRCLE_HULL, LEGACY_CIRCLE_HULL] or kind in WINDOW_TYPES or kind in LIGHT_TYPES or HULL_TEXTURES.has(kind) or is_armour(kind) or CARGO_TEXTURES.has(kind) or (DECORATION_TEXTURES.has(kind) and kind not in ["armour_panel", "retro_bridge", "retro_antenna"])

static func cell_size_for(part: Dictionary) -> float:
	return FINE_CELL if part.get("fine_grid", false) else CELL

static func part_position(part: Dictionary) -> Vector2:
	var position := Vector2(part.x, part.y) * cell_size_for(part)
	return position - Vector2.ONE * FINE_OFFSET if part.get("fine_grid", false) else position

static func mount_position(part: Dictionary) -> Vector2:
	var position := part_position(part)
	return position + Vector2.ONE * FINE_OFFSET if part.get("fine_grid", false) else position

# Equipment spans whole original cells; structural tools and surface details size to fine cells.
static func size_step(kind: String) -> int:
	return 1 if kind in ["retro_plain", "retro_wedge"] or is_circle_hull(kind) or kind in WINDOW_TYPES or kind in LIGHT_TYPES or kind in SURFACE_DECORATIONS else HULL_SUBDIVISIONS

static func _default_size(part: Dictionary) -> Vector2i:
	var span := _coarse_default_size(part)
	if part.get("fine_grid", false):
		span *= size_step(part.type)
	return span

static func _coarse_default_size(part: Dictionary) -> Vector2i:
	if PRESET_LENGTHS_METERS.has(part.type):
		var texture_size := preset_texture(part).get_size()
		var world_size: Vector2 = texture_size * (float(PRESET_LENGTHS_METERS[part.type]) * WORLD_UNITS_PER_METER / texture_size.y)
		return Vector2i((world_size / CELL).ceil())
	if part.type == "pixel_custom":
		var image_size := preset_texture(part).get_size()
		return Vector2i((image_size / SHIP_PIXELS_PER_CELL).ceil())
	if part.type == "armour_panel":
		return ARMOUR_PANEL_SIZE if int(part.get("rotation", 0)) % 2 == 0 else Vector2i(ARMOUR_PANEL_SIZE.y, ARMOUR_PANEL_SIZE.x)
	if part.type == "command_deck":
		return Vector2i(COMMAND_DECK_WIDTH, 1)
	return Vector2i.ONE

static func footprint(part: Dictionary) -> Rect2i:
	var default_size := _default_size(part)
	return Rect2i(int(part.get("x", 0)), int(part.get("y", 0)), int(part.get("width", default_size.x)), int(part.get("height", default_size.y)))

static func preset_draw_rect(part: Dictionary, center: Vector2, scale_factor: float = 1.0) -> Rect2:
	var span := Vector2(footprint(part).size) * CELL * scale_factor
	var texture_size: Vector2 = preset_texture(part).get_size()
	# Pixel ship artwork shares a fixed world scale.
	var fit := CELL * scale_factor / SHIP_PIXELS_PER_CELL if part.type == "pixel_custom" else minf(span.x / texture_size.x, span.y / texture_size.y)
	if PRESET_LENGTHS_METERS.has(part.type):
		fit = PRESET_LENGTHS_METERS[part.type] * WORLD_UNITS_PER_METER * scale_factor / texture_size.y
	var size := texture_size * fit
	return Rect2(center - Vector2.ONE * CELL * scale_factor * 0.5 + (span - size) * 0.5, size)

static func preset_texture(part: Dictionary) -> Texture2D:
	if part.type != "pixel_custom":
		return PRESET_TEXTURES[part.type]
	var data: String = str(part.get("pixels", ""))
	if not pixel_starter_textures.has(data):
		var image := Image.new()
		if image.load_png_from_buffer(Marshalls.base64_to_raw(data)) != OK or image.get_width() < 1 or image.get_height() < 1 or image.get_width() > 256 or image.get_height() > 256:
			return PRESET_TEXTURES.pixel_custom
		var texture := CanvasTexture.new()
		texture.diffuse_texture = ImageTexture.create_from_image(image)
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pixel_starter_textures[data] = texture
	return pixel_starter_textures[data]

static func _wedge_corner(part: Dictionary) -> Vector2i:
	var x := 1 if part.get("flip_x", false) else -1
	match int(part.get("rotation", 0)):
		1: return Vector2i(-1, x)
		2: return Vector2i(-x, -1)
		3: return Vector2i(1, -x)
	return Vector2i(x, 1)

static func _wedge_cell_distance(corner: Vector2i, area: Rect2i, cell: Vector2i) -> Vector2i:
	var near := cell - area.position
	if corner.x > 0:
		near.x = area.size.x - 1 - near.x
	if corner.y > 0:
		near.y = area.size.y - 1 - near.y
	return near

static func _wedge_has_material(part: Dictionary, area: Rect2i, cell: Vector2i) -> bool:
	var near := _wedge_cell_distance(_wedge_corner(part), area, cell)
	return near.x * area.size.y + near.y * area.size.x < area.get_area()

static func can_fill_wedge_slot(kind: String) -> bool:
	return kind in ["retro_wedge", "window_wedge", "light_wedge"]

static func _wedge_slot_boundary(part: Dictionary, cell: Vector2i) -> Vector3i:
	# In slot-local coordinates (0–1), solid material satisfies ax + by < c.
	var area := footprint(part)
	var corner := _wedge_corner(part)
	var near := _wedge_cell_distance(corner, area, cell)
	var a := -corner.x * area.size.y
	var b := -corner.y * area.size.x
	var c := area.get_area() - near.x * area.size.y - near.y * area.size.x + mini(a, 0) + mini(b, 0)
	return Vector3i(a, b, c)

static func wedges_share_slot(first: Dictionary, second: Dictionary, cell: Vector2i) -> bool:
	if not can_fill_wedge_slot(first.type) or not can_fill_wedge_slot(second.type):
		return false
	var a := _wedge_slot_boundary(first, cell)
	var b := _wedge_slot_boundary(second, cell)
	# The same diagonal with opposing normals creates an exact, gap-free join.
	return a.x * b.x < 0 and a.y * b.x == b.y * a.x and a.z * b.x == b.z * a.x

static func _circle_cell_offset(area: Rect2i, cell: Vector2i) -> Vector2:
	return Vector2(cell - area.position) + (Vector2.ONE - Vector2(area.size)) * 0.5

static func _circle_covers_cell(area: Rect2i, cell: Vector2i) -> bool:
	var radius := area.size.x * 0.5
	var far_corner := _circle_cell_offset(area, cell).abs() + Vector2.ONE * 0.5
	return far_corner.length_squared() <= radius * radius

static func _shape_has_block(part: Dictionary, area: Rect2i, cell: Vector2i) -> bool:
	if part.type == CIRCLE_HULL:
		# Include whole square cells whose centres lie within the circle.
		var offset := 2 * (cell - area.position) + Vector2i.ONE - area.size
		return offset.length_squared() <= area.size.x * area.size.x
	if part.type == LEGACY_CIRCLE_HULL:
		var radius := area.size.x * 0.5
		var nearest := (_circle_cell_offset(area, cell).abs() - Vector2.ONE * 0.5).max(Vector2.ZERO)
		return nearest.length_squared() < radius * radius
	return not is_full_wedge(part.type) or _wedge_has_material(part, area, cell)

static func _block_key(offset: Vector2i) -> String:
	return "%d,%d" % [offset.x, offset.y]

static func _has_block(part: Dictionary, area: Rect2i, cell: Vector2i, cutouts: Dictionary) -> bool:
	return (cutouts.is_empty() or not cutouts.has(_block_key(cell - area.position))) and _shape_has_block(part, area, cell)

static func occupies(part: Dictionary, cell: Vector2i) -> bool:
	var area := footprint(part)
	return area.has_point(cell) and _has_block(part, area, cell, part.get("cutouts", {}))

static func occupied_cells(part: Dictionary) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var area := footprint(part)
	var cutouts: Dictionary = part.get("cutouts", {})
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var cell := Vector2i(x, y)
			if _has_block(part, area, cell, cutouts):
				cells.append(cell)
	return cells

## Occupied half-open x intervals, indexed by absolute row. Blueprint geometry
## needs one run per solid row, not a dictionary entry per half-metre cell.
static func occupied_rows(part: Dictionary, respect_outline := true, exclude_painted := false) -> Dictionary:
	var area := footprint(part)
	var holes := {}
	var exclusions: Array = [part.get("cutouts", {})]
	if exclude_painted:
		exclusions.append(part.get("cell_paints", {}))
		exclusions.append(part.get(TRIANGLE_PAINTS, {}))
	for keys in exclusions:
		for key: String in keys:
			var axes := key.split(",")
			var y := area.position.y + int(axes[1])
			if not holes.has(y):
				holes[y] = []
			holes[y].append(area.position.x + int(axes[0]))
	var rows := {}
	var kind: String = part.type if respect_outline or part.type == CIRCLE_HULL else "retro_plain"
	var wedge := is_full_wedge(kind)
	var corner := _wedge_corner(part) if wedge else Vector2i.ZERO
	for y in range(area.position.y, area.end.y):
		var left := area.position.x
		var right := area.end.x
		if wedge:
			var depth := area.end.y - 1 - y if corner.y > 0 else y - area.position.y
			var count := (area.get_area() - depth * area.size.x - 1) / area.size.y + 1
			if corner.x > 0:
				left = right - count
			else:
				right = left + count
		elif kind == CIRCLE_HULL:
			# Solve dx² + dy² <= diameter² for the doubled, integer cell-centre offsets.
			var dy := 2 * (y - area.position.y) + 1 - area.size.y
			var dx_squared := area.size.x * area.size.x - dy * dy
			if dx_squared < 0:
				continue
			var inset := (area.size.x - floori(sqrt(dx_squared))) / 2
			left += inset
			right -= inset
		elif kind == LEGACY_CIRCLE_HULL:
			# Rows are symmetrical and monotone from the outside to the centre.
			var low := left
			var high := left + (area.size.x + 1) / 2
			while low < high:
				# Integer division rounds toward zero. Halve the nonnegative distance
				# so mid is strictly below high even left of the grid origin.
				var mid := low + (high - low) / 2
				if _shape_has_block(part, area, Vector2i(mid, y)):
					high = mid
				else:
					low = mid + 1
			left = low
			right -= left - area.position.x
		var runs: Array[Vector2i] = []
		if holes.has(y):
			holes[y].sort()
			for x: int in holes[y]:
				if x >= left and x < right:
					if x > left:
						runs.append(Vector2i(left, x))
					left = x + 1
		if left < right:
			runs.append(Vector2i(left, right))
		if not runs.is_empty():
			rows[y] = runs
	return rows

static func occupies_rect(part: Dictionary, rect: Rect2i) -> bool:
	var overlap := footprint(part).intersection(rect)
	if not overlap.has_area():
		return false
	if part.get("cutouts", {}).is_empty() and not is_full_wedge(part.type) and not is_circle_hull(part.type):
		return true
	var rows := occupied_rows(part)
	for y in range(overlap.position.y, overlap.end.y):
		for span: Vector2i in rows.get(y, []):
			if span.x < overlap.end.x and span.y > overlap.position.x:
				return true
	return false

static func remove_block(part: Dictionary, cell: Vector2i) -> void:
	if part.has("cell_paints"):
		part.cell_paints.erase(_block_key(cell - footprint(part).position))
	_clear_triangle_paint(part, _block_key(cell - footprint(part).position))
	if part.has(DECAL_PIXELS.FIELD):
		part[DECAL_PIXELS.FIELD].erase(_block_key(cell - footprint(part).position))
		if part[DECAL_PIXELS.FIELD].is_empty():
			part.erase(DECAL_PIXELS.FIELD)
	if not part.has("cutouts"):
		part.cutouts = {}
	part.cutouts[_block_key(cell - footprint(part).position)] = true

static func copy_cutouts(source: Dictionary, target: Dictionary, mirror: bool = false) -> void:
	target.erase("cutouts")
	target.erase("cell_paints")
	var origin := footprint(source).position
	for key in source.get("cell_paints", {}):
		var axes: PackedStringArray = key.split(",")
		var cell := origin + Vector2i(int(axes[0]), int(axes[1]))
		if mirror:
			cell.x = (HULL_SUBDIVISIONS - 1 if source.get("fine_grid", false) else 0) - cell.x
		if occupies(target, cell):
			if not target.has("cell_paints"):
				target.cell_paints = {}
			target.cell_paints[_block_key(cell - footprint(target).position)] = source.cell_paints[key]
	target.erase(TRIANGLE_PAINTS)
	for key: String in source.get(TRIANGLE_PAINTS, {}):
		var axes := key.split(",")
		var cell := origin + Vector2i(int(axes[0]), int(axes[1]))
		if mirror:
			cell.x = HULL_SUBDIVISIONS - 1 - cell.x
		if occupies(target, cell):
			var tile: Variant = source[TRIANGLE_PAINTS][key]
			if not target.has(TRIANGLE_PAINTS):
				target[TRIANGLE_PAINTS] = {}
			target[TRIANGLE_PAINTS][_block_key(cell - footprint(target).position)] = PAINT_REGIONS.mirror(tile) if mirror else tile.duplicate(true)
	target.erase(DECAL_PIXELS.FIELD)
	for key: String in source.get(DECAL_PIXELS.FIELD, {}):
		var axes := key.split(",")
		var cell := origin + Vector2i(int(axes[0]), int(axes[1]))
		if mirror:
			cell.x = HULL_SUBDIVISIONS - 1 - cell.x
		if occupies(target, cell):
			if not target.has(DECAL_PIXELS.FIELD):
				target[DECAL_PIXELS.FIELD] = {}
			var value: String = source[DECAL_PIXELS.FIELD][key]
			target[DECAL_PIXELS.FIELD][_block_key(cell - footprint(target).position)] = DECAL_PIXELS.mirror(value) if mirror else value
	if not source.has("cutouts"):
		return
	for key in source.cutouts:
		var axes: PackedStringArray = key.split(",")
		var cell := origin + Vector2i(int(axes[0]), int(axes[1]))
		if mirror:
			cell.x = (HULL_SUBDIVISIONS - 1 if source.get("fine_grid", false) else 0) - cell.x
		if occupies(target, cell):
			remove_block(target, cell)
static func _valid_cutouts(part: Dictionary) -> bool:
	if not part.has("cutouts"):
		return true
	if not can_stretch(part.type) or not part.cutouts is Dictionary:
		return false
	var area := footprint(part)
	if part.cutouts.size() >= area.get_area():
		return false
	for key in part.cutouts:
		if not key is String or not part.cutouts[key] is bool or not part.cutouts[key]:
			return false
		var axes: PackedStringArray = key.split(",")
		if axes.size() != 2 or not axes[0].is_valid_int() or not axes[1].is_valid_int():
			return false
		var offset := Vector2i(int(axes[0]), int(axes[1]))
		var cell := area.position + offset
		if key != _block_key(offset) or not area.has_point(cell) or not _shape_has_block(part, area, cell):
			return false
	return true

static func _edge_interval(part: Dictionary, cell: Vector2i, direction: Vector2i, exact: bool = false) -> Vector2:
	var across := 0 if direction.x != 0 else 1
	var along := 1 - across
	if part.type == LEGACY_CIRCLE_HULL:
		var area := footprint(part)
		var offset := _circle_cell_offset(area, cell)
		var radius := area.size.x * 0.5
		var edge := offset[across] + direction[across] * 0.5
		var span_squared := radius * radius - edge * edge
		if span_squared < 0.0:
			return Vector2.ZERO
		# Allow attaching hull at a circle's four tangent points without filling its corners.
		var half_span := maxf(0.001, sqrt(span_squared))
		var middle := 0.5 - offset[along]
		return Vector2(clampf(middle - half_span, 0.0, 1.0), clampf(middle + half_span, 0.0, 1.0))
	if part.type == "wedge_half":
		var corner := _wedge_corner(part)
		if direction[across] != corner[across]:
			return Vector2.ZERO
		var length := 0.5 if along == int(part.rotation) % 2 else 1.0
		return Vector2(1.0 - length, 1.0) if corner[along] > 0 else Vector2(0.0, length)
	if not is_full_wedge(part.type):
		return Vector2(0.0, 1.0)
	var area := footprint(part)
	if part.type == "wedge" and area.size == Vector2i.ONE and not exact:
		return Vector2(0.0, 1.0)
	var corner := _wedge_corner(part)
	var near := _wedge_cell_distance(corner, area, cell)
	if direction[across] != corner[across]:
		near[across] += 1
	var remaining := area.get_area() - near.x * area.size.y - near.y * area.size.x
	var length := clampf(float(remaining) / area.size[across], 0.0, 1.0)
	return Vector2(1.0 - length, 1.0) if corner[along] > 0 else Vector2(0.0, length)

static func touches_edge(part: Dictionary, cell: Vector2i, direction: Vector2i) -> bool:
	var interval := _edge_interval(part, cell, direction)
	return interval.y > interval.x

const EXACT_EDGE_TYPES := ["wedge_half", "armor_wedge", "retro_wedge", "window_wedge", "light_wedge", LEGACY_CIRCLE_HULL]

static func shares_edge(part: Dictionary, neighbor: Dictionary, cell: Vector2i, direction: Vector2i) -> bool:
	var a: String = part.type
	var b: String = neighbor.type
	if a not in EXACT_EDGE_TYPES and b not in EXACT_EDGE_TYPES:
		return (a != "wedge" or touches_edge(part, cell, direction)) and (b != "wedge" or touches_edge(neighbor, cell + direction, -direction))
	var first := _edge_interval(part, cell, direction, true)
	var second := _edge_interval(neighbor, cell + direction, -direction, true)
	return minf(first.y, second.y) > maxf(first.x, second.x)

static func grid_bounds(fine_grid := false) -> Rect2i:
	if fine_grid:
		# Preserve the original symmetry axis (between fine cells 1 and 2).
		var start := HULL_SUBDIVISIONS / 2 - BLUEPRINT_CELLS / 2
		return Rect2i(start, start, BLUEPRINT_CELLS, BLUEPRINT_CELLS)
	return Rect2i(-GRID_HALF_WIDTH, -GRID_HALF_HEIGHT, GRID_HALF_WIDTH * 2 + 1, GRID_HALF_HEIGHT * 2 + 1)

static func on_grid(area: Rect2i, fine_grid := false) -> bool:
	return grid_bounds(fine_grid).encloses(area)

static func has_command_deck(parts: Array) -> bool:
	return parts.any(func(part: Dictionary) -> bool: return part.type in COMMAND_TYPES or PRESET_TEXTURES.has(part.type))

## Upgrade an old layout without changing the world position or size of its parts.
static func to_fine_grid(parts: Array) -> Array:
	var result := migrate_legacy(parts)
	for part: Dictionary in result:
		if part.get("fine_grid", false) or PRESET_TEXTURES.has(part.type):
			continue
		var old := footprint(part)
		var step := HULL_SUBDIVISIONS
		part.merge({"fine_grid":true, "x":old.position.x * step, "y":old.position.y * step, "width":old.size.x * step, "height":old.size.y * step}, true)
		for field in ["cutouts", "cell_paints"]:
			if not part.has(field):
				continue
			var mapped := {}
			for key: String in part[field]:
				var axes := key.split(",")
				var start := Vector2i(int(axes[0]), int(axes[1])) * step
				for x in range(step):
					for y in range(step):
						var offset := start + Vector2i(x, y)
						var cell := footprint(part).position + offset
						if _shape_has_block(part, footprint(part), cell):
							mapped[_block_key(offset)] = part[field][key]
			part[field] = mapped
	return result

static func migrate_legacy(parts: Array) -> Array:
	var result := parts.duplicate(true)
	# Retired height data is cosmetic; keep only the original ship layout.
	for part in result:
		if part is Dictionary:
			part.erase("visual_decks")
			part.erase("deck_cells")
	if not result.is_empty() and result[0] is Dictionary and result[0].get("fine_grid", false) == true:
		return result
	var exterior := {}
	for part in result:
		if part is Dictionary and part.get("type", "") == "retro_bridge":
			if int(part.get("width", 3)) == 3:
				part.x = int(part.get("x", 0)) + 1
			part.width = 1
			if part.get("layer", "") == "interior":
				part.layer = "decoration"
		if part is Dictionary and part.get("type", "") in TURRETS:
			part.turret = part.type
			part.type = "turret_base"
		if part is Dictionary and TYPES.has(part.get("type", "")) and is_exterior_structure(part) and part.type not in INTERIOR_ONLY_TYPES:
			if _valid_dimensions(part) and on_grid(footprint(part)) and _valid_cutouts(part):
				for cell in occupied_cells(part):
					exterior[cell] = true
	var hulls: Array = []
	for part in result:
		if part is Dictionary and part.get("type", "") in ["reactor", "shield"]:
			part.layer = "interior"
			var cell := Vector2i(int(part.get("x", 0)), int(part.get("y", 0)))
			if not exterior.has(cell):
				hulls.append({"type":"retro_spine", "x":cell.x, "y":cell.y, "rotation":0})
				exterior[cell] = true
	result.append_array(hulls)
	var occupied_details := {}
	for item in result:
		if item is Dictionary and is_decoration(item):
			for cell in occupied_cells(item):
				occupied_details[cell] = true
	for item in result:
		if item is Dictionary and item.get("type", "") == "command_deck":
			# Full-width interior command decks are a current builder part, not legacy bridges.
			if is_interior(item) and item.get("width", 0) == COMMAND_DECK_WIDTH:
				continue
			var preferred := Vector2i(int(item.get("x", 0)) + int(item.get("width", 3)) / 2, int(item.get("y", 0)))
			var candidates: Array = [preferred]
			candidates.append_array(exterior.keys())
			for cell in candidates:
				if exterior.has(cell) and not occupied_details.has(cell):
					item.merge({"type":"retro_bridge", "layer":"decoration", "x":cell.x, "y":cell.y, "width":1, "height":1}, true)
					occupied_details[cell] = true
					break
	for i in range(result.size() - 1, -1, -1):
		var part: Variant = result[i]
		if part is Dictionary and part.get("type", "") == "command_deck" and part.get("width", 2) == 2:
			var preferred := Vector2i(int(part.get("x", 0)), int(part.get("y", 0)))
			result.remove_at(i)
			_install_command_deck(result, part, [preferred, preferred + Vector2i.LEFT])
	return result

static func add_legacy_command_deck(parts: Array) -> void:
	if parts.is_empty() or parts[0].get("fine_grid", false) or parts.size() >= MAX_COMPONENTS or has_command_deck(parts) or not parts.any(func(part: Dictionary) -> bool: return part.type == "cockpit"):
		return
	_install_command_deck(parts, {"type":"command_deck", "layer":"interior", "rotation":0}, [])

static func _install_command_deck(parts: Array, deck: Dictionary, preferred: Array[Vector2i]) -> void:
	var floors := {}
	var occupied := {}
	for part in parts:
		if not part is Dictionary or not TYPES.has(part.get("type", "")) or not _valid_dimensions(part) or not on_grid(footprint(part)) or not _valid_cutouts(part):
			continue
		if is_interior(part) or supports_interior(part.type):
			var cells: Dictionary = occupied if is_interior(part) else floors
			for cell in occupied_cells(part):
				cells[cell] = true
	var anchors: Array[Vector2i] = preferred.duplicate()
	anchors.append_array(floors.keys())
	for cell in anchors:
		var fits := true
		for x in range(COMMAND_DECK_WIDTH):
			var slot := cell + Vector2i(x, 0)
			if not floors.has(slot) or occupied.has(slot):
				fits = false
				break
		if fits:
			deck.merge({"x":cell.x, "y":cell.y, "width":COMMAND_DECK_WIDTH}, true)
			parts.append(deck)
			return

static func _valid_dimensions(part: Dictionary) -> bool:
	var expected := _default_size(part)
	var width: Variant = part.get("width", expected.x)
	var height: Variant = part.get("height", expected.y)
	if typeof(width) not in [TYPE_INT, TYPE_FLOAT] or typeof(height) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	if not is_finite(width) or not is_finite(height) or width < 1 or height < 1 or width != floorf(width) or height != floorf(height):
		return false
	var grid := grid_bounds(part.get("fine_grid", false))
	if width > grid.size.x or height > grid.size.y or (is_circle_hull(part.type) and width != height):
		return false
	if part.get("fine_grid", false):
		var step := size_step(part.type)
		if int(width) % step != 0 or int(height) % step != 0:
			return false
	return can_stretch(part.type) or (width == expected.x and height == expected.y)

static func generate_random_design(rng: RandomNumberGenerator, combat: bool = false) -> Array:
	# Load lazily: the class generator uses these same geometry rules.
	return load("res://scripts/ship_randomizer.gd").generate(rng, 0 if combat else rng.randi_range(0, 2), combat).parts

static func block_stat(kind: String, key: String, factors: Dictionary) -> float:
	var value := float(TYPES[kind].get(key, 0.0))
	return value * float(factors[kind].get(key, 1.0)) if factors.has(kind) else value

static func stats(parts: Array, block_factors: Dictionary = {}) -> Dictionary:
	var result := {"mass":0.0, "health":0.0, "power":0.0, "thrust":0.0, "turn":0.0, "weapon":0.0, "cargo":BASE_CARGO if not parts.is_empty() else 0.0, "mining":0.0}
	var crew_workload := 0.0
	var crew_berths := 0
	var power_modules := {}
	var shield_count := 0
	var untuned := {}
	for part in parts:
		if not TYPES.has(part.get("type", "")) or (is_decoration(part) and part.type != "retro_bridge"):
			continue
		var kind: String = part.type
		var info: Dictionary = TYPES[kind]
		var tuning: Dictionary = block_factors.get(kind, untuned)
		var units := _material_units(part)
		if is_exterior_structure(part):
			# Legacy sprite footprints include empty space around the silhouette.
			var hull_units := footprint(part).get_area() * 0.5 if PRESET_TEXTURES.has(kind) else units
			crew_workload += hull_units / HULL_UNITS_PER_CREW
		if kind in CREW_SYSTEM_TYPES or (kind in TURRET_BASE_TYPES and part.get("turret", "") in TURRETS):
			crew_workload += 1.0 / SYSTEMS_PER_CREW
		crew_berths += int(info.get("berths", 0))
		for key in result:
			result[key] += float(info.get(key, 0.0)) * float(tuning.get(key, 1.0)) * units
			if kind in TURRET_BASE_TYPES and part.get("turret", "") in TURRETS:
				result[key] += block_stat(part.turret, key, block_factors)
		if kind == "shield":
			shield_count += 1
		if POWER_ADJACENCY_BONUS.has(kind):
			power_modules[Vector2i(int(part.x), int(part.y))] = kind
	var power_bonus_by_cell := {}
	var sides := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	for cell: Vector2i in power_modules:
		var kind: String = power_modules[cell]
		var step := HULL_SUBDIVISIONS if parts[0].get("fine_grid", false) else 1
		for side: Vector2i in sides:
			if power_modules.get(cell + side * step, "") == kind:
				var bonus: float = POWER_ADJACENCY_BONUS[kind]
				power_bonus_by_cell[cell] = bonus
				result.power += bonus
				break
	result.crew_workload = crew_workload
	result.crew_required = crew_required(crew_workload) if not parts.is_empty() else 0
	result.crew_capacity = CABIN_CREW_CAPACITY + crew_berths if not parts.is_empty() else 0
	result.power_bonus_by_cell = power_bonus_by_cell
	var first_shield := block_stat("shield", "shield", block_factors)
	result.shield = roundf(first_shield * (1.0 - pow(SHIELD_STACK_FACTOR, shield_count)) / (1.0 - SHIELD_STACK_FACTOR))
	result.shield_recharge = minf(10.0, 3.0 + maxf(0.0, result.power) * 0.4) if shield_count > 0 else 0.0
	var thrust_to_mass := float(result.thrust) / maxf(result.mass, 1.0)
	var has_main_engine := parts.any(func(part: Dictionary) -> bool: return part.type == "engine")
	result.long_range_speed_factor = minf(0.40 + thrust_to_mass * 0.55, 1.25) if result.thrust > 0 else 0.0
	result.speed = result.long_range_speed_factor
	result.acceleration = clampf(thrust_to_mass * 0.75, 0.08, 1.2) if result.thrust > 0 else 0.0
	if has_main_engine:
		# Normal flight rewards high thrust-to-mass without retuning boost or hyperdrive.
		result.long_range_speed_factor = 0.40 + 1.05 * (1.0 - exp(-1.05 * thrust_to_mass))
		result.speed = 0.40 + 6.0 * (1.0 - exp(-0.50 * thrust_to_mass))
		result.acceleration = maxf(0.08, 1.2 * (1.0 - exp(-1.25 * thrust_to_mass)))
	# Normalize against a three-cell ship of mass 100. Offsets soften the
	# advantage of tiny builds, and the base rate keeps large ships steerable.
	var length_in_cells := bounds(parts).size.y / CELL
	var mass_factor := (float(result.mass) + 35.0) / 135.0
	var length_factor := (length_in_cells + 2.0) / 5.0
	var steering_bonus := minf(float(result.turn) * 0.003, 0.15)
	# Engine-assisted turning rewards thrust-to-mass while longer hulls still turn more slowly.
	var engine_assist := 0.60 * (1.0 - exp(-0.65 * thrust_to_mass)) if has_main_engine else 0.0
	result.maneuver = minf(0.12 + ((0.45 + steering_bonus) / sqrt(mass_factor) + engine_assist) / sqrt(length_factor), 1.1)
	return result

static func crew_required(workload: float) -> int:
	return maxi(1, ceili(workload - 0.00001))

static func bounds(parts: Array) -> Rect2:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for part in parts:
		if is_decoration(part) or is_armour_overlay(part):
			continue
		var area := footprint(part)
		var cell_size := cell_size_for(part)
		var anchor := part_position(part)
		var solid := Rect2(anchor - Vector2.ONE * cell_size * 0.5, Vector2(area.size) * cell_size)
		if PRESET_TEXTURES.has(part.type):
			solid = preset_draw_rect(part, anchor)
		if part.has("cutouts") or part.type == "wedge_half":
			var hull := material_polygons(part, anchor)
			if hull.is_empty():
				continue
			solid = Rect2(hull[0][0], Vector2.ZERO)
			for polygon in hull:
				for vertex in polygon:
					solid = solid.expand(vertex)
		low = low.min(solid.position)
		high = high.max(solid.end)
	if not low.is_finite():
		return Rect2(Vector2(-CELL / 2, -CELL / 2), Vector2.ONE * CELL)
	return Rect2(low, high - low)

static func dimensions_meters(parts: Array) -> Vector2:
	return bounds(parts).size / WORLD_UNITS_PER_METER

## Blueprint dimensions use the builder grid, independent of flight world scaling.
static func design_dimensions_meters(parts: Array) -> Vector2:
	if parts.is_empty():
		return Vector2.ZERO
	return bounds(parts).size * (FINE_CELL_METERS / FINE_CELL)

static func length_scale(base_length: float, admin: Dictionary) -> float:
	var length: Variant = admin.get("length_meters")
	if (length is float or length is int) and is_finite(float(length)) and float(length) >= MIN_SHIP_LENGTH_METERS and float(length) <= MAX_SHIP_LENGTH_METERS:
		return float(length) / base_length
	return 1.0

static func clearance_issues(parts: Array) -> Array[Dictionary]:
	var issues: Array[Dictionary] = []
	var structures: Array[Dictionary] = []
	for part: Dictionary in parts:
		if is_exterior_structure(part):
			structures.append({"part": part, "area": footprint(part)})
	var directions := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for part: Dictionary in parts:
		if not ENGINE_NOZZLE_OFFSETS.has(part.type):
			continue
		var direction: Vector2i = -directions[int(part.rotation) % 4]
		var axis := 0 if direction.x != 0 else 1
		var step := direction[axis]
		var engine_area := footprint(part)
		var rims: Array[Vector2i] = []
		if part.get("cutouts", {}).is_empty():
			var cell := engine_area.position
			if step > 0:
				cell[axis] = engine_area.end[axis] - 1
			for index in range(engine_area.position[1 - axis], engine_area.end[1 - axis]):
				cell[1 - axis] = index
				rims.append(cell)
		else:
			rims = occupied_cells(part)
		for cell in rims:
			var start := cell + direction
			if occupies(part, start):
				continue
			var nearest := BLUEPRINT_CELLS + 1
			for structure in structures:
				var area: Rect2i = structure.area
				if start[1 - axis] < area.position[1 - axis] or start[1 - axis] >= area.end[1 - axis]:
					continue
				var cursor := start
				cursor[axis] = maxi(start[axis], area.position[axis]) if step > 0 else mini(start[axis], area.end[axis] - 1)
				while area.has_point(cursor) and (cursor[axis] - start[axis]) * step < nearest:
					if occupies(structure.part, cursor):
						nearest = (cursor[axis] - start[axis]) * step
						break
					cursor += direction
			if nearest <= BLUEPRINT_CELLS:
				issues.append({"part": part, "blocked_at": start + direction * nearest, "direction": direction, "side": "behind"})
	return issues

static func validate(parts: Array, require_flight: bool = true, check_clearance: bool = true, require_connected: bool = true) -> String:
	if parts.size() == 0 or parts.size() > MAX_COMPONENTS:
		return "A ship needs 1–%d connected components." % MAX_COMPONENTS
	var exterior := {}
	var run_count := 0
	var interior := {}
	var decorations := {}
	var armour := {}
	var armour_panels: Array[Dictionary] = []
	var cockpit_count := 0
	var command_deck_count := 0
	var fine_grid: bool = parts[0] is Dictionary and parts[0].get("fine_grid", false) == true
	var grid := grid_bounds(fine_grid)
	for part in parts:
		if not part is Dictionary or not TYPES.has(part.get("type", "")) or not part.has("x") or not part.has("y") or not part.has("rotation"):
			return "The design contains an invalid component."
		if not part.get("fine_grid", false) is bool or part.get("fine_grid", false) != fine_grid or (fine_grid and PRESET_TEXTURES.has(part.type)):
			return "The design mixes incompatible build grids."
		if typeof(part.x) not in [TYPE_INT, TYPE_FLOAT] or typeof(part.y) not in [TYPE_INT, TYPE_FLOAT] or typeof(part.rotation) not in [TYPE_INT, TYPE_FLOAT]:
			return "The design contains invalid coordinates."
		if part.has("flip_x") and typeof(part.flip_x) != TYPE_BOOL:
			return "A component has an invalid flip setting."
		if part.get("layer", "exterior") not in ["exterior", "interior", "decoration", ARMOUR_LAYER]:
			return "A component has an invalid layer."
		if part.has("paint") and (not can_paint(part.type) or not part.paint is String or not Color.html_is_valid(part.paint)):
			return "A hull block has an invalid paint colour."
		if part.has("cell_paints"):
			if not can_paint(part.type) or not part.cell_paints is Dictionary:
				return "A hull block has an invalid paint colour."
			for key in part.cell_paints:
				if not key is String or not part.cell_paints[key] is String or not Color.html_is_valid(part.cell_paints[key]):
					return "A hull block has an invalid paint colour."
				var axes: PackedStringArray = key.split(",")
				if axes.size() != 2 or not axes[0].is_valid_int() or not axes[1].is_valid_int():
					return "A hull block has an invalid paint location."
				var offset := Vector2i(int(axes[0]), int(axes[1]))
				if key != _block_key(offset) or not occupies(part, footprint(part).position + offset):
					return "A hull block has an invalid paint location."
		if float(part.x) != int(part.x) or float(part.y) != int(part.y) or float(part.rotation) != int(part.rotation) or int(part.rotation) < 0 or int(part.rotation) > 3 or not grid.has_point(Vector2i(int(part.x), int(part.y))):
			return "A component is outside the build area."
		if part.type in TURRETS:
			return "Turrets must be mounted on a turret base."
		if part.has("turret") and (part.type not in TURRET_BASE_TYPES or part.turret not in TURRETS):
			return "The design contains an invalid turret mount."
		if is_decoration(part) != DECORATION_TEXTURES.has(part.type) or not can_place_on_layer(part.type, is_interior(part)) or (is_armour_overlay(part) and not is_armour(part.type)):
			return "The design has a component on the wrong layer."
		if not _valid_dimensions(part):
			return "A component has invalid dimensions."
		if not grid.encloses(footprint(part)):
			return "A component is outside the build area."
		if not _valid_cutouts(part):
			return "A component has invalid removed blocks."
		if part.type in LIGHT_TYPES:
			var light_colour: Variant = part.get("light_colour", DEFAULT_LIGHT_COLOUR)
			if not light_colour is String or light_colour.length() != 6 or not Color.html_is_valid(light_colour):
				return "A light block has an invalid colour."
			if not part.get("light_blinks", false) is bool:
				return "A light block has an invalid blink setting."
		if part.has(TRIANGLE_PAINTS) and not _valid_triangle_paint(part):
			return "A hull block has invalid triangle paint."
		if part.has(DECAL_PIXELS.FIELD):
			var tiles: Variant = part[DECAL_PIXELS.FIELD]
			if not can_decal(part) or not tiles is Dictionary or tiles.size() > footprint(part).get_area():
				return "A component has invalid decal data."
			for key in tiles:
				if not key is String or key.length() > 9 or not DECAL_PIXELS.valid_data(tiles[key]):
					return "A component has invalid decal data."
				var axes: PackedStringArray = key.split(",")
				if axes.size() != 2 or not axes[0].is_valid_int() or not axes[1].is_valid_int():
					return "A component has an invalid decal location."
				var offset := Vector2i(int(axes[0]), int(axes[1]))
				if key != _block_key(offset) or not occupies(part, footprint(part).position + offset):
					return "A component has an invalid decal location."
		if PRESET_TEXTURES.has(part.type):
			if part.type == "pixel_custom":
				if not part.get("pixels", null) is String or str(part.pixels).length() > 600000:
					return "The pixel ship image is invalid."
				var image := Image.new()
				if image.load_png_from_buffer(Marshalls.base64_to_raw(part.pixels)) != OK or image.get_width() < 1 or image.get_height() < 1 or image.get_width() > 256 or image.get_height() > 256 or image.get_used_rect().size == Vector2i.ZERO:
					return "The pixel ship image is invalid or empty."
			if int(part.rotation) != 0:
				return "A preset ship must face forward."
			command_deck_count += 1
		if part.type in COMMAND_TYPES:
			if part.type != "command_station" and int(part.rotation) % 2 != 0:
				return "The command deck must span three horizontal cells."
			command_deck_count += 1
		var cells: Dictionary = decorations if is_decoration(part) else (interior if is_interior(part) else exterior)
		if is_armour_overlay(part):
			cells = armour
			armour_panels.append(part)
		if is_exterior_structure(part):
			var rows := occupied_rows(part)
			if rows.is_empty():
				return "A component needs at least one block."
			for y: int in rows:
				if not exterior.has(y):
					exterior[y] = []
				for span: Vector2i in rows[y]:
					exterior[y].append({"span": span, "part": part, "id": run_count})
					run_count += 1
		else:
			var blocks := occupied_cells(part)
			if blocks.is_empty():
				return "A component needs at least one block."
			for cell in blocks:
				if cells.has(cell):
					return "Armour panels cannot overlap." if is_armour_overlay(part) else "Components cannot overlap."
				cells[cell] = part
		if part.type == "cockpit":
			cockpit_count += 1
	var topology := _exterior_topology(exterior, run_count, require_flight or require_connected)
	if topology == "Components cannot overlap.":
		return topology
	if cockpit_count > 1:
		return "A ship can have only one exterior cockpit."
	if command_deck_count > 1:
		return "A ship can have only one command deck."
	for panel in armour_panels:
		if not _armour_has_support(panel, exterior):
			return "Armour needs hull underneath its entire shape."
	for cell in interior:
		if not has_interior_floor(_exterior_part_at(exterior, cell), cell):
			return "The command deck needs three adjacent hull cells." if interior[cell].type in ["command_deck", "retro_bridge"] else "Interior equipment needs a hull cell beneath every slot."
	for cell in decorations:
		var detail: Dictionary = decorations[cell].duplicate()
		detail.x = cell.x
		detail.y = cell.y
		var error := decoration_mount_error(detail, _exterior_part_at(exterior, decoration_mount(detail)), not _exterior_part_at(exterior, cell).is_empty())
		if error != "":
			return error
	if exterior.is_empty():
		return "Place a hull block first."
	if topology != "":
		return topology
	if require_flight and command_deck_count == 0:
		return "Install a command station or command deck in the Interior view to fly."
	if check_clearance:
		var issues := clearance_issues(parts)
		if not issues.is_empty():
			var issue: Dictionary = issues[0]
			return "%s needs a clear path %s it." % [TYPES[issue.part.type].name, issue.side]
	if not require_flight:
		return ""
	var totals := stats(parts)
	if totals.power < 0.0:
		return "Not enough power. Add a power cell inside the hull."
	if totals.thrust <= 0.0:
		return "Add an engine to fly."
	return ""

static func _exterior_part_at(rows: Dictionary, cell: Vector2i) -> Dictionary:
	var first := 2147483647
	var result := {}
	for run in rows.get(cell.y, []):
		if run.id < first and cell.x >= run.span.x and cell.x < run.span.y:
			first = run.id
			result = run.part
	return result

static func _run_root(parents: PackedInt32Array, index: int) -> int:
	while parents[index] >= 0:
		index = parents[index]
	return index

static func _join_roots(parents: PackedInt32Array, first: int, second: int) -> int:
	# Roots store a negative size; attach the smaller tree to the larger one.
	if parents[first] > parents[second]:
		var swap := first
		first = second
		second = swap
	parents[first] += parents[second]
	parents[second] = first
	return first

static func _exterior_topology(rows: Dictionary, run_count: int, connected: bool) -> String:
	var parents := PackedInt32Array()
	if connected:
		parents.resize(run_count)
		parents.fill(-1)
	var remaining := run_count
	for row: Array in rows.values():
		# Use part order as a stable tiebreaker (the first part owns shared slots).
		row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.span.x < b.span.x or (a.span.x == b.span.x and a.id < b.id))
	for y: int in rows:
		var row: Array = rows[y]
		var above: Array = rows.get(y - 1, [])
		var above_start := 0
		for i in row.size():
			var run: Dictionary = row[i]
			var span: Vector2i = run.span
			var root := _run_root(parents, run.id) if connected else 0
			for j in range(i + 1, row.size()):
				var next: Dictionary = row[j]
				if next.span.x > span.y:
					break
				if next.span.x < span.y:
					# Complementary wedges have the same diagonal everywhere.
					if not wedges_share_slot(run.part, next.part, Vector2i(next.span.x, y)):
						return "Components cannot overlap."
				elif not connected or not shares_edge(run.part, next.part, Vector2i(span.y - 1, y), Vector2i.RIGHT):
					continue
				if connected:
					var other := _run_root(parents, next.id)
					if root != other:
						root = _join_roots(parents, root, other)
						remaining -= 1
			if not connected:
				continue
			while above_start < above.size() and above[above_start].span.y <= span.x:
				above_start += 1
			for j in range(above_start, above.size()):
				var previous: Dictionary = above[j]
				if previous.span.x >= span.y:
					break
				var other := _run_root(parents, previous.id)
				if other == root:
					continue
				for x in range(maxi(span.x, previous.span.x), mini(span.y, previous.span.y)):
					if shares_edge(run.part, previous.part, Vector2i(x, y), Vector2i.UP):
						root = _join_roots(parents, root, other)
						remaining -= 1
						break
	return "Every component must connect to the ship." if connected and remaining > 1 else ""

static func get_engine_texture() -> Texture2D:
	if engine_texture == null:
		var image := ENGINE_SOURCE.get_image().get_region(ENGINE_SOURCE_RECT)
		image.resize(ENGINE_PIXEL_SIZE.x, ENGINE_PIXEL_SIZE.y, Image.INTERPOLATE_NEAREST)
		engine_texture = ImageTexture.create_from_image(image)
	return engine_texture

static func engine_vertices(part: Dictionary, center: Vector2, scale_factor: float = 1.0) -> PackedVector2Array:
	var is_booster: bool = part.type in ["main_booster", "retro_engine"]
	var span := Vector2(footprint(part).size)
	var rotation := int(part.get("rotation", 0)) % 4
	var local_span := span if rotation % 2 == 0 else Vector2(span.y, span.x)
	var cell_size := cell_size_for(part) * scale_factor
	var half_size := local_span * cell_size * (0.5 if is_booster else 0.47)
	var height := half_size.y * 2.0 if is_booster else half_size.y * 2.0 * ENGINE_PIXEL_SIZE.y / ENGINE_PIXEL_SIZE.x
	var angle := float(int(part.get("rotation", 0)) % 4) * PI / 2.0
	var texture_center := center + (span - Vector2.ONE) * cell_size * 0.5
	var corners := [Vector2(-half_size.x, -half_size.y), Vector2(half_size.x, -half_size.y), Vector2(half_size.x, -half_size.y + height), Vector2(-half_size.x, -half_size.y + height)]
	var vertices := PackedVector2Array()
	for point in corners:
		var local: Vector2 = point
		if part.get("flip_x", false):
			local.x = -local.x
		vertices.append(texture_center + local.rotated(angle))
	return vertices

static func engine_nozzles(part: Dictionary, center: Vector2, scale_factor: float = 1.0) -> Array[Dictionary]:
	var vertices := engine_vertices(part, center, scale_factor)
	var edge_start := vertices[3]
	var edge_end := vertices[2]
	var area := footprint(part)
	var cell_size := cell_size_for(part) * scale_factor
	var result: Array[Dictionary] = []
	for run in _solid_rects(part):
		var low := center + (Vector2(run.position - area.position) - Vector2.ONE * 0.5) * cell_size
		var rect := Rect2(low, Vector2(run.size) * cell_size)
		var direction := edge_end - edge_start
		var minimum := 0.0
		var maximum := 1.0
		for axis in range(2):
			if absf(direction[axis]) < 0.0001:
				if edge_start[axis] < rect.position[axis] - 0.001 or edge_start[axis] > rect.end[axis] + 0.001:
					maximum = -1.0
				continue
			var a := (rect.position[axis] - edge_start[axis]) / direction[axis]
			var b := (rect.end[axis] - edge_start[axis]) / direction[axis]
			minimum = maxf(minimum, minf(a, b))
			maximum = minf(maximum, maxf(a, b))
		if maximum - minimum > 0.0001:
			var mouth_width := edge_start.distance_to(edge_end) * (maximum - minimum)
			result.append({"position": edge_start.lerp(edge_end, (minimum + maximum) * 0.5),
				"mouth_width": mouth_width,
				"width": mouth_width / (CELL * (1.0 if part.type == "main_booster" else 0.94) * scale_factor)})
	return result

static func hull_polygon(part: Dictionary, center: Vector2, cell_size: float = 0.0) -> PackedVector2Array:
	if cell_size == 0.0:
		cell_size = cell_size_for(part)
	var size := Vector2(footprint(part).size)
	var top_left := center - Vector2.ONE * cell_size * 0.5
	if part.type == LEGACY_CIRCLE_HULL:
		var radius := size.x * cell_size * 0.5
		var midpoint := top_left + Vector2.ONE * radius
		var outline := PackedVector2Array()
		for i in range(48):
			outline.append(midpoint + Vector2.from_angle(TAU * i / 48.0) * radius)
		return outline
	if is_full_wedge(part.type) or part.type == "wedge_half":
		var corner := (Vector2(_wedge_corner(part)) + Vector2.ONE) * 0.5
		var reach := Vector2.ONE
		if part.type == "wedge_half":
			reach[int(part.rotation) % 2] = 0.5
		var wide := corner.lerp(Vector2(1.0 - corner.x, corner.y), reach.x)
		var tall := corner.lerp(Vector2(corner.x, 1.0 - corner.y), reach.y)
		return PackedVector2Array([
			top_left + corner * size * cell_size,
			top_left + wide * size * cell_size,
			top_left + tall * size * cell_size,
		])
	return _rect_polygon(Rect2(top_left, size * cell_size))

static func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
	])

static func _solid_rects(part: Dictionary, exclude_painted := false) -> Array[Rect2i]:
	var area := footprint(part)
	var cutouts: Dictionary = part.get("cutouts", {})
	var paints: Dictionary = part.get("cell_paints", {}) if exclude_painted else {}
	var block_circle: bool = part.type == CIRCLE_HULL
	var has_triangles: bool = exclude_painted and not part.get(TRIANGLE_PAINTS, {}).is_empty()
	if cutouts.is_empty() and paints.is_empty() and not block_circle and not has_triangles:
		return [area]
	var rects: Array[Rect2i] = []
	var previous := {}
	# Merge equal runs in consecutive rows so a single hole does not create a shape for every block.
	var rows := occupied_rows(part, false, exclude_painted)
	for y in range(area.position.y, area.end.y):
		var current := {}
		for run: Vector2i in rows.get(y, []):
			var index: int = previous.get(run, rects.size())
			if index == rects.size():
				rects.append(Rect2i(run.x, y, run.y - run.x, 1))
			else:
				rects[index].size.y += 1
			current[run] = index
		previous = current
	return rects

const MERGEABLE_HULL_TYPES := ["retro_plain", CIRCLE_HULL]

## Merge adjacent full cells for collision and ray tests without filling holes.
static func merged_square_hull(parts: Array, center: Vector2, scale_factor: float) -> Array[PackedVector2Array]:
	var shapes: Array[PackedVector2Array] = []
	var rows := {}
	var cell_size := CELL
	for part: Dictionary in parts:
		if part.type not in MERGEABLE_HULL_TYPES or not is_exterior_structure(part):
			continue
		cell_size = cell_size_for(part) # A validated layout has one grid scale.
		for rect in _solid_rects(part):
			for y in range(rect.position.y, rect.end.y):
				if not rows.has(y):
					rows[y] = []
				rows[y].append(Vector2i(rect.position.x, rect.end.x))
	var rectangles: Array[Rect2i] = []
	var previous := {}
	var last_y := 0
	var ys := rows.keys()
	ys.sort()
	for y: int in ys:
		if y != last_y + 1:
			previous.clear()
		var row: Array = rows[y]
		row.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		var current := {}
		var span: Vector2i = row[0]
		for i in range(1, row.size() + 1):
			if i < row.size() and row[i].x <= span.y:
				span.y = maxi(span.y, row[i].y)
				continue
			var index: int = previous.get(span, rectangles.size())
			if index == rectangles.size():
				rectangles.append(Rect2i(span.x, y, span.y - span.x, 1))
			else:
				rectangles[index].size.y += 1
			current[span] = index
			if i < row.size():
				span = row[i]
		previous = current
		last_y = y
	var origin := -Vector2.ONE * CELL * 0.5 - center
	for rect in rectangles:
		shapes.append(_rect_polygon(Rect2((origin + Vector2(rect.position) * cell_size) * scale_factor, Vector2(rect.size) * cell_size * scale_factor)))
	return shapes

static func preset_alpha_polygons(part: Dictionary, center: Vector2, scale_factor: float = 1.0) -> Array[PackedVector2Array]:
	var texture := preset_texture(part)
	var image: Image = texture.diffuse_texture.get_image() if texture is CanvasTexture else texture.get_image()
	var bitmap := BitMap.new()
	var alpha_threshold := 0.5 if part.type == HD_LIGHT_CRUISER or PRESET_ENGINE_LAYOUTS.has(part.type) else 0.1
	bitmap.create_from_image_alpha(image, alpha_threshold)
	var rect := preset_draw_rect(part, center, scale_factor)
	var pixel_scale := rect.size / Vector2(image.get_size())
	var epsilon := clampf(3.0 / pixel_scale.x, 0.5, 6.0)
	var polygons: Array[PackedVector2Array] = []
	for outline in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, image.get_size()), epsilon):
		var polygon := PackedVector2Array()
		for pixel in outline:
			polygon.append(rect.position + pixel * pixel_scale)
		polygons.append(polygon)
	return polygons

static func material_polygons(part: Dictionary, center: Vector2, cell_size: float = 0.0) -> Array[PackedVector2Array]:
	if cell_size == 0.0:
		cell_size = cell_size_for(part)
	if part.type == HD_LIGHT_CRUISER or PRESET_ENGINE_LAYOUTS.has(part.type):
		return preset_alpha_polygons(part, center, cell_size / CELL)
	if PRESET_TEXTURES.has(part.type):
		var rect := preset_draw_rect(part, center, cell_size / CELL)
		var span := rect.size
		var top_left := rect.position
		var points := PackedVector2Array()
		var outline: Array = [Vector2(0.5, 0), Vector2(0.6, 0.05), Vector2(1, 0.8), Vector2(0.9, 0.96), Vector2(0.75, 1), Vector2(0.25, 1), Vector2(0.1, 0.96), Vector2(0, 0.8), Vector2(0.4, 0.05)]
		if part.type == "preset_armoured_starter":
			outline = [Vector2(0.35, 0), Vector2(0.65, 0), Vector2(1, 0.74), Vector2(1, 0.87), Vector2(0.86, 1), Vector2(0.14, 1), Vector2(0, 0.87), Vector2(0, 0.74)]
		for point: Vector2 in outline:
			points.append(top_left + point * span)
		return [points]
	var outline := hull_polygon(part, center, cell_size)
	if not part.has("cutouts") and part.type != CIRCLE_HULL:
		return [outline]
	var origin := Vector2(footprint(part).position) + Vector2.ONE * 0.5
	var sections: Array[PackedVector2Array] = []
	for run in _solid_rects(part):
		var rect := Rect2(center + (Vector2(run.position) - origin) * cell_size, Vector2(run.size) * cell_size)
		var polygon := _rect_polygon(rect)
		if is_full_wedge(part.type) or part.type == LEGACY_CIRCLE_HULL:
			sections.append_array(Geometry2D.intersect_polygons(outline, polygon))
		else:
			sections.append(polygon)
	return sections

static func structural_polygons(part: Dictionary, center: Vector2) -> Array[PackedVector2Array]:
	if part.type in MAIN_ENGINE_TYPES:
		var engine := engine_vertices(part, center)
		if not part.has("cutouts"):
			return [engine]
		var sections: Array[PackedVector2Array] = []
		var cell_size := cell_size_for(part)
		for run in _solid_rects(part):
			var low := center + (Vector2(run.position - footprint(part).position) - Vector2.ONE * 0.5) * cell_size
			sections.append_array(Geometry2D.intersect_polygons(engine, _rect_polygon(Rect2(low, Vector2(run.size) * cell_size))))
		return sections
	if part.type in ["triangle", "wing", "connector"]:
		return [_structural_outline(part, center + mount_position(part) - part_position(part), CELL * 0.47)]
	return material_polygons(part, center)

static func _armour_has_support(panel: Dictionary, exterior: Dictionary) -> bool:
	var panel_shape := hull_polygon(panel, Vector2(footprint(panel).position), 1.0)
	for cell in occupied_cells(panel):
		var support := _exterior_part_at(exterior, cell)
		var kind: String = support.get("type", "")
		if supports_interior(kind) and (kind != LEGACY_CIRCLE_HULL or has_interior_floor(support, cell)):
			continue
		if not is_full_wedge(kind) and kind != "wedge_half":
			return false
		var hull := hull_polygon(support, Vector2(footprint(support).position), 1.0)
		var slope := (hull[2] - hull[1]).normalized()
		var facing := signf(slope.cross(hull[0] - hull[1]))
		var slot := Rect2(Vector2(cell) - Vector2.ONE * 0.5, Vector2.ONE)
		for section in Geometry2D.intersect_polygons(panel_shape, _rect_polygon(slot)):
			for vertex in section:
				if slope.cross(vertex - hull[1]) * facing < -0.0001:
					return false
	return true

static func armour_borders(parts: Array) -> Dictionary:
	var armour_indices: Array[int] = []
	for index in range(parts.size()):
		var part: Dictionary = parts[index]
		if is_armour(part.type):
			armour_indices.append(index)
	if armour_indices.is_empty():
		return {}
	# Bevels only sample neighbours at the panel rim; do not expand the entire hull.
	var occupied := parts.filter(is_exterior_structure)
	var plating := parts.filter(is_armour_overlay)
	var borders := {}
	for index in armour_indices:
		var part: Dictionary = parts[index]
		var neighbours := plating if is_armour_overlay(part) else occupied
		var bevels: Array[Dictionary] = []
		for polygon in material_polygons(part, Vector2(footprint(part).position), 1.0):
			var middle := Vector2.ZERO
			for vertex in polygon:
				middle += vertex
			middle /= polygon.size()
			for vertex_index in range(polygon.size()):
				var start := polygon[vertex_index]
				var end := polygon[(vertex_index + 1) % polygon.size()]
				var delta := end - start
				if delta.length_squared() < 0.000001:
					continue
				var outward := delta.orthogonal().normalized()
				if outward.dot((start + end) * 0.5 - middle) < 0.0:
					outward = -outward
				if absf(delta.x) > 0.00001 and absf(delta.y) > 0.00001:
					_add_armour_bevel(bevels, polygon, start, end, outward)
					continue
				var axis := 0 if absf(delta.x) > 0.00001 else 1
				var direction := Vector2i(outward.round())
				if start[axis] > end[axis]:
					var swap := start
					start = end
					end = swap
				var exposed := start
				var neighbour := Vector2i((start + outward * 0.01 + Vector2.ONE * 0.5).floor())
				for slot in range(floori(start[axis] + 0.50001), ceili(end[axis] + 0.49999)):
					neighbour[axis] = slot
					var cover := Vector2.ZERO
					for other in range(neighbours.size() - 1, -1, -1):
						if occupies(neighbours[other], neighbour):
							cover = _edge_interval(neighbours[other], neighbour, -direction, true)
							break
					var covered_from := maxf(start[axis], slot - 0.5 + cover.x)
					var covered_to := minf(end[axis], slot - 0.5 + cover.y)
					if covered_to - covered_from < 0.00001:
						continue
					var before := start
					before[axis] = covered_from
					_add_armour_bevel(bevels, polygon, exposed, before, outward)
					exposed[axis] = covered_to
				_add_armour_bevel(bevels, polygon, exposed, end, outward)
		borders[index] = bevels
	return borders

static func _add_armour_bevel(bevels: Array[Dictionary], face: PackedVector2Array, start: Vector2, end: Vector2, outward: Vector2) -> void:
	if start.distance_squared_to(end) < 0.000001:
		return
	var lighting := (outward.dot(Vector2(-0.6, -0.8)) + 1.0) * 0.5
	var inner := -outward * (4.0 / 32.0)
	var middle := inner * 0.5
	var rim := PackedVector2Array([start, end, end + middle, start + middle])
	var bevel := PackedVector2Array([start + middle, end + middle, end + inner, start + inner])
	for polygon in Geometry2D.intersect_polygons(face, rim):
		bevels.append({"shape":polygon, "color":Color("414d5b").lerp(Color("738390"), lighting)})
	for polygon in Geometry2D.intersect_polygons(face, bevel):
		bevels.append({"shape":polygon, "color":Color("738390").lerp(Color("c1ccd2"), lighting)})
	var fasteners := floori(start.distance_to(end) / 1.75)
	for index in range(fasteners):
		var position := start.lerp(end, (index + 0.5) / fasteners) - outward * (7.0 / 32.0)
		var socket := Rect2(position - Vector2.ONE * (1.5 / 32.0), Vector2.ONE * (3.0 / 32.0))
		var highlight := Rect2(socket.position, Vector2(2.0, 1.0) / 32.0)
		for polygon in Geometry2D.intersect_polygons(face, _rect_polygon(socket)):
			bevels.append({"shape":polygon, "color":Color("5d6b78")})
		for polygon in Geometry2D.intersect_polygons(face, _rect_polygon(highlight)):
			bevels.append({"shape":polygon, "color":Color("c1ccd2")})

static func draw_armour_border(canvas: CanvasItem, bevels: Array, origin: Vector2, cell_size: float = CELL, alpha: float = 1.0) -> void:
	for bevel in bevels:
		var points := PackedVector2Array()
		for vertex in bevel.shape:
			points.append(origin + vertex * cell_size)
		var color: Color = bevel.color
		color.a = alpha
		canvas.draw_colored_polygon(points, color)

static func _material_units(part: Dictionary) -> float:
	if not can_stretch(part.type):
		return 1.0
	var area := footprint(part).get_area()
	var factor := pow(cell_size_for(part) / CELL, 2.0)
	var cutouts: Dictionary = part.get("cutouts", {})
	if part.type == CIRCLE_HULL:
		var cells := 0
		for runs in occupied_rows(part).values():
			for span: Vector2i in runs:
				cells += span.y - span.x
		return cells * factor
	if cutouts.is_empty() and part.type not in ["retro_wedge", "window_wedge", "light_wedge", LEGACY_CIRCLE_HULL]:
		return float(area) * factor
	if not is_full_wedge(part.type) and part.type != LEGACY_CIRCLE_HULL:
		return float(area - cutouts.size()) * factor
	# Round hull and windows use their actual area; wedge hull units use half a cell.
	var twice_area := 0.0
	for polygon in material_polygons(part, Vector2.ZERO, 1.0):
		var cross_sum := 0.0
		for i in range(polygon.size()):
			cross_sum += polygon[i].cross(polygon[(i + 1) % polygon.size()])
		twice_area += absf(cross_sum)
	return twice_area * factor * (0.5 if part.type in ["window_wedge", "light_wedge", LEGACY_CIRCLE_HULL] else 1.0)

static func _texture_clips(part: Dictionary, pose: Transform2D) -> Array[Rect2]:
	if not part.has("cutouts"):
		return [Rect2(Vector2.ZERO, Vector2.ONE)]
	var area := footprint(part)
	var span := Vector2(area.size)
	var inverse := pose.affine_inverse()
	var clips: Array[Rect2] = []
	for run in _solid_rects(part):
		var low := Vector2(run.position - area.position) / span
		var high := Vector2(run.end - area.position) / span
		var a := (inverse * (low * 2.0 - Vector2.ONE) + Vector2.ONE) * 0.5
		var b := (inverse * (high * 2.0 - Vector2.ONE) + Vector2.ONE) * 0.5
		clips.append(Rect2(a.min(b), (b - a).abs()))
	return clips

static func _draw_textured_region(canvas: CanvasItem, texture: Texture2D, center: Vector2, half_size: Vector2, pose: Transform2D, region: Rect2, uv_region: Rect2, color: Color, clips: Array[Rect2]) -> void:
	for clip in clips:
		var visible := region.intersection(clip)
		if visible.size.x <= 0.000001 or visible.size.y <= 0.000001:
			continue
		var corners := PackedVector2Array()
		var uv := PackedVector2Array()
		for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			var point: Vector2 = visible.position + visible.size * corner
			corners.append(center + (pose * (point * 2.0 - Vector2.ONE)) * half_size)
			uv.append(uv_region.position + (point - region.position) / region.size * uv_region.size)
		canvas.draw_polygon(corners, PackedColorArray([color]), uv, texture)

static func _cell_paint_ratio(part: Dictionary, value: String) -> Color:
	var paint := Color(value)
	var base := Color(part.paint) if part.has("paint") else HULL_BASE_COLOR
	return Color(paint.r / maxf(base.r, 0.0001), paint.g / maxf(base.g, 0.0001), paint.b / maxf(base.b, 0.0001), 1.0)

static func _draw_hull_material(canvas: CanvasItem, part: Dictionary, center: Vector2, cell_size: float, color: Color, bevel_slope: bool) -> void:
	var face := HULL_BASE_COLOR if bevel_slope else ARMOUR_FACE_COLOR
	var outline := hull_polygon(part, center, cell_size) if bevel_slope else PackedVector2Array()
	var slope := (outline[2] - outline[1]).normalized() if bevel_slope else Vector2.ZERO
	for polygon in material_polygons(part, center, cell_size):
		canvas.draw_colored_polygon(polygon, face * color)
		for key in part.get("cell_paints", {}):
			var axes: PackedStringArray = key.split(",")
			var offset := Vector2(int(axes[0]), int(axes[1]))
			var rect := Rect2(center + (offset - Vector2.ONE * 0.5) * cell_size, Vector2.ONE * cell_size)
			for section in Geometry2D.intersect_polygons(polygon, _rect_polygon(rect)):
				canvas.draw_colored_polygon(section, face * color * _cell_paint_ratio(part, part.cell_paints[key]))
		if not bevel_slope:
			continue
		for i in range(polygon.size()):
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			if absf(slope.cross(a - outline[1])) < 0.01 and absf(slope.cross(b - outline[1])) < 0.01:
				canvas.draw_line(a, b, Color("6e7d83") * color, maxf(cell_size / 32.0, 1.0), true)

static func machine_gun_muzzle_offset(barrel: int, turret_angle: float, scale_factor: float = 1.0, is_long: bool = false, is_retro: bool = false) -> Vector2:
	var muzzle: Vector2 = MACHINE_GUN_MUZZLES[barrel]
	if is_long:
		muzzle = Vector2(-4.5 if barrel == 0 else 4.5, -47.0)
	elif is_retro:
		muzzle = Vector2(-4.8 if barrel == 0 else 4.8, -41.2)
	return muzzle.rotated(turret_angle) * (CELL * scale_factor / 32.0)

static func _draw_turret_sprite(canvas: CanvasItem, texture: Texture2D, center: Vector2, turret_angle: float, pixel_scale: float, pivot: Vector2, color: Color, source := Rect2()) -> void:
	var corners := PackedVector2Array()
	var texture_size := texture.get_size()
	if not source.has_area():
		source = Rect2(Vector2.ZERO, texture_size)
	var size := source.size
	var uv := PackedVector2Array()
	for point in [Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]:
		corners.append(center + ((point - pivot) * pixel_scale).rotated(turret_angle))
		uv.append((source.position + point) / texture_size)
	canvas.draw_polygon(corners, PackedColorArray([color]), uv, texture)

static func cruiser_laser_muzzle_offset(mount: Dictionary, barrel: int, turret_angle: float, recoil: float) -> Vector2:
	var muzzle: Vector2 = CRUISER_TURRET_LAYOUTS[mount.type].muzzles[barrel] * mount.pixel_scale
	muzzle.y += recoil
	return muzzle.rotated(turret_angle)

static func draw_cruiser_turret(canvas: CanvasItem, mount: Dictionary, angle: float, fired_barrel: int, recoil: float) -> void:
	var kind: String = mount.type
	var layout: Dictionary = CRUISER_TURRET_LAYOUTS[kind]
	if not cruiser_turret_textures.has(kind):
		var atlas := CanvasTexture.new()
		atlas.diffuse_texture = layout.atlas
		atlas.texture_filter = layout.filter
		cruiser_turret_textures[kind] = atlas
	var texture: CanvasTexture = cruiser_turret_textures[kind]
	var pixel_scale: float = mount.pixel_scale
	var center: Vector2 = mount.local_position
	var row_offset := Vector2(0, mount.cruiser_index * layout.stride)
	for barrel in range(2):
		var source: Rect2 = layout.barrels[barrel]
		var pivot: Vector2 = layout.pivot - source.position
		if barrel == fired_barrel:
			pivot.y -= recoil / pixel_scale
		source.position += row_offset
		_draw_turret_sprite(canvas, texture, center, angle, pixel_scale, pivot, Color.WHITE, source)
	var housing: Rect2 = layout.housing
	var housing_pivot: Vector2 = layout.pivot - housing.position
	housing.position += row_offset
	_draw_turret_sprite(canvas, texture, center, angle, pixel_scale, housing_pivot, Color.WHITE, housing)

static func navigation_light_brightness(time: float) -> float:
	var phase := fposmod(time, 2.4) / 2.4
	return smoothstep(0.0, 0.20, phase) * (1.0 - smoothstep(0.42, 0.65, phase))

static func draw_mounted_turret(canvas: CanvasItem, turret: String, center: Vector2, scale_factor: float = 1.0, alpha: float = 1.0, tint: Color = Color.WHITE, turret_angle: float = 0.0, recoil: float = 0.0) -> void:
	var sprite_color := Color(tint.r, tint.g, tint.b, alpha * tint.a)
	var pixel_scale := CELL * scale_factor / 32.0
	match turret:
		"miner":
			_draw_turret_sprite(canvas, MINING_TURRET_TEXTURE, center, turret_angle, pixel_scale, Vector2(16, 20), sprite_color)
		"retro_machine_gun":
			var size := RETRO_MACHINE_GUN_TEXTURE.get_size()
			_draw_turret_sprite(canvas, RETRO_MACHINE_GUN_TEXTURE, center, turret_angle, CELL * scale_factor / size.x, Vector2(size.x * 0.5, size.y * 0.755), sprite_color)
		"machine_gun":
			_draw_turret_sprite(canvas, MACHINE_GUN_TEXTURE, center, turret_angle, pixel_scale, Vector2(16, 16), sprite_color)
		"long_machine_gun":
			_draw_turret_sprite(canvas, LONG_MACHINE_GUN_TEXTURE, center, turret_angle, pixel_scale, Vector2(16, 48), sprite_color)
		"laser":
			var half := CELL * 0.47 * scale_factor
			var direction := Vector2.UP.rotated(turret_angle)
			var turret_color := Color(0.82, 0.43, 0.34, alpha * tint.a)
			canvas.draw_line(center, center + direction * half * 0.95, Color(0.1, 0.14, 0.17, alpha * tint.a), 7.0 * scale_factor, true)
			canvas.draw_line(center, center + direction * half * 0.95, turret_color, 3.5 * scale_factor, true)
			canvas.draw_circle(center, half * 0.38, turret_color)
		"missile", "railgun":
			var forward := Vector2.UP.rotated(turret_angle) * scale_factor
			var side := forward.orthogonal()
			var dark := Color("202b36") * sprite_color
			var steel := Color("8896a8") * sprite_color
			canvas.draw_circle(center, 9.0 * scale_factor, dark, true, -1.0, true)
			var receiver := center - forward * recoil
			if turret == "missile":
				var muzzle := receiver + forward * ROCKET_MUZZLE_OFFSET
				canvas.draw_line(receiver - forward * 7.0, muzzle, dark, 16.0 * scale_factor, true)
				canvas.draw_line(receiver - forward * 5.0, muzzle - forward * 2.0, steel, 12.0 * scale_factor, true)
				for tube: float in [-1.0, 1.0]:
					var offset := side * 3.0 * tube
					canvas.draw_line(receiver + offset, muzzle + offset, dark, 3.0 * scale_factor, true)
					canvas.draw_circle(muzzle - forward * 2.0 + offset, 1.2 * scale_factor, Color("f2a25d") * sprite_color)
			else:
				var muzzle := receiver + forward * RAILGUN_MUZZLE_OFFSET
				canvas.draw_line(receiver - forward * 7.0, receiver + forward * 9.0, steel, 13.0 * scale_factor, true)
				for rail: float in [-1.0, 1.0]:
					var offset := side * 3.2 * rail
					canvas.draw_line(receiver + offset, muzzle + offset, dark, 5.0 * scale_factor, true)
					canvas.draw_line(receiver + forward * 4.0 + offset, muzzle + offset, Color("ab98ed") * sprite_color, 2.0 * scale_factor, true)

static func _structural_outline(part: Dictionary, center: Vector2, half: float) -> PackedVector2Array:
	var angle := float(int(part.get("rotation", 0)) % 4) * PI / 2.0
	var raw := [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]
	match part.type:
		"triangle":
			raw = [Vector2(0,-1), Vector2(1,1), Vector2(-1,1)]
		"wedge":
			raw = [Vector2(-1,-1), Vector2(1,1), Vector2(-1,1)]
		"wing":
			raw = [Vector2(-0.8,-0.55), Vector2(0.9,-1), Vector2(0.35,1), Vector2(-0.8,0.75)]
		"connector":
			raw = [Vector2(-0.5,-1), Vector2(0.5,-1), Vector2(0.5,1), Vector2(-0.5,1)]
	var points := PackedVector2Array()
	for point: Vector2 in raw:
		var local_point := point
		if part.get("flip_x", false):
			local_point.x = -local_point.x
		points.append(center + (local_point * half).rotated(angle))
	return points

const TILED_HULL_TYPES := ["retro_plain", "retro_wedge", CIRCLE_HULL, LEGACY_CIRCLE_HULL]
const HULL_PANELS := preload("res://scripts/hull_panels.gd")
const TRIANGLE_PAINTS := "triangle_paints"
const PAINT_REGIONS := preload("res://scripts/hull_paint_regions.gd")

static func can_triangle_paint(part: Dictionary) -> bool:
	return part.get("fine_grid", false) and part.type in TILED_HULL_TYPES and is_exterior_structure(part)

static func _valid_triangle_paint(part: Dictionary) -> bool:
	var tiles: Variant = part[TRIANGLE_PAINTS]
	if not can_triangle_paint(part) or not tiles is Dictionary or tiles.size() > footprint(part).get_area():
		return false
	var origin := footprint(part).position
	for key in tiles:
		if not key is String:
			return false
		var axes: PackedStringArray = key.split(",")
		if axes.size() != 2 or not axes[0].is_valid_int() or not axes[1].is_valid_int():
			return false
		var offset := Vector2i(int(axes[0]), int(axes[1]))
		if key != _block_key(offset) or not occupies(part, origin + offset):
			return false
		if not PAINT_REGIONS.valid(tiles[key]):
			return false
	return true

static func _clear_triangle_paint(part: Dictionary, key: String) -> void:
	if part.has(TRIANGLE_PAINTS):
		part[TRIANGLE_PAINTS].erase(key)
		if part[TRIANGLE_PAINTS].is_empty():
			part.erase(TRIANGLE_PAINTS)

## Each side of a cell owns the quarter touching that side (top/right/bottom/left).
## A right-angle corner covers two quarters, so different diagonals can overlap cleanly.
static func paint_triangle(part: Dictionary, cell: Vector2i, corner: int, colour: String) -> void:
	var key := _block_key(cell - footprint(part).position)
	var tile: Variant = part.get(TRIANGLE_PAINTS, {}).get(key, ["", "", "", ""])
	if tile is Dictionary:
		var shape := triangle_brush_polygon(Rect2(0, 0, 1, 1), corner)
		var direction := (shape[2] - shape[1]).normalized()
		part[TRIANGLE_PAINTS][key] = PAINT_REGIONS.stamp(tile, direction, direction.cross(-shape[1]), colour)
		return
	var quarters: Array = tile
	quarters[posmod(corner - 1, 4)] = colour
	quarters[corner] = colour
	if quarters == ["", "", "", ""]:
		_clear_triangle_paint(part, key)
	else:
		if not part.has(TRIANGLE_PAINTS):
			part[TRIANGLE_PAINTS] = {}
		part[TRIANGLE_PAINTS][key] = quarters

static func paint_square(part: Dictionary, area: Rect2i, cell: Vector2i, colour: String) -> void:
	var key := _block_key(cell - area.position)
	_clear_triangle_paint(part, key)
	if area.get_area() == 1:
		part.erase("cell_paints")
		if colour.is_empty():
			part.erase("paint")
		else:
			part.paint = colour
	elif colour.is_empty():
		part.get("cell_paints", {}).erase(key)
	else:
		if not part.has("cell_paints"):
			part.cell_paints = {}
		part.cell_paints[key] = colour

static func paint_triangle_area(part: Dictionary, bounds: Rect2i, corner: int, colour: String) -> bool:
	var area := footprint(part)
	var overlap := area.intersection(bounds)
	if not overlap.has_area():
		return false
	var shape := triangle_brush_polygon(Rect2(bounds), corner)
	# Hull placement snaps to whole slots. Classify cells with the exact
	# grid-span cross product before normalizing for sub-cell polygon clipping.
	var span := shape[2] - shape[1]
	var length := span.length()
	var direction := span / length
	var edge_x := -span.y
	var edge_y := span.x
	var low := minf(0.0, edge_x) + minf(0.0, edge_y)
	var high := maxf(0.0, edge_x) + maxf(0.0, edge_y)
	var changed := false
	var rows := occupied_rows(part)
	for y in range(overlap.position.y, overlap.end.y):
		for run: Vector2i in rows.get(y, []):
			for x in range(maxi(run.x, overlap.position.x), mini(run.y, overlap.end.x)):
				var cell := Vector2i(x, y)
				var relative_start := shape[1] - Vector2(cell)
				var distance := span.cross(-relative_start)
				if distance + high <= 0.0:
					continue
				if distance + low >= 0.0:
					paint_square(part, area, cell, colour)
				else:
					var key := _block_key(cell - area.position)
					if not part.has(TRIANGLE_PAINTS):
						part[TRIANGLE_PAINTS] = {}
					var older: Variant = part[TRIANGLE_PAINTS].get(key)
					part[TRIANGLE_PAINTS][key] = PAINT_REGIONS.stamp(older, direction, distance / length, colour)
				changed = true
	return changed

static func triangle_brush_polygon(rect: Rect2, corner: int) -> PackedVector2Array:
	var corners := _rect_polygon(rect)
	return PackedVector2Array([corners[corner], corners[(corner + 1) % 4], corners[posmod(corner - 1, 4)]])

static func _append_painted_tile(result: Array[Dictionary], tile: Variant, rect: Rect2, outline: PackedVector2Array, origin: Vector2, rotation: Transform2D, flip: bool, cell_size: float, base: Color) -> void:
	for region in PAINT_REGIONS.regions(tile):
		var vertices := PackedVector2Array()
		for point: Vector2 in region.polygon:
			vertices.append(rect.position + point * rect.size)
		var shade: String = region.colour
		_append_clipped_tile(result, vertices, outline, origin, rotation, flip, cell_size, base if shade.is_empty() else Color(shade))

# Whole panels share a repeating tile UV grid, including across cutouts and paint.
static func _hull_tile_surfaces(part: Dictionary, center: Vector2, cell_size: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var kind: String = part.type
	var shaped := kind == "retro_wedge" or kind == LEGACY_CIRCLE_HULL
	var outline := hull_polygon(part, center, cell_size) if shaped else PackedVector2Array()
	var origin := footprint(part).position
	var tile_origin := center - Vector2.ONE * cell_size * 0.5
	var rotation := Transform2D(-int(part.rotation) * PI / 2.0, Vector2.ZERO) if kind != "retro_wedge" else Transform2D.IDENTITY
	var flip: bool = kind != "retro_wedge" and part.get("flip_x", false)
	var paint: String = part.get("paint", "")
	var color := Color(0.70, 0.70, 0.70) if paint.is_empty() else Color(paint)
	var paints: Dictionary = part.get("cell_paints", {})
	var triangles: Dictionary = part.get(TRIANGLE_PAINTS, {})
	if shaped and not part.has("cutouts") and paints.is_empty() and triangles.is_empty():
		_append_tile_surface(result, outline, tile_origin, rotation, flip, cell_size, color)
		return result
	for run in _solid_rects(part, true):
		var tile_rect := Rect2(tile_origin + Vector2(run.position - origin) * cell_size, Vector2(run.size) * cell_size)
		_append_tile_rect(result, tile_rect, outline, tile_origin, rotation, flip, cell_size, color)
	for key: String in paints:
		if triangles.has(key):
			continue
		var axes := key.split(",")
		var offset := Vector2(int(axes[0]), int(axes[1]))
		_append_tile_rect(result, Rect2(tile_origin + offset * cell_size, Vector2.ONE * cell_size), outline, tile_origin, rotation, flip, cell_size, Color(paints[key]))
	for key: String in triangles:
		var axes := key.split(",")
		var offset := Vector2(int(axes[0]), int(axes[1]))
		var rect := Rect2(tile_origin + offset * cell_size, Vector2.ONE * cell_size)
		var base := Color(paints[key]) if paints.has(key) else color
		_append_painted_tile(result, triangles[key], rect, outline, tile_origin, rotation, flip, cell_size, base)
	return result

static func _append_tile_rect(result: Array[Dictionary], rect: Rect2, outline: PackedVector2Array, origin: Vector2, rotation: Transform2D, flip: bool, cell_size: float, color: Color) -> void:
	_append_clipped_tile(result, _rect_polygon(rect), outline, origin, rotation, flip, cell_size, color)

static func _append_clipped_tile(result: Array[Dictionary], polygon: PackedVector2Array, outline: PackedVector2Array, origin: Vector2, rotation: Transform2D, flip: bool, cell_size: float, color: Color) -> void:
	if outline.is_empty():
		_append_tile_surface(result, polygon, origin, rotation, flip, cell_size, color)
	else:
		for section in Geometry2D.intersect_polygons(outline, polygon):
			_append_tile_surface(result, section, origin, rotation, flip, cell_size, color)

static func _append_tile_surface(result: Array[Dictionary], polygon: PackedVector2Array, origin: Vector2, rotation: Transform2D, flip: bool, cell_size: float, color: Color) -> void:
	var uv := PackedVector2Array()
	for vertex in polygon:
		var coord := rotation * ((vertex - origin) / cell_size - Vector2.ONE * 0.5)
		if flip:
			coord.x = -coord.x
		uv.append(coord + Vector2.ONE * 0.5)
	result.append({"vertices":polygon, "uv":uv, "color":color})

static func tiled_hull_mesh(parts: Array, center: Vector2, scale_factor: float = 1.0, panel_seed := -1, panel_style: int = HULL_PANELS.Style.STAGGERED) -> ArrayMesh:
	if panel_seed < 0:
		panel_seed = HULL_PANELS.design_seed(parts)
		panel_style = HULL_PANELS.design_style(parts)
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Dictionary in parts:
		if part.type not in TILED_HULL_TYPES or not is_exterior_structure(part):
			continue
		for surface in _hull_tile_surfaces(part, (part_position(part) - center) * scale_factor, cell_size_for(part) * scale_factor):
			var first := vertices.size()
			vertices.append_array(surface.vertices)
			if panel_seed == 0:
				uvs.append_array(surface.uv)
			else:
				# Undo the view transform: the pattern is anchored to the blueprint,
				# not the bounds, the part's edge, or the camera.
				uvs.append_array(_panel_uvs(surface.vertices, Vector2.ZERO, center, scale_factor))
			var count: int = surface.vertices.size()
			for i in range(count):
				colors.append(surface.color)
			# Each piece is a convex hull clipped against a rectangular run.
			for i in range(1, count - 1):
				indices.append(first)
				indices.append(first + i)
				indices.append(first + i + 1)
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if panel_seed > 0:
		mesh.set_meta(&"panel_texture", HULL_PANELS.texture(panel_seed, panel_style))
	return mesh

static func hull_mesh_texture(mesh: ArrayMesh) -> Texture2D:
	return mesh.get_meta(&"panel_texture", HULL_TEXTURES.retro_plain)

static func _panel_uvs(vertices: PackedVector2Array, anchor: Vector2, world_anchor: Vector2, scale_factor: float) -> PackedVector2Array:
	var uvs := PackedVector2Array()
	var origin := world_anchor + Vector2.ONE * (CELL * 0.5)
	for vertex in vertices:
		var point := (vertex - anchor) / scale_factor + origin
		# Texture rows run along U; map that axis from bow to stern (blueprint Y).
		uvs.append(Vector2(point.y, point.x) / (FINE_CELL * HULL_PANELS.PERIOD))
	return uvs

static func draw_builder_part(canvas: CanvasItem, part: Dictionary, center: Vector2, scale_factor: float, clip: Rect2, alpha: float = 1.0, glass: Dictionary = {}, panel_seed := 0, panel_style: int = HULL_PANELS.Style.STAGGERED) -> void:
	var cell_size := cell_size_for(part) * scale_factor
	var rect := Rect2(center - Vector2.ONE * cell_size * 0.5, Vector2(footprint(part).size) * cell_size)
	if is_exterior_structure(part) and part.type not in MAIN_ENGINE_TYPES and not rect.grow(cell_size).intersects(clip):
		return
	draw_part(canvas, part, center, scale_factor, alpha, Color.WHITE, 1.0, false, glass, panel_seed, panel_style)
	if part.type in LIGHT_TYPES:
		draw_light_art(canvas, _light_art(part, center, scale_factor), light_phase(Time.get_ticks_msec() / 1000.0), alpha)

## A blink is on for half of a one-second cycle.
static func light_phase(seconds: float) -> bool:
	return fposmod(seconds, 1.0) < 0.5

static func has_blinking_lights(parts: Array) -> bool:
	return parts.any(func(part: Dictionary) -> bool: return part.type in LIGHT_TYPES and part.get("light_blinks", false))

static func ship_light_art(parts: Array, ship_center: Vector2, scale_factor: float) -> Array[Dictionary]:
	var lights: Array[Dictionary] = []
	for part: Dictionary in parts:
		if part.type in LIGHT_TYPES:
			lights.append(_light_art(part, (part_position(part) - ship_center) * scale_factor, scale_factor))
	return lights

static func _light_art(part: Dictionary, center: Vector2, scale_factor: float) -> Dictionary:
	var cell_size := cell_size_for(part) * scale_factor
	var polygons := material_polygons(part, center, cell_size)
	var halos: Array[Rect2] = []
	for polygon in polygons:
		var centroid := Vector2.ZERO
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for point in polygon:
			centroid += point
			bounds = bounds.expand(point)
		centroid /= polygon.size()
		var halo_size := bounds.size + Vector2.ONE * cell_size * 2.0
		halos.append(Rect2(centroid - halo_size * 0.5, halo_size))
	return {"faces": polygons, "halos": halos, "colour": Color(part.get("light_colour", DEFAULT_LIGHT_COLOUR)),
		"blinks": part.get("light_blinks", false)}

static func draw_ship_lights(canvas: CanvasItem, lights: Array, seconds: float) -> void:
	if lights.is_empty():
		return
	var phase := light_phase(seconds)
	for light in lights:
		draw_light_art(canvas, light, phase)

static func draw_light_art(canvas: CanvasItem, light: Dictionary, phase: bool, alpha := 1.0) -> void:
	if light.blinks and not phase:
		return
	if light_halo == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
		light_halo = GradientTexture2D.new()
		light_halo.gradient = gradient
		light_halo.fill = GradientTexture2D.FILL_RADIAL
		light_halo.fill_from = Vector2(0.5, 0.5)
		light_halo.fill_to = Vector2(1.0, 0.5)
	var colour: Color = light.colour
	for rect: Rect2 in light.halos:
		canvas.draw_texture_rect(light_halo, rect, false, Color(colour, 0.48 * alpha))
	for polygon: PackedVector2Array in light.faces:
		canvas.draw_colored_polygon(polygon, Color(colour.lerp(Color.WHITE, 0.18), alpha))

static func _draw_neutral_hull(canvas: CanvasItem, part: Dictionary, center: Vector2, cell_size: float, tint: Color) -> void:
	var area := footprint(part)
	var origin := area.position
	var angled: bool = part.type == "retro_wedge"
	var round_hull: bool = part.type == LEGACY_CIRCLE_HULL
	var outline := hull_polygon(part, center, cell_size) if angled or round_hull else PackedVector2Array()
	var rotation := Transform2D(-int(part.get("rotation", 0)) * PI / 2.0, Vector2.ZERO) if not angled else Transform2D.IDENTITY
	var flip: bool = not angled and part.get("flip_x", false)
	var texture: Texture2D = HULL_TEXTURES.retro_plain
	var triangles: Dictionary = part.get(TRIANGLE_PAINTS, {})
	for cell in occupied_cells(part):
		var tile_origin := center + (Vector2(cell - origin) - Vector2.ONE * 0.5) * cell_size
		var rect := Rect2(tile_origin, Vector2.ONE * cell_size)
		var clip := outline if angled or (round_hull and not _circle_covers_cell(area, cell)) else PackedVector2Array()
		var key := _block_key(cell - origin)
		var paint: String = part.get("cell_paints", {}).get(key, part.get("paint", ""))
		var base := Color(0.70, 0.70, 0.70) if paint.is_empty() else Color(paint)
		var surfaces: Array[Dictionary] = []
		if triangles.has(key):
			_append_painted_tile(surfaces, triangles[key], rect, clip, tile_origin, rotation, flip, cell_size, base)
		else:
			_append_tile_rect(surfaces, rect, clip, tile_origin, rotation, flip, cell_size, base)
		for surface in surfaces:
			canvas.draw_polygon(surface.vertices, PackedColorArray([surface.color * tint]), surface.uv, texture)

static func _window_rim_key(pane: Dictionary) -> Vector4i:
	var origin := footprint(pane).position
	var corner := _wedge_corner(pane) if pane.type == "window_wedge" else Vector2i.ZERO
	return Vector4i(origin.x, origin.y, corner.x, corner.y)

static func window_render_context(parts: Array) -> Dictionary:
	var panes := parts.filter(func(part: Dictionary) -> bool: return part.type in WINDOW_TYPES)
	if panes.is_empty():
		return {}
	var lines := {}
	var reflection_area := Rect2(part_position(panes[0]), Vector2.ZERO)
	var first_point := true
	for pane: Dictionary in panes:
		var owner := _window_rim_key(pane)
		for polygon in material_polygons(pane, part_position(pane)):
			for i in range(polygon.size()):
				var a := polygon[i]
				var b := polygon[(i + 1) % polygon.size()]
				reflection_area = Rect2(a, Vector2.ZERO) if first_point else reflection_area.expand(a)
				first_point = false
				if a.is_equal_approx(b):
					continue
				var axis := (b - a).normalized()
				if axis.x < 0.0 or (is_zero_approx(axis.x) and axis.y < 0.0):
					axis = -axis
					var swap := a
					a = b
					b = swap
				var line := Vector3i(roundi(axis.x * 100000.0), roundi(axis.y * 100000.0), roundi(axis.orthogonal().dot(a) * 1000.0))
				if not lines.has(line):
					lines[line] = []
				lines[line].append({"owner":owner, "a":a, "b":b, "axis":axis})
	# Sweep collinear spans. A stretch covered by two panes is a join, even if
	# only part of a window side meets its neighbour (or a cutout splits it).
	var rims := {}
	for edges: Array in lines.values():
		var axis: Vector2 = edges[0].axis
		var events: Array[Vector3i] = []
		for i in range(edges.size()):
			events.append(Vector3i(roundi(axis.dot(edges[i].a) * 1000.0), i, 1))
			events.append(Vector3i(roundi(axis.dot(edges[i].b) * 1000.0), i, 0))
		events.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.x < b.x)
		var active := {}
		var previous := events[0].x
		for event in events:
			if event.x > previous and active.size() == 1:
				var edge: Dictionary = edges[active.keys()[0]]
				var anchor: Vector2 = edge.a
				var offset := axis.dot(anchor)
				var owner: Vector4i = edge.owner
				if not rims.has(owner):
					rims[owner] = PackedVector2Array()
				var points: PackedVector2Array = rims[owner]
				points.append(anchor + axis * (previous / 1000.0 - offset))
				points.append(anchor + axis * (event.x / 1000.0 - offset))
				rims[owner] = points
			if event.z == 1:
				active[event.y] = true
			else:
				active.erase(event.y)
			previous = event.x
	return {"area":reflection_area, "rims":rims, "interior":parts.filter(is_interior)}

static func _draw_cargo_bay_face(canvas: CanvasItem, part: Dictionary, patch: PackedVector2Array, origin: Vector2, cell_size: float, tint: Color) -> void:
	if cargo_bay_texture == null:
		cargo_bay_texture = CanvasTexture.new()
		cargo_bay_texture.diffuse_texture = CARGO_TEXTURES.cargo_interior
		cargo_bay_texture.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	# Each equipment cell keeps a complete set of racks instead of stretching the artwork.
	var bay_size := cell_size * (HULL_SUBDIVISIONS if part.get("fine_grid", false) else 1)
	var pose := Transform2D(int(part.get("rotation", 0)) * PI / 2.0, Vector2(-1 if part.get("flip_x", false) else 1, 1), 0.0, Vector2.ZERO)
	var inverse := pose.affine_inverse()
	var uv := PackedVector2Array()
	for vertex in patch:
		uv.append(inverse * ((vertex - origin) / bay_size - Vector2.ONE * 0.5) + Vector2.ONE * 0.5)
	canvas.draw_polygon(patch, PackedColorArray([tint]), uv, cargo_bay_texture)

static func _draw_window(canvas: CanvasItem, part: Dictionary, center: Vector2, cell_size: float, tint: Color, context: Dictionary) -> void:
	if context.is_empty():
		context = window_render_context([part])
	var world_origin := part_position(part)
	var scale_factor := cell_size / cell_size_for(part)
	var reflection_area: Rect2 = context.area
	var reflection_size := reflection_area.size.max(Vector2.ONE)
	var interior: Array = context.interior
	var area := footprint(part)
	var glass := Rect2(center - Vector2.ONE * cell_size * 0.5, Vector2(area.size) * cell_size)
	var deck_colour := Color("142a36") * tint
	var frame_colour := Color("78b8cf") * tint
	for polygon in material_polygons(part, center, cell_size):
		canvas.draw_colored_polygon(polygon, deck_colour)
		for module: Dictionary in interior:
			var module_area := footprint(module)
			if not area.intersects(module_area):
				continue
			var texture: Texture2D = SYSTEM_TEXTURES.get(module.type, CARGO_TEXTURES.get(module.type))
			if texture == null:
				continue
			var rect := Rect2(glass.position + Vector2(module_area.position - area.position) * cell_size, Vector2(module_area.size) * cell_size)
			if module.type == "cargo_interior":
				for surface in material_polygons(module, rect.position + Vector2.ONE * cell_size * 0.5, cell_size):
					for patch in Geometry2D.intersect_polygons(polygon, surface):
						_draw_cargo_bay_face(canvas, module, patch, rect.position, cell_size, Color(0.55, 0.77, 0.88, 0.9) * tint)
				continue
			for patch in Geometry2D.intersect_polygons(polygon, _rect_polygon(rect)):
				var uv := PackedVector2Array()
				for vertex in patch:
					var coord := (vertex - rect.position) / rect.size
					if int(module.rotation) == 2:
						coord = Vector2.ONE - coord
					if module.get("flip_x", false):
						coord.x = 1.0 - coord.x
					uv.append(coord)
				canvas.draw_polygon(patch, PackedColorArray([Color(0.55, 0.77, 0.88, 0.9) * tint]), uv, texture)
		var reflections := PackedVector2Array()
		for vertex in polygon:
			var world_point := world_origin + (vertex - center) / scale_factor
			reflections.append((world_point - reflection_area.position) / reflection_size)
		canvas.draw_polygon(polygon, PackedColorArray([tint]), reflections, WINDOW_GLASS)
	var rim: PackedVector2Array = context.rims.get(_window_rim_key(part), PackedVector2Array())
	if not rim.is_empty():
		var projected := PackedVector2Array()
		for point in rim:
			projected.append(center + (point - world_origin) * scale_factor)
		canvas.draw_multiline(projected, frame_colour, maxf(0.35, cell_size * 0.075), true)

static func draw_part(canvas: CanvasItem, part: Dictionary, center: Vector2, scale_factor: float = 1.0, alpha: float = 1.0, tint: Color = Color.WHITE, navigation_light_level: float = 1.0, separate_turrets: bool = false, window_context: Dictionary = {}, panel_seed := 0, panel_style: int = HULL_PANELS.Style.STAGGERED) -> void:
	_draw_part_base(canvas, part, center, scale_factor, alpha, tint, navigation_light_level, separate_turrets, window_context, panel_seed, panel_style)
	if part.has(DECAL_PIXELS.FIELD):
		draw_decals(canvas, part, center, scale_factor, alpha, tint)

static func _draw_part_base(canvas: CanvasItem, part: Dictionary, center: Vector2, scale_factor: float, alpha: float, tint: Color, navigation_light_level: float, separate_turrets: bool, window_context: Dictionary, panel_seed: int, panel_style: int) -> void:
	var kind: String = part.type
	if PRESET_TEXTURES.has(kind):
		var texture: Texture2D = preset_texture(part)
		if separate_turrets and kind == HD_LIGHT_CRUISER:
			texture = HD_CRUISER_HULL
		canvas.draw_texture_rect(texture, preset_draw_rect(part, center, scale_factor), false, Color(tint.r, tint.g, tint.b, alpha * tint.a))
		return
	var cell_size := cell_size_for(part) * scale_factor
	if kind in LIGHT_TYPES:
		for polygon in material_polygons(part, center, cell_size):
			canvas.draw_colored_polygon(polygon, Color("26303d") * Color(tint, tint.a * alpha))
		return
	if kind in WINDOW_TYPES:
		_draw_window(canvas, part, center, cell_size, Color(tint.r, tint.g, tint.b, alpha * tint.a), window_context)
		return
	if kind == "cargo_interior":
		var origin := center - Vector2.ONE * cell_size * 0.5
		for surface in material_polygons(part, center, cell_size):
			_draw_cargo_bay_face(canvas, part, surface, origin, cell_size, Color(tint, tint.a * alpha))
		return
	if kind in TILED_HULL_TYPES:
		var color := Color(tint.r, tint.g, tint.b, alpha * tint.a)
		if canvas.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED:
			var texture: Texture2D = HULL_PANELS.texture(panel_seed, panel_style) if panel_seed > 0 else HULL_TEXTURES.retro_plain
			for surface in _hull_tile_surfaces(part, center, cell_size):
				var uv: PackedVector2Array = surface.uv if panel_seed == 0 else _panel_uvs(surface.vertices, center, part_position(part), scale_factor)
				canvas.draw_polygon(surface.vertices, PackedColorArray([surface.color * color]), uv, texture)
		else:
			_draw_neutral_hull(canvas, part, center, cell_size, color)
		return
	if part.has("paint") and can_paint(kind):
		var paint := Color(str(part.paint))
		tint = Color(tint.r * paint.r / HULL_BASE_COLOR.r, tint.g * paint.g / HULL_BASE_COLOR.g, tint.b * paint.b / HULL_BASE_COLOR.b, tint.a)
	var bevel_slope := kind == "wedge_half" or (kind == "wedge" and footprint(part).size != Vector2i.ONE)
	if bevel_slope or is_armour(kind):
		_draw_hull_material(canvas, part, center, cell_size, Color(tint.r, tint.g, tint.b, alpha * tint.a), bevel_slope)
		return
	if kind in MAIN_ENGINE_TYPES:
		var corners := engine_vertices(part, center, scale_factor)
		var uv := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		var color := Color(tint.r, tint.g, tint.b, alpha * tint.a)
		var texture := RETRO_ENGINE_TEXTURE if kind == "retro_engine" else get_engine_texture()
		if part.has("cutouts"):
			var span := Vector2(footprint(part).size)
			var size := span * cell_size
			var texture_center := center + (span - Vector2.ONE) * cell_size * 0.5
			var pose := Transform2D(int(part.get("rotation", 0)) * PI / 2.0, Vector2(-1 if part.get("flip_x", false) else 1, 1), 0.0, Vector2.ZERO)
			var height := 0.94 * ENGINE_PIXEL_SIZE.y / ENGINE_PIXEL_SIZE.x
			var region := Rect2(0.03, 0.03, 0.94, height)
			_draw_textured_region(canvas, texture, texture_center, size * 0.5, pose, region, Rect2(Vector2.ZERO, Vector2.ONE), color, _texture_clips(part, pose))
		else:
			canvas.draw_polygon(corners, PackedColorArray([color]), uv, texture)
		return
	if kind == "retro_turret_base" or CARGO_TEXTURES.has(kind) or HULL_TEXTURES.has(kind) or SYSTEM_TEXTURES.has(kind) or DECORATION_TEXTURES.has(kind):
		var span := Vector2(footprint(part).size)
		var texture_center := center + (span - Vector2.ONE) * cell_size * 0.5
		var coarse_size := CELL * scale_factor
		var half_size := span * cell_size * 0.5
		if kind == "retro_antenna":
			var antenna_size := DECORATION_TEXTURES.retro_antenna.get_size()
			half_size = Vector2(antenna_size.x / antenna_size.y, 1.0) * coarse_size * 0.5
		if kind == "retro_bridge":
			var texture_size := DECORATION_TEXTURES.retro_bridge.get_size()
			half_size = Vector2(1.4, 1.4 * texture_size.y / texture_size.x) * coarse_size * 0.5
		var rotation := int(part.get("rotation", 0)) % 4
		var pose := Transform2D(rotation * PI / 2.0, Vector2(-1 if part.get("flip_x", false) else 1, 1), 0.0, Vector2.ZERO)
		var color := Color(tint.r, tint.g, tint.b, alpha * tint.a)
		var texture: Texture2D = RETRO_TURRET_BASE_TEXTURE if kind == "retro_turret_base" else CARGO_TEXTURES.get(kind, HULL_TEXTURES.get(kind, SYSTEM_TEXTURES.get(kind, DECORATION_TEXTURES.get(kind))))
		if span != Vector2.ONE and is_square_hull(kind) and kind != "hull":
			var origin := footprint(part).position
			var full := Rect2(Vector2.ZERO, Vector2.ONE)
			var tile_half_size := Vector2.ONE * cell_size * 0.5
			var tile_clips: Array[Rect2] = [full]
			for cell in occupied_cells(part):
				var tile_center := center + Vector2(cell - origin) * cell_size
				var tile_color := color
				var key := _block_key(cell - origin)
				if part.get("cell_paints", {}).has(key):
					tile_color *= _cell_paint_ratio(part, part.cell_paints[key])
				_draw_textured_region(canvas, texture, tile_center, tile_half_size, pose, full, full, tile_color, tile_clips)
			return
		if kind == "retro_antenna":
			var corners := PackedVector2Array()
			var uv := PackedVector2Array()
			for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
				corners.append(texture_center + pose * ((corner * 2.0 - Vector2.ONE) * half_size))
				uv.append(corner)
			canvas.draw_polygon(corners, PackedColorArray([color]), uv, texture)
			return
		var clips := _texture_clips(part, pose)
		if kind == "cargo_exterior":
			# Keep the original corner and edge thickness as the center grows.
			var local_span := span if rotation % 2 == 0 else Vector2(span.y, span.x)
			var margin := Vector2.ONE * 0.3125 / (local_span * (cell_size_for(part) / CELL))
			var columns := [0.0, margin.x, 1.0 - margin.x, 1.0]
			var rows := [0.0, margin.y, 1.0 - margin.y, 1.0]
			var cuts := [0.0, 0.3125, 0.6875, 1.0]
			for y in range(3):
				for x in range(3):
					var region := Rect2(columns[x], rows[y], columns[x + 1] - columns[x], rows[y + 1] - rows[y])
					var uv := Rect2(cuts[x], cuts[y], cuts[x + 1] - cuts[x], cuts[y + 1] - cuts[y])
					_draw_textured_region(canvas, texture, texture_center, half_size, pose, region, uv, color, clips)
		elif kind == "hull" and not part.get("cell_paints", {}).is_empty():
			var full := Rect2(Vector2.ZERO, Vector2.ONE)
			var inverse := pose.affine_inverse()
			var origin := footprint(part).position
			for cell in occupied_cells(part):
				var low := Vector2(cell - origin) / span
				var high := (Vector2(cell - origin) + Vector2.ONE) / span
				var a := (inverse * (low * 2.0 - Vector2.ONE) + Vector2.ONE) * 0.5
				var b := (inverse * (high * 2.0 - Vector2.ONE) + Vector2.ONE) * 0.5
				var cell_clips: Array[Rect2] = [Rect2(a.min(b), (b - a).abs())]
				var tile_color := color
				var key := _block_key(cell - origin)
				if part.cell_paints.has(key):
					tile_color *= _cell_paint_ratio(part, part.cell_paints[key])
				_draw_textured_region(canvas, texture, texture_center, half_size, pose, full, full, tile_color, cell_clips)
		else:
			var full := Rect2(Vector2.ZERO, Vector2.ONE)
			_draw_textured_region(canvas, texture, texture_center, half_size, pose, full, full, color, clips)
		return
	center += (mount_position(part) - part_position(part)) * scale_factor
	var info: Dictionary = TYPES[kind]
	var angle := float(int(part.get("rotation", 0)) % 4) * PI / 2.0
	var half := CELL * 0.47 * scale_factor
	var pts := _structural_outline(part, center, half)
	var color := Color("a5adb1")
	match info.category:
		"PROPULSION": color = Color("697884")
		"WEAPONS": color = Color("b26d65")
		"DEFENCE": color = Color("6b9aaf")
		"POWER & SYSTEMS": color = Color("dfbf73") if kind == "reactor" else Color("c5d8dc")
		"UTILITY & SPECIAL": color = Color("cb945f")
	color = color * tint
	color.a = alpha * tint.a
	canvas.draw_colored_polygon(pts, color)
	var outline := Color(0.08, 0.12, 0.17, alpha * tint.a)
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), outline, maxf(1.0, scale_factor * 2.0), true)
	if kind == "turret_base":
		canvas.draw_circle(center, half * 0.60, Color(0.17, 0.22, 0.26, alpha * tint.a))
		canvas.draw_arc(center, half * 0.60, 0.0, TAU, 24, Color(0.7, 0.78, 0.79, alpha * tint.a), maxf(1.0, scale_factor), true)
		return
	var mark := Vector2.from_angle(angle - PI / 2.0)
	var detail := Color(0.18, 0.24, 0.29, alpha * tint.a)
	canvas.draw_line(center - mark * half * 0.45, center + mark * half * 0.45, detail, maxf(2.0, scale_factor * 3.0), true)
	if tint != Color.WHITE:
		return
	if kind == "reactor":
		canvas.draw_circle(center, half * 0.30, Color(1.0, 0.83, 0.36, alpha))
	elif kind == "shield":
		canvas.draw_arc(center, half * 0.42, 0.0, TAU, 20, Color(0.6, 0.92, 1.0, alpha), 2.0 * scale_factor, true)
	elif kind == "thruster":
		canvas.draw_circle(center - mark * half * 0.35, half * 0.23, Color(0.32, 0.82, 1.0, alpha))
