extends SceneTree

const MODULES := preload("res://scripts/ship_modules.gd")
const BUILDER := preload("res://scripts/ship_builder.gd")
const LIBRARY := preload("res://scripts/ship_design_library.gd")
const FX := preload("res://scripts/mining_effects.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	assert(await _check_blocks())
	assert(await _check_cargo_art())
	assert(await _check_mining_effects())
	print("Ship equipment, decoration paint, and mining presentation checks passed.")
	quit()

func _check_blocks() -> bool:
	var hull := {"type":"retro_plain", "fine_grid":true, "x":0, "y":0, "width":16, "height":8, "rotation":0}
	var builder := BUILDER.new()
	builder.initial_parts = [hull]
	root.add_child(builder)
	await process_frame
	assert(MODULES.stats(builder.parts).cargo == MODULES.BASE_CARGO)
	assert(MODULES.stats(builder.parts).crew_required == 1)
	assert(MODULES.stats(builder.parts).crew_capacity == 3)
	assert(not builder.palette_buttons.crew_quarters.visible and builder.palette_buttons.cargo_exterior.visible)
	builder._choose_view(true)
	assert(builder.palette_buttons.crew_quarters.visible and not builder.palette_buttons.cargo_exterior.visible)
	builder.palette_buttons.crew_quarters.pressed.emit()
	builder._place_at(Vector2i(0, 0))
	builder._place_at(Vector2i(-4, 0)) # Can't float inside an uncovered slot.
	builder.palette_buttons.cargo_interior.pressed.emit()
	builder._place_at(Vector2i(4, 0))
	assert(builder.parts.size() == 3 and builder.parts[1].layer == "interior")
	assert(MODULES.stats(builder.parts).crew_capacity == 7)
	assert(MODULES.stats(builder.parts).cargo == MODULES.BASE_CARGO + 120)
	builder.queue_redraw()
	await process_frame

	builder._choose_view(false)
	builder.palette_buttons.cargo_exterior.pressed.emit()
	builder._place_at(Vector2i(16, 0))
	assert(builder.parts.size() == 4 and builder.parts.back().layer == "exterior")
	assert(MODULES.stats(builder.parts).cargo == MODULES.BASE_CARGO + 120 + 240)
	for i in MODULES.SURFACE_DECORATIONS.size():
		var kind: String = MODULES.SURFACE_DECORATIONS[i]
		builder.palette_buttons[kind].pressed.emit()
		builder._place_at(Vector2i(i, 1))
		assert(builder.parts.back().type == kind)
	builder.paint_button.button_pressed = true
	builder.paint_picker.color = Color("cb6944")
	for i in MODULES.SURFACE_DECORATIONS.size():
		builder._paint_at(Vector2i(i, 1))
		assert(builder.parts[4 + i].paint == "cb6944")
	assert(not builder.parts[0].has("paint") and not builder.parts[0].has("cell_paints"))
	builder._paint_at(Vector2i(0, 1), true)
	assert(not builder.parts[4].has("paint"))
	assert(MODULES.validate(builder.parts, false) == "")
	var restored := LIBRARY.restore_design(JSON.parse_string(JSON.stringify(builder.parts)))
	assert(restored.size() == builder.parts.size() and restored.back().paint == "cb6944")
	var wrong_layer: Array = builder.parts.duplicate(true)
	wrong_layer[3].layer = "interior"
	assert("layer" in MODULES.validate(wrong_layer, false))
	wrong_layer = builder.parts.duplicate(true)
	wrong_layer[2].layer = "exterior"
	assert("layer" in MODULES.validate(wrong_layer, false))
	var large_hull := hull.duplicate()
	large_hull.width = 128
	large_hull.height = 12
	var large := [large_hull]
	var unarmed_need: int = MODULES.stats(large).crew_required
	assert(unarmed_need > MODULES.CABIN_CREW_CAPACITY)
	for i in 4:
		large.append({"type":"reactor", "fine_grid":true, "layer":"interior", "x":i * 4, "y":0, "rotation":0})
	large.append({"type":"turret_base", "fine_grid":true, "turret":"railgun", "x":0, "y":-4, "rotation":0})
	assert(MODULES.stats(large).crew_required > unarmed_need)
	builder.queue_redraw()
	await process_frame
	builder.free()
	return true

func _check_cargo_art() -> bool:
	var bay := {"type":"cargo_interior", "layer":"interior", "fine_grid":true, "x":0, "y":0,
		"width":8, "height":4, "rotation":1, "flip_x":true, "cutouts":{"7,3":true}}
	var window := {"type":"window_wedge", "fine_grid":true, "x":0, "y":0, "width":8, "height":4, "rotation":0}
	var context := MODULES.window_render_context([window, bay])
	var canvas := Node2D.new()
	root.add_child(canvas)
	var drew := [false]
	canvas.draw.connect(func():
		MODULES.draw_part(canvas, bay, Vector2(20, 20))
		MODULES.draw_part(canvas, window, Vector2(20, 80), 1.0, 1.0, Color.WHITE, 1.0, false, context)
		drew[0] = true
	)
	await process_frame
	await process_frame
	assert(drew[0] and MODULES.cargo_bay_texture.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED)
	canvas.free()
	return true

func _check_mining_effects() -> bool:
	var fx := FX.new()
	var rock := Node2D.new()
	root.add_child(fx)
	root.add_child(rock)
	var shape := PackedVector2Array([Vector2(-20, -20), Vector2(20, -20), Vector2(20, 20), Vector2(-20, 20)])
	var asteroid := {"id":"test", "position":Vector2(180, 100), "shape":shape, "radius":20.0, "visual":rock}
	var view := Rect2(0, 0, 300, 200)
	assert(FX.contact(Vector2(-120, 0), shape).is_equal_approx(Vector2(-20, 0)))
	fx.add_beam(Vector2(60, 100), 12.0, asteroid, view)
	assert(fx.beams.size() == 1 and fx.beams[0].start == Vector2(72, 100) and fx.beams[0].hit == Vector2(160, 100))
	fx.animate_rocks(0.15)
	assert(rock.position != Vector2.ZERO and fx.beams[0].hit.is_equal_approx(Vector2(160, 100) + rock.position))
	assert(fx.firing_level > 0.0 and fx.impact_level > 0.0 and fx.firing.stream != fx.impact.stream)
	for player in [fx.firing, fx.impact]:
		var stream: AudioStreamWAV = player.stream
		assert(stream.format == AudioStreamWAV.FORMAT_16_BITS and not stream.stereo)
		assert(stream.loop_end == int(stream.mix_rate * stream.get_length()))
	fx.update_audio(true)
	assert(fx.firing.playing and fx.impact.playing)
	rock.draw.connect(func(): fx.draw(rock, 0.15, 1.0, 2))
	await process_frame
	await process_frame
	fx.reset_frame()
	fx.update_audio(true)
	assert(fx.beams.is_empty() and not fx.firing.playing and not fx.impact.playing)
	# Let the audio thread release stopped loop playbacks before tearing down the tree.
	await create_timer(0.08).timeout
	fx.free()
	rock.free()
	return true
