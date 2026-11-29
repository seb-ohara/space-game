extends RefCounted
## Exposed-edge shading for hull faces in the builder.

const MODULES := preload("res://scripts/ship_modules.gd")
const GEOMETRY_EPSILON := 0.00001

static func _hull_faces(parts: Array) -> Array[PackedVector2Array]:
	var polygons: Array[PackedVector2Array] = []
	for part: Dictionary in parts:
		if not MODULES.is_exterior_structure(part):
			continue
		if MODULES.HULL_TEXTURES.has(part.type) or part.type in MODULES.WINDOW_TYPES or MODULES.is_circle_hull(part.type) or part.type == "wedge_half":
			var origin := Vector2(MODULES.footprint(part).position)
			for polygon in MODULES.material_polygons(part, origin, 1.0):
				if polygon.size() >= 3:
					polygons.append(polygon)
	return polygons

static func hull_edge_bands(parts: Array) -> Array[Dictionary]:
	# Group collinear edges so partially joined panels lose only their shared rim.
	var lines := {}
	for polygon in _hull_faces(parts):
		var winding := signf(_signed_area(polygon))
		for i in polygon.size():
			var start := polygon[i]
			var end := polygon[(i + 1) % polygon.size()]
			if start.distance_squared_to(end) < GEOMETRY_EPSILON:
				continue
			var direction := (end - start).normalized()
			var outward := Vector2(direction.y, -direction.x) * winding
			if direction.x < -GEOMETRY_EPSILON or (absf(direction.x) < GEOMETRY_EPSILON and direction.y < 0.0):
				direction = -direction
				var swap := start
				start = end
				end = swap
			var key := Vector3i(roundi(direction.x * 10000.0), roundi(direction.y * 10000.0), roundi(direction.cross(start) * 10000.0))
			if not lines.has(key):
				lines[key] = []
			lines[key].append({"start": start, "direction": direction, "outward": outward, "face": polygon,
				"span": Vector2(direction.dot(start), direction.dot(end))})
	var result: Array[Dictionary] = []
	for line in lines.values():
		for edge in line:
			var exposed: Array[Vector2] = [edge.span]
			for neighbor in line:
				if Vector2(edge.outward).dot(neighbor.outward) > -0.99:
					continue
				var remaining: Array[Vector2] = []
				for span in exposed:
					var start := maxf(span.x, neighbor.span.x)
					var end := minf(span.y, neighbor.span.y)
					if start >= end - GEOMETRY_EPSILON:
						remaining.append(span)
					else:
						if start > span.x + GEOMETRY_EPSILON:
							remaining.append(Vector2(span.x, start))
						if end < span.y - GEOMETRY_EPSILON:
							remaining.append(Vector2(end, span.y))
				exposed = remaining
			for span in exposed:
				_add_edge_band(result, edge, span)
	return result

static func _add_edge_band(result: Array[Dictionary], edge: Dictionary, span: Vector2) -> void:
	var start: Vector2 = edge.start + edge.direction * (span.x - edge.span.x)
	var end: Vector2 = edge.start + edge.direction * (span.y - edge.span.x)
	var outward: Vector2 = edge.outward
	var facing := outward.dot(Vector2(-0.6, -0.8))
	var ink := Color("c5e3f1") if facing > 0.0 else Color("152432")
	for band in range(2):
		var from := -outward * 0.16 * band
		var to := -outward * 0.16 * (band + 1)
		var strip := PackedVector2Array([start + from, end + from, end + to, start + to])
		var alpha := lerpf(0.16, 0.40 if facing > 0.0 else 0.68, absf(facing)) * (1.0 if band == 0 else 0.47)
		for polygon in Geometry2D.intersect_polygons(strip, edge.face):
			result.append({"polygon": polygon, "color": Color(ink, alpha)})

static func _signed_area(polygon: PackedVector2Array) -> float:
	var twice_area := 0.0
	for i in polygon.size():
		twice_area += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return twice_area * 0.5
