extends RefCounted
## A sparse, JSON-safe decal layer: one image per painted fine hull cell.

const FIELD := "decal_tiles"
const SIDE := 16
const BYTE_COUNT := SIDE * SIDE * 4
const BASE64_LENGTH := 1368 # 4 * ceil(BYTE_COUNT / 3.0)
const CHUNK_CELLS := 16
const GUTTER := 1
const REGION_CACHE_LIMIT := 24
const TEXTURE_CACHE_BYTES := 48 * 1024 * 1024

static var regions := {}
static var stitched := {}
static var stitched_bytes := 0

static func tile_regions(tiles: Dictionary) -> Array[Dictionary]:
	var cacheable := tiles.size() > 32
	var key := tiles.hash() if cacheable else 0
	if cacheable and regions.has(key) and regions[key].source == tiles:
		return regions[key].rects
	var rects: Array[Dictionary] = []
	var rows := {}
	for raw_key: String in tiles:
		var axes := raw_key.split(",")
		var cell := Vector2i(int(axes[0]), int(axes[1]))
		var value: String = tiles[raw_key]
		if cacheable and value.length() == 8:
			if not rows.has(cell.y):
				rows[cell.y] = {}
			rows[cell.y][cell.x] = value
		else:
			rects.append({"rect": Rect2i(cell, Vector2i.ONE), "value": value})
	# A bucket fill often covers thousands of solid tiles. Merge same-colour runs,
	# leaving fine painted tiles alone so they keep their original resolution.
	var previous := {}
	var last_y := -2
	var ys := rows.keys()
	ys.sort()
	for y: int in ys:
		var row: Dictionary = rows[y]
		var xs := row.keys()
		xs.sort()
		if y != last_y + 1:
			previous.clear()
		var current := {}
		var start: int = xs[0]
		var end := start + 1
		var value: String = row[start]
		for i in range(1, xs.size() + 1):
			if i < xs.size() and xs[i] == end and row[end] == value:
				end += 1
				continue
			var run := Vector2i(start, end - start)
			var index: int = previous.get(run, rects.size())
			if index == rects.size() or rects[index].value != value:
				index = rects.size()
				rects.append({"rect": Rect2i(start, y, run.y, 1), "value": value})
			else:
				rects[index].rect.size.y += 1
			current[run] = index
			if i < xs.size():
				start = xs[i]
				end = start + 1
				value = row[start]
		previous = current
		last_y = y
	if cacheable:
		if regions.size() >= REGION_CACHE_LIMIT:
			regions.erase(regions.keys()[0])
		regions[key] = {"source": tiles.duplicate(), "rects": rects}
	return rects

static func encode(image: Image) -> String:
	var color := image.get_pixel(0, 0)
	if image.is_invisible():
		return ""
	var data := image.get_data()
	var uniform := true
	for i in range(4, data.size()):
		if data[i] != data[i % 4]:
			uniform = false
			break
	return color.to_html() if uniform else Marshalls.raw_to_base64(data)

static func valid_data(value: Variant) -> bool:
	if not value is String:
		return false
	if value.length() == 8:
		return Color.html_is_valid(value)
	return value.length() == BASE64_LENGTH and Marshalls.base64_to_raw(value).size() == BYTE_COUNT

static func decode(value: String) -> Image:
	if value.length() == BASE64_LENGTH:
		var data := Marshalls.base64_to_raw(value)
		if data.size() == BYTE_COUNT:
			return Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGBA8, data)
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	image.fill(Color.from_string(value, Color.TRANSPARENT) if value.length() == 8 else Color(0, 0, 0, 0))
	return image

static func mirror(value: String) -> String:
	if value.length() == 8:
		return value
	var image := decode(value)
	image.flip_x()
	return encode(image)

static func render_regions(tiles: Dictionary, span: Vector2i) -> Array[Dictionary]:
	var key := Vector3i(tiles.hash(), span.x, span.y)
	if stitched.has(key) and stitched[key].source == tiles:
		return stitched[key].regions
	if stitched.has(key):
		stitched_bytes -= int(stitched[key].bytes)
		stitched.erase(key)
	var result: Array[Dictionary] = []
	var bytes := 0
	var has_detail := tiles.values().any(func(value: String) -> bool: return value.length() != 8)
	if not has_detail:
		for region in tile_regions(tiles):
			var area: Rect2i = region.rect
			result.append({"rect": Rect2i(area.position * SIDE, area.size * SIDE), "color": Color(region.value)})
	else:
		var chunks := {}
		for tile_key: String in tiles:
			var axes := tile_key.split(",")
			var cell := Vector2i(int(axes[0]), int(axes[1]))
			var chunk := Vector2i((Vector2(cell) / CHUNK_CELLS).floor())
			var tile := Rect2i(cell * SIDE, Vector2i.ONE * SIDE)
			chunks[chunk] = chunks[chunk].merge(tile) if chunks.has(chunk) else tile
		var decoded := {}
		for rect: Rect2i in chunks.values():
			var solid := _uniform_chunk(rect, tiles, span)
			if not solid.is_empty():
				result.append({"rect": rect, "color": Color(solid)})
				continue
			var image := chunk_image(rect, tiles, span, decoded)
			result.append({"rect": rect, "texture": ImageTexture.create_from_image(image)})
			bytes += image.get_width() * image.get_height() * 4
	# Cache across draws, not in the ship data. Keep the GPU cost bounded as strokes change.
	while not stitched.is_empty() and (stitched.size() >= 96 or stitched_bytes + bytes > TEXTURE_CACHE_BYTES):
		var oldest: Vector3i = stitched.keys()[0]
		stitched_bytes -= int(stitched[oldest].bytes)
		stitched.erase(oldest)
	stitched[key] = {"source": tiles.duplicate(), "regions": result, "bytes": bytes}
	stitched_bytes += bytes
	return result

static func _uniform_chunk(rect: Rect2i, tiles: Dictionary, span: Vector2i) -> String:
	var first := Vector2i(Vector2(rect.position) / SIDE)
	var color: String = tiles.get("%d,%d" % [first.x, first.y], "")
	if color.length() != 8:
		return ""
	var low := (first - Vector2i.ONE).max(Vector2i.ZERO)
	var high := Vector2i(Vector2(rect.end) / SIDE).min(span - Vector2i.ONE)
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			if tiles.get("%d,%d" % [x, y], "") != color:
				return ""
	return color

static func chunk_image(rect: Rect2i, tiles: Dictionary, span: Vector2i, decoded := {}) -> Image:
	# Neighbour pixels in the gutter keep linear filtering continuous even between textures.
	var area := rect.grow(GUTTER)
	var image := Image.create_empty(area.size.x, area.size.y, false, Image.FORMAT_RGBA8)
	var low := Vector2i((Vector2(area.position) / SIDE).floor())
	var high := Vector2i((Vector2(area.end - Vector2i.ONE) / SIDE).floor())
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var cell := Vector2i(x, y)
			# At a part join clamp to its edge pixel rather than fading continuous paint to clear.
			var source := cell.clamp(Vector2i.ZERO, span - Vector2i.ONE)
			var value: String = tiles.get("%d,%d" % [source.x, source.y], "")
			if value.is_empty():
				continue
			var tile_origin := cell * SIDE
			var patch := Rect2i(tile_origin, Vector2i.ONE * SIDE).intersection(area)
			var destination := patch.position - area.position
			if value.length() == 8:
				image.fill_rect(Rect2i(destination, patch.size), Color(value))
			else:
				if not decoded.has(value):
					decoded[value] = decode(value)
				var src := patch.position - tile_origin
				if cell.x != source.x:
					src.x = 0 if cell.x < 0 else SIDE - 1
				if cell.y != source.y:
					src.y = 0 if cell.y < 0 else SIDE - 1
				image.blit_rect(decoded[value], Rect2i(src, patch.size), destination)
	# Godot mixes straight RGBA. Keep transparent RGB matched to nearby paint, not black.
	image.fix_alpha_edges()
	return image

static func draw_region(canvas: CanvasItem, rect: Rect2, region: Dictionary, tint: Color, clip: Array[PackedVector2Array]) -> void:
	var texture: Texture2D = region.get("texture")
	var source := Rect2(Vector2.ONE * GUTTER, Vector2(region.rect.size))
	if clip.is_empty():
		if texture == null:
			canvas.draw_rect(rect, region.color * tint)
		else:
			canvas.draw_texture_rect_region(texture, rect, source, tint, false, false)
		return
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	for outline in clip:
		for polygon in Geometry2D.intersect_polygons(outline, corners):
			if texture == null:
				canvas.draw_colored_polygon(polygon, region.color * tint)
			else:
				var uv := PackedVector2Array()
				for point in polygon:
					uv.append((source.position + (point - rect.position) / rect.size * source.size) / texture.get_size())
				canvas.draw_polygon(polygon, PackedColorArray([tint]), uv, texture)
