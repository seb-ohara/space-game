extends RefCounted
## Paint regions on one hull slot, in unit-square coordinates. Rectangular
## triangle strokes cut each touched slot along one straight line.

const EPSILON := 0.000001
const CORNERS := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]

static func regions(tile: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if tile is Array:
		# Compact original format: one colour per quarter, clockwise from the top.
		for side in 4:
			result.append({"colour": tile[side], "polygon": PackedVector2Array([CORNERS[side], CORNERS[(side + 1) % 4], Vector2(0.5, 0.5)])})
	elif tile is Dictionary:
		for region in tile.regions:
			var polygon := PackedVector2Array()
			for point in region.points:
				polygon.append(Vector2(point[0], point[1]))
			result.append({"colour": region.colour, "polygon": polygon})
	else:
		result.append({"colour": "", "polygon": PackedVector2Array(CORNERS)})
	return result

static func _clip(polygon: PackedVector2Array, direction: Vector2, offset: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var previous := polygon[-1]
	var previous_distance := direction.cross(previous) + offset
	for point in polygon:
		var distance := direction.cross(point) + offset
		if (distance > EPSILON and previous_distance < -EPSILON) or (distance < -EPSILON and previous_distance > EPSILON):
			result.append(previous.lerp(point, previous_distance / (previous_distance - distance)))
		if distance >= -EPSILON:
			result.append(point)
		previous = point
		previous_distance = distance
	return result

static func stamp(tile: Variant, direction: Vector2, offset: float, colour: String) -> Dictionary:
	var result: Array = []
	for region in regions(tile):
		var remainder := _clip(region.polygon, -direction, -offset)
		if remainder.size() >= 3:
			result.append(_encoded(region.colour, remainder))
	var fill := _clip(PackedVector2Array(CORNERS), direction, offset)
	if fill.size() >= 3:
		result.append(_encoded(colour, fill))
	return {"regions": result}

static func _encoded(colour: String, polygon: PackedVector2Array) -> Dictionary:
	var points: Array = []
	for point in polygon:
		points.append([clampf(point.x, 0.0, 1.0), clampf(point.y, 0.0, 1.0)])
	return {"colour": colour, "points": points}

static func mirror(tile: Variant) -> Variant:
	if tile is Array:
		return [tile[0], tile[3], tile[2], tile[1]]
	var result: Array = []
	for region in regions(tile):
		var reflected := PackedVector2Array()
		for i in range(region.polygon.size() - 1, -1, -1):
			var point: Vector2 = region.polygon[i]
			reflected.append(Vector2(1.0 - point.x, point.y))
		result.append(_encoded(region.colour, reflected))
	return {"regions": result}

static func valid(tile: Variant) -> bool:
	if tile is Array:
		if tile.size() != 4 or tile == ["", "", "", ""]:
			return false
		for colour in tile:
			if not colour is String or (not colour.is_empty() and not Color.html_is_valid(colour)):
				return false
		return true
	if not tile is Dictionary or not tile.get("regions") is Array or tile.regions.is_empty():
		return false
	for region in tile.regions:
		if not region is Dictionary or not region.get("colour") is String or (not region.colour.is_empty() and not Color.html_is_valid(region.colour)):
			return false
		if not region.get("points") is Array or region.points.size() < 3:
			return false
		for point in region.points:
			if not point is Array or point.size() != 2:
				return false
			for coord in point:
				if typeof(coord) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(coord) or coord < 0 or coord > 1:
					return false
	return true
