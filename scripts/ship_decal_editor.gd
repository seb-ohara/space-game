extends RefCounted
## Paint operations in ship-local pixels (cell zero starts at pixel zero).

const MODULES := preload("res://scripts/ship_modules.gd")
const PIXELS := preload("res://scripts/ship_decal_pixels.gd")
const SIDE := PIXELS.SIDE
const MAX_DIAMETER := 5000
const BLANK := Color(0, 0, 0, 0)
const EDGE := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var candidates: Array[Dictionary] = []
var paint_bounds := Rect2i()
var surfaces := {}
var dirty: Array[Dictionary] = []

func _init(parts: Array) -> void:
	# Armour covers structural hull. Within a layer, resolve shared wedge slots by shape.
	for armour in [true, false]:
		for part: Dictionary in parts:
			if MODULES.can_decal(part) and MODULES.is_armour_overlay(part) == armour:
				var area := MODULES.footprint(part)
				paint_bounds = paint_bounds.merge(area) if paint_bounds.has_area() else area
				candidates.append({"part": part, "area": area, "outline": MODULES.decal_outline(part, Vector2(area.position), 1.0)})

static func mirror_pixel(pixel: Vector2i) -> Vector2i:
	return Vector2i(MODULES.HULL_SUBDIVISIONS * SIDE - 1 - pixel.x, pixel.y)

func _cell(pixel: Vector2i) -> Vector2i:
	return Vector2i(floori(float(pixel.x) / SIDE), floori(float(pixel.y) / SIDE))

func _surface(cell: Vector2i) -> Array[Dictionary]:
	if not surfaces.has(cell):
		var result: Array[Dictionary] = []
		for candidate in candidates:
			if not candidate.area.has_point(cell) or not MODULES.occupies(candidate.part, cell):
				continue
			var key := MODULES.decal_tile_key(cell - candidate.area.position)
			var value: String = candidate.part.get(PIXELS.FIELD, {}).get(key, "")
			var outline: PackedVector2Array = candidate.outline
			if not outline.is_empty() and _covers_cell(outline, cell):
				outline = PackedVector2Array()
			result.append({"part": candidate.part, "key": key, "cell": cell, "outline": outline,
				"flat": result.is_empty() and outline.is_empty(), "dirty": false,
				"solid": Color.from_string(value, BLANK) if value.length() == 8 else BLANK,
				"image": PIXELS.decode(value) if value.length() == PIXELS.BASE64_LENGTH else null})
			if outline.is_empty():
				break
		surfaces[cell] = result
	return surfaces[cell]

func _covers_cell(outline: PackedVector2Array, cell: Vector2i) -> bool:
	# The supported wedge and circle outlines are convex.
	for corner in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		if not Geometry2D.is_point_in_polygon(Vector2(cell) + corner, outline):
			return false
	return true

func _tile(pixel: Vector2i) -> Dictionary:
	var entries := _surface(_cell(pixel))
	for entry in entries:
		if entry.outline.is_empty() or Geometry2D.is_point_in_polygon((Vector2(pixel) + Vector2.ONE * 0.5) / SIDE - Vector2.ONE * 0.5, entry.outline):
			return entry
	return {}

func _mark(tile: Dictionary) -> void:
	if not tile.dirty:
		tile.dirty = true
		dirty.append(tile)

func _sample(tile: Dictionary, offset: Vector2i) -> Color:
	return tile.solid if tile.image == null else tile.image.get_pixelv(offset)

func _write(tile: Dictionary, offset: Vector2i, color: Color) -> void:
	if _sample(tile, offset).to_rgba32() == color.to_rgba32():
		return
	if tile.image == null:
		tile.image = Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
		tile.image.fill(tile.solid)
	tile.image.set_pixelv(offset, color)
	_mark(tile)

func sample(point: Vector2i) -> Color:
	var tile := _tile(point)
	return BLANK if tile.is_empty() else _sample(tile, point - tile.cell * SIDE)

func stroke(from: Vector2, to: Vector2, diameter: int, color: Color, symmetry: bool) -> bool:
	return path(PackedVector2Array([from, to]), diameter, color, symmetry)

func path(points: PackedVector2Array, diameter: int, color: Color, symmetry: bool) -> bool:
	var offset := Vector2.ONE * (0.5 if diameter % 2 else 0.0)
	for i in range(1, points.size()):
		var a := points[i - 1].floor() + offset
		var b := points[i].floor() + offset
		_capsule(a, b, diameter * 0.5, color)
		if symmetry:
			var axis_twice := float(MODULES.HULL_SUBDIVISIONS * SIDE)
			_capsule(Vector2(axis_twice - a.x, a.y), Vector2(axis_twice - b.x, b.y), diameter * 0.5, color)
	return _flush()

## Outer and inner radii in decal pixels. Even a very thick stroke leaves the centre untouched.
static func circle_radii(center: Vector2, edge: Vector2, width: int) -> Vector2:
	var outer := minf(center.distance_to(edge), MAX_DIAMETER * 0.5)
	return Vector2(outer, maxf(1.0, outer - width))

static func circle_anchor(center: Vector2, radius: float) -> Vector2:
	# Align the even maximum diameter between pixels, so it spans exactly 5,000 columns.
	return center.floor() if radius >= MAX_DIAMETER * 0.5 else center.floor() + Vector2.ONE * 0.5

func circle(center: Vector2, edge: Vector2, width: int, color: Color, symmetry: bool) -> bool:
	var radii := circle_radii(center, edge, width)
	if radii.x <= radii.y:
		return false
	center = circle_anchor(center, radii.x)
	_ring(center, radii, color)
	if symmetry:
		var reflected := Vector2(MODULES.HULL_SUBDIVISIONS * SIDE - center.x, center.y)
		if reflected != center:
			_ring(reflected, radii, color)
	return _flush()

func _ring(center: Vector2, radii: Vector2, color: Color) -> void:
	var extent := Vector2.ONE * radii.x
	var low := _cell(Vector2i((center - extent).floor())).max(paint_bounds.position)
	var high := _cell(Vector2i((center + extent).floor())).min(paint_bounds.end - Vector2i.ONE)
	var outer_squared := radii.x * radii.x
	var inner_squared := radii.y * radii.y
	var half_tile := Vector2.ONE * (SIDE * 0.5 - 0.5)
	var rgba := color.to_rgba32()
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, y)
			var origin := cell * SIDE
			var offset := (Vector2(origin) + Vector2.ONE * (SIDE * 0.5) - center).abs()
			var nearest := (offset - half_tile).max(Vector2.ZERO).length_squared()
			var farthest := (offset + half_tile).length_squared()
			# Skip the untouched interior and exterior before looking up hull or decoding tiles.
			if nearest > outer_squared or farthest < inner_squared:
				continue
			var entries := _surface(cell)
			if entries.is_empty():
				continue
			var first := entries[0]
			if first.flat:
				if first.image == null and first.solid.to_rgba32() == rgba:
					continue
				if nearest >= inner_squared and farthest <= outer_squared:
					first.image = null
					first.solid = color
					_mark(first)
					continue
			for py in SIDE:
				for px in SIDE:
					var pixel := Vector2i(px, py)
					var point := origin + pixel
					var distance := (Vector2(point) + Vector2.ONE * 0.5).distance_squared_to(center)
					if distance < inner_squared or distance > outer_squared:
						continue
					var tile := first if first.flat else _tile(point)
					if not tile.is_empty():
						_write(tile, pixel, color)

func _segment_distance_squared(point: Vector2, a: Vector2, direction: Vector2, inverse_length_squared: float) -> float:
	var offset := point - a
	var along := clampf(offset.dot(direction) * inverse_length_squared, 0.0, 1.0)
	return (offset - direction * along).length_squared()

func _capsule(a: Vector2, b: Vector2, radius: float, color: Color) -> void:
	var low := _cell(Vector2i((a.min(b) - Vector2.ONE * radius).floor())).max(paint_bounds.position)
	var high := _cell(Vector2i((a.max(b) + Vector2.ONE * radius).floor())).min(paint_bounds.end - Vector2i.ONE)
	var direction := b - a
	var inverse := 1.0 / direction.length_squared() if a != b else 0.0
	var corner_distance := Vector2.ONE.length() * (SIDE * 0.5 - 0.5)
	var outside := (radius + corner_distance) ** 2
	var inside := (radius - corner_distance) ** 2 if radius >= corner_distance else -1.0
	var radius_squared := radius * radius
	var rgba := color.to_rgba32()
	for y in range(low.y, high.y + 1):
		var min_x := low.x
		var max_x := high.x
		# Walk only the part of this row within reach of the segment, not the full diagonal's bounding box.
		if direction.y != 0.0:
			var x_a := a.x + direction.x * clampf((y * SIDE - radius - a.y) / direction.y, 0.0, 1.0)
			var x_b := a.x + direction.x * clampf(((y + 1) * SIDE + radius - a.y) / direction.y, 0.0, 1.0)
			min_x = maxi(min_x, floori((minf(x_a, x_b) - radius) / SIDE))
			max_x = mini(max_x, floori((maxf(x_a, x_b) + radius) / SIDE))
		for x in range(min_x, max_x + 1):
			var cell := Vector2i(x, y)
			var origin := cell * SIDE
			var distance := _segment_distance_squared(Vector2(origin) + Vector2.ONE * SIDE * 0.5, a, direction, inverse)
			if distance > outside:
				continue
			var entries := _surface(cell)
			if entries.is_empty():
				continue
			var first := entries[0]
			if first.flat:
				if first.image == null and first.solid.to_rgba32() == rgba:
					continue
				if distance <= inside:
					first.image = null
					first.solid = color
					_mark(first)
					continue
			var start := (Vector2(origin).max(a.min(b) - Vector2.ONE * radius) - Vector2(origin)).floor()
			var end := (Vector2(origin + Vector2i.ONE * SIDE).min(a.max(b) + Vector2.ONE * radius) - Vector2(origin)).ceil()
			for py in range(int(start.y), int(end.y)):
				for px in range(int(start.x), int(end.x)):
					var offset := Vector2i(px, py)
					var point := origin + offset
					if _segment_distance_squared(Vector2(point) + Vector2.ONE * 0.5, a, direction, inverse) > radius_squared:
						continue
					var tile := first if first.flat else _tile(point)
					if not tile.is_empty():
						_write(tile, offset, color)

func fill(seed: Vector2i, color: Color, symmetry: bool) -> bool:
	_flood(seed, color)
	if symmetry:
		_flood(mirror_pixel(seed), color)
	return _flush()

func _flood(seed: Vector2i, color: Color) -> void:
	var first := _tile(seed)
	if first.is_empty():
		return
	var target := _sample(first, seed - first.cell * SIDE).to_rgba32()
	if target == color.to_rgba32():
		return
	var pending: Array[Vector2i] = [seed]
	while not pending.is_empty():
		var point: Vector2i = pending.pop_back()
		var tile := _tile(point)
		if tile.is_empty():
			continue
		var origin: Vector2i = tile.cell * SIDE
		if _sample(tile, point - origin).to_rgba32() != target:
			continue
		if tile.flat and tile.image == null:
			# Most hull is flat and unpainted. Traverse a solid tile without visiting every pixel.
			tile.solid = color
			_mark(tile)
			for direction: Vector2i in EDGE:
				var neighbor := _surface(tile.cell + direction)
				if neighbor.is_empty():
					continue
				var edge_start := origin + Vector2i(-1 if direction.x < 0 else SIDE if direction.x > 0 else 0,
					-1 if direction.y < 0 else SIDE if direction.y > 0 else 0)
				if neighbor[0].flat and neighbor[0].image == null:
					if neighbor[0].solid.to_rgba32() == target:
						pending.append(edge_start)
				else:
					var along := Vector2i(absi(direction.y), absi(direction.x))
					for i in SIDE:
						pending.append(edge_start + along * i)
		else:
			_write(tile, point - origin, color)
			for direction: Vector2i in EDGE:
				pending.append(point + direction)

func _flush() -> bool:
	var changed := not dirty.is_empty()
	for tile in dirty:
		var part: Dictionary = tile.part
		var value: String = PIXELS.encode(tile.image) if tile.image != null else (tile.solid.to_html() if tile.solid.a > 0.0 else "")
		if value.is_empty():
			if part.has(PIXELS.FIELD):
				part[PIXELS.FIELD].erase(tile.key)
				if part[PIXELS.FIELD].is_empty():
					part.erase(PIXELS.FIELD)
		else:
			if not part.has(PIXELS.FIELD):
				part[PIXELS.FIELD] = {}
			part[PIXELS.FIELD][tile.key] = value
		tile.dirty = false
	dirty.clear()
	return changed
