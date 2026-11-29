extends Node
## Presentation only: beam geometry, rock recoil, and a bounded two-layer audio mix.

const FIRING := preload("res://audio/mining-firing.wav")
const IMPACT := preload("res://audio/mining-impact.wav")

var firing: AudioStreamPlayer
var impact: AudioStreamPlayer
var beams: Array[Dictionary] = []
var firing_level := 0.0
var impact_level := 0.0

func _ready() -> void:
	firing = _loop_player(FIRING)
	impact = _loop_player(IMPACT)

func _loop_player(source: AudioStreamWAV) -> AudioStreamPlayer:
	var stream := source.duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = stream.data.size() / 2 # Mono, 16-bit PCM.
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	return player

func reset_frame() -> void:
	beams.clear()
	firing_level = 0.0
	impact_level = 0.0

func add_beam(mount: Vector2, muzzle_offset: float, asteroid: Dictionary, view: Rect2) -> void:
	var center: Vector2 = asteroid.position
	if not view.intersects(Rect2(mount, center - mount).abs().grow(asteroid.radius)):
		return
	var direction := mount.direction_to(center)
	var hit := contact(mount - center, asteroid.shape) + center
	var distance := (hit - mount).dot(direction)
	if distance <= 0.0:
		return
	var start := mount + direction * minf(muzzle_offset, distance * 0.8)
	beams.append({"start":start, "hit":hit, "direction":direction, "rock":asteroid})
	firing_level = maxf(firing_level, _audibility(start, view))
	impact_level = maxf(impact_level, _audibility(hit, view))

static func contact(from: Vector2, shape: PackedVector2Array) -> Vector2:
	var nearest := INF
	var hit := Vector2.ZERO
	for i in shape.size():
		var crossing: Variant = Geometry2D.segment_intersects_segment(from, Vector2.ZERO, shape[i], shape[(i + 1) % shape.size()])
		if crossing is Vector2 and from.distance_squared_to(crossing) < nearest:
			hit = crossing
			nearest = from.distance_squared_to(hit)
	return hit

static func _audibility(point: Vector2, view: Rect2) -> float:
	var offset := (point - view.get_center()) / view.size
	return 1.0 - smoothstep(0.2, 0.65, maxf(absf(offset.x), absf(offset.y)))

func update_audio(enabled: bool) -> void:
	_mix(firing, firing_level * 0.34 if enabled else 0.0)
	_mix(impact, impact_level * 0.48 if enabled else 0.0)

static func _mix(player: AudioStreamPlayer, level: float) -> void:
	if level < 0.005:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(level)
	if not player.playing:
		player.play()

func animate_rocks(seconds: float) -> void:
	var moved := {}
	for beam in beams:
		var rock: Dictionary = beam.rock
		if not moved.has(rock.id):
			var direction: Vector2 = beam.direction
			var recoil := (direction * (0.5 + 0.5 * sin(seconds * 39.0)) + direction.orthogonal() * sin(seconds * 53.0) * 0.55) * minf(3.0, rock.radius * 0.025)
			moved[rock.id] = recoil
			var visual: Node2D = rock.visual
			visual.position += recoil
		beam.hit += moved[rock.id]

func draw(canvas: CanvasItem, seconds: float, zoom: float, quality: int) -> void:
	for beam in beams:
		_draw_beam(canvas, beam.start, beam.hit, beam.direction, seconds, zoom, quality)

static func _draw_beam(canvas: CanvasItem, start: Vector2, hit: Vector2, direction: Vector2, seconds: float, zoom: float, quality: int) -> void:
	var pulse := 0.76 + 0.16 * sin(seconds * 24.0) + 0.08 * sin(seconds * 53.0)
	var width := maxf(3.6, 1.25 / zoom) * pulse
	canvas.draw_line(start, hit, Color(0.19, 0.55, 1.0, 0.18), width * 4.6, true)
	canvas.draw_line(start, hit, Color(0.24, 0.86, 1.0, 0.64), width * 2.0, true)
	canvas.draw_line(start, hit, Color("d7fbff"), width, true)
	canvas.draw_circle(start, width * 1.4, Color(0.52, 0.88, 1.0, 0.75), true, -1.0, true)
	canvas.draw_circle(hit, width * 3.8, Color(1.0, 0.38, 0.10, 0.19), true, -1.0, true)
	canvas.draw_circle(hit, width * 1.95, Color("ff933e"), true, -1.0, true)
	canvas.draw_circle(hit, width * 1.05, Color("ffffdb"), true, -1.0, true)
	if quality == 0 or zoom * 40.0 < 2.0:
		return
	var cross := direction.orthogonal()
	var length := start.distance_to(hit)
	# Evaluate short-lived particles from their current cycle instead of keeping per-frame emitters.
	for i in range(14 if quality > 1 else 7):
		var phase := seconds * (3.1 + 0.08 * i) + i * 0.618
		var age := fposmod(phase, 1.0)
		var spread := sin(floorf(phase) * 12.9898 + i * 78.233)
		var origin := hit if i % 3 != 0 else start.lerp(hit, fposmod(i * 0.382 + floorf(phase) * 0.31, 1.0))
		var velocity := -direction * minf(length * 0.65, 20.0 + absf(spread) * 56.0) + cross * spread * 66.0
		var spark := origin + velocity * age
		var colour := Color("fff3a6").lerp(Color("ff5026"), age)
		colour.a = (1.0 - age) * 0.92
		canvas.draw_line(spark - velocity * minf(age, 0.11), spark, colour, maxf(1.3, width * 0.54) * (1.0 - age * 0.7), true)
