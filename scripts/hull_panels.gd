extends RefCounted
## Seeded, seamless panel plating sampled in blueprint coordinates.

const FIELD := "hull_panel_seed"
const STYLE_FIELD := "hull_panel_style"
enum Style { STAGGERED, RADIAL, SWEPT, SERVICE, SPINE }
const STYLE_NAMES := ["Staggered", "Radial", "Swept", "Service Bays", "Spine & Ribs"]
const MAX_SEED := 0x7fffffff
const PERIOD := 48.0 # Fine cells per texture repeat.
const SIZE := 384
const PIXELS_PER_CELL := 8
const CACHE_LIMIT := 8
static var _textures: Dictionary = {}

static func design_seed(parts: Array) -> int:
	if parts.is_empty() or not parts[0] is Dictionary:
		return 0
	var value: Variant = parts[0].get(FIELD, 0)
	# JSON restores numbers as floats. Ignore malformed optional metadata.
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 1 or value > MAX_SEED or value != floorf(value):
		return 0
	return int(value)

static func design_style(parts: Array) -> int:
	if design_seed(parts) == 0:
		return Style.STAGGERED
	var value: Variant = parts[0].get(STYLE_FIELD, Style.STAGGERED)
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0 or value >= STYLE_NAMES.size() or value != floorf(value):
		return Style.STAGGERED
	return int(value)

static func texture(seed: int, style: int = Style.STAGGERED) -> Texture2D:
	var key := Vector2i(seed, style)
	if _textures.has(key):
		return _textures[key]
	var image := make_image(seed, style)
	image.generate_mipmaps()
	var result := ImageTexture.create_from_image(image)
	if _textures.size() >= CACHE_LIMIT:
		_textures.erase(_textures.keys()[0])
	_textures[key] = result
	return result

static func make_image(seed: int, style: int = Style.STAGGERED) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	match style:
		Style.RADIAL:
			_draw_radial(image, rng)
		Style.SWEPT, Style.SERVICE, Style.SPINE:
			_draw_fabricated(image, rng, style)
		_:
			_draw_staggered(image, rng)
	return image

static func _draw_staggered(image: Image, rng: RandomNumberGenerator) -> void:
	# Shift the first row too, so neither blueprint axis is always a seam.
	var y_offset := rng.randi_range(0, SIZE - 1)
	var row := 0
	while row < SIZE:
		var height := mini(rng.randi_range(2, 5) * PIXELS_PER_CELL, SIZE - row)
		if SIZE - row - height < 2 * PIXELS_PER_CELL:
			height = SIZE - row
		var x_offset := rng.randi_range(0, SIZE - 1)
		var column := 0
		while column < SIZE:
			var width := mini(rng.randi_range(3, 9) * PIXELS_PER_CELL, SIZE - column)
			if SIZE - column - width < 3 * PIXELS_PER_CELL:
				width = SIZE - column
			var tone := rng.randi_range(190, 212)
			for y in height:
				for x in width:
					var value := tone
					if x == 0 or y == 0:
						value -= 38
					elif x == 1 or y == 1:
						value += 18
					elif x == width - 1 or y == height - 1:
						value -= 12
					value += rng.randi_range(-3, 3)
					image.set_pixel((column + x + x_offset) % SIZE, (row + y + y_offset) % SIZE, Color8(value, value, value))
			column += width
		row += height

static func _draw_radial(image: Image, rng: RandomNumberGenerator) -> void:
	# U/V zero is the blueprint axis intersection. Reflect at the far edges
	# so even a hull larger than a repeat still has continuous plating.
	var radii: Array[int] = [rng.randi_range(14, 19), rng.randi_range(25, 34)]
	while radii[-1] < SIZE:
		radii.append(radii[-1] + rng.randi_range(20, 36))
	var sectors: Array[int] = []
	var phases: Array[float] = []
	var shades: Array[PackedInt32Array] = []
	for ring in radii.size():
		var count := clampi(roundi(radii[ring] / 8.5), 4, 18)
		sectors.append(count)
		phases.append(rng.randf_range(0.2, 0.8))
		var band := PackedInt32Array()
		for i in count + 1:
			band.append(rng.randi_range(185, 209))
		shades.append(band)
	for y in range(-SIZE / 2, SIZE / 2):
		for x in range(-SIZE / 2, SIZE / 2):
			var dx := absf(x + 0.5)
			var dy := absf(y + 0.5)
			var radius := sqrt(dx * dx + dy * dy)
			var ring := 0
			while radius >= radii[ring]:
				ring += 1
			var inner := 0 if ring == 0 else radii[ring - 1]
			var sector := atan2(dy, dx) * (sectors[ring] / (PI * 0.5)) + phases[ring]
			var cross_seam := fposmod(sector, 1.0) * radius * (PI * 0.5) / sectors[ring]
			var value := shades[ring][int(sector)] if ring > 0 else 170
			if ring > 0 and (radius - inner < 1.1 or cross_seam < 1.0):
				value -= 48
			elif ring > 0 and (radius - inner < 2.2 or cross_seam < 2.0):
				value += 15
			elif radii[ring] - radius < 1.0:
				value -= 12
			_put_grey(image, posmod(x, SIZE), posmod(y, SIZE), value + rng.randi_range(-2, 2))

static func _draw_fabricated(image: Image, rng: RandomNumberGenerator, style: int) -> void:
	# The central 24px run straddles the blueprint centerline.
	var y_offset := -12 if style == Style.SPINE else rng.randi_range(0, SIZE - 1)
	var row := 0
	while row < SIZE:
		var spine := style == Style.SPINE and row == 0
		var rail := style == Style.SPINE and row in [24, SIZE - 24]
		var height := rng.randi_range(25, 49)
		if style == Style.SPINE:
			height = 24 if spine or rail else mini(52, SIZE - 24 - row)
		if SIZE - row - height < 20:
			height = SIZE - row
		var x_offset := rng.randi_range(0, SIZE - 1)
		var column := 0
		while column < SIZE:
			var width := rng.randi_range(51, 104) if style == Style.SWEPT else rng.randi_range(32, 74)
			if spine:
				width = rng.randi_range(24, 42)
			if SIZE - column - width < 22:
				width = SIZE - column
			var tone := rng.randi_range(182, 208) + (10 if spine else (-17 if rail else 0))
			var hatch := (style == Style.SERVICE and rng.randf() < 0.45) or spine
			var vent := hatch and (spine or rng.randf() < 0.62)
			var trim := 5 if style == Style.SWEPT else 2
			for y in height:
				var ty := posmod(row + y + y_offset, SIZE)
				# Sweep opposite ways either side of the ship, meeting at the axis.
				var shift := mini(ty, SIZE - ty) * 2 / 3 if style == Style.SWEPT else 0
				for x in width:
					var ex := mini(x, width - 1 - x)
					var ey := mini(y, height - 1 - y)
					var value := tone
					if ex == 0 or ey == 0 or ex + ey < trim:
						value = 128 if ex + ey >= trim else 117
					elif x == 1 or y == 1 or ex + ey == trim:
						value += 16
					elif ex == 1 or ey == 1:
						value -= 16
					elif hatch and ex >= 7 and ey >= 6:
						if ex == 7 or ey == 6:
							value = 124
						elif vent:
							value = 158 if y % 4 == 0 else (125 if y % 4 == 1 else 105)
						else:
							value -= 11
					elif ex == 4 and (ey == 4 or ey == 5):
						value -= 43
					_put_grey(image, posmod(column + x + x_offset + shift, SIZE), ty, value + rng.randi_range(-2, 2))
			column += width
		row += height

static func _put_grey(image: Image, x: int, y: int, value: int) -> void:
	image.set_pixel(x, y, Color8(value, value, value))
