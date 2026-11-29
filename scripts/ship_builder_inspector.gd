extends PanelContainer
## Ship readout, kept separate from the blueprint canvas and its input handling.

const STYLE := preload("res://scripts/fleet_order_panel.gd")
const WARNING := Color("ffd88e")
const SECTIONS := {
	"Blueprint": ["Class", "Length", "Width", "Components", "Mass", "Hull"],
	"Flight performance": ["Acceleration", "Top speed", "Rotation speed", "Boost speed", "Hyperdrive speed"],
	"Systems": ["Spare power", "Shield capacity", "Shield recharge", "Weapon power", "Cargo capacity", "Mining rate", "Crew need / capacity"],
}

var readiness: Label
var reason: Label
var power_readout: Label
var crew_readout: Label
var readout: Array[Label] = []
var _values: Array = []
var _error := "\n"

func _ready() -> void:
	add_theme_stylebox_override("panel", STYLE.surface(Color("101c24"), STYLE.EDGE, 10, 12, 12))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	STYLE.label(column, "Ship stats", 19, STYLE.INK)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", STYLE.surface(Color("14232c"), Color("294450"), 8, 10, 9))
	column.add_child(card)
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 3)
	card.add_child(summary)
	STYLE.label(summary, "FLIGHT READINESS", 11, STYLE.MUTED)
	readiness = STYLE.label(summary, "Checking blueprint…", 15, STYLE.INK)
	reason = STYLE.label(summary, "", 12, STYLE.INK)
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var metrics := VBoxContainer.new()
	metrics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics.add_theme_constant_override("separation", 10)
	scroll.add_child(metrics)
	for section: String in SECTIONS:
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 4)
		metrics.add_child(group)
		STYLE.label(group, section.to_upper(), 11, STYLE.ACCENT)
		for caption: String in SECTIONS[section]:
			var row := HBoxContainer.new()
			group.add_child(row)
			var key := STYLE.label(row, caption, 12, STYLE.MUTED)
			key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var value := STYLE.label(row, "—", 13, STYLE.INK)
			value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			if caption == "Spare power":
				power_readout = value
			elif caption == "Crew need / capacity":
				crew_readout = value
				key.tooltip_text = "Advisory only. Hull size and installed systems increase crew needs; quarters add berths."
			readout.append(value)

func update_readout(values: Array, error: String, deficit: bool) -> void:
	if error != _error:
		_error = error
		readiness.text = "Ready to launch" if error.is_empty() else "Not flight-ready"
		readiness.add_theme_color_override("font_color", STYLE.ACCENT if error.is_empty() else WARNING)
		reason.text = error
		reason.visible = not error.is_empty()
	var power_ink := WARNING if deficit else STYLE.INK
	if power_readout.get_theme_color("font_color") != power_ink:
		power_readout.add_theme_color_override("font_color", power_ink)
	if values != _values:
		_values = values
		for index in readout.size():
			readout[index].text = values[index]
			readout[index].tooltip_text = values[index]
		crew_readout.add_theme_color_override("font_color", WARNING if crew_readout.text.ends_with("(short)") else STYLE.INK)
