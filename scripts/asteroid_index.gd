extends RefCounted
## Broad phase for the static centers of the current system's asteroid field.
## Callers keep their exact circle/polygon checks and ignore depleted rocks.

const CELL_SIZE := 512.0

var _cells: Dictionary[Vector2i, Array] = {}
var _count := -1
var _max_radius := 0.0

func invalidate() -> void:
	_count = -1

func _rebuild(rocks: Array[Dictionary]) -> void:
	_cells.clear()
	_max_radius = 0.0
	_count = rocks.size()
	for index in _count:
		var rock := rocks[index]
		var position: Vector2 = rock.position
		var key := _cell(position)
		if not _cells.has(key):
			_cells[key] = []
		_cells[key].append(index)
		_max_radius = maxf(_max_radius, float(rock.radius))

func _cell(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())

## Results stay in asteroid-array order so ties and ordered contact pushes match the full scan.
func query(rocks: Array[Dictionary], area: Rect2, padding := 0.0, radius_factor := 1.0, first := 0) -> Array[int]:
	if _count != rocks.size():
		_rebuild(rocks)
	var result: Array[int] = []
	if first >= _count:
		return result
	var bounds := area.grow(padding + _max_radius * radius_factor)
	var low := _cell(bounds.position)
	var high := _cell(bounds.end)
	var span := high - low + Vector2i.ONE
	# Huge hulls, sweeps or outlier rock sizes shouldn't walk vast stretches of empty cells.
	if span.x * span.y >= _count:
		for index in range(first, _count):
			result.append(index)
		return result
	for y in range(low.y, high.y + 1):
		for x in range(low.x, high.x + 1):
			var key := Vector2i(x, y)
			if not _cells.has(key):
				continue
			for index: int in _cells[key]:
				if index >= first:
					result.append(index)
	result.sort()
	return result
