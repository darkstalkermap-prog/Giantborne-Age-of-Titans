class_name JackIcons
extends RefCounted
## J1 (docs/systems/J1.md): the icons of Jack's gifts and the hearth coals, in IconBook's form - id -> [glyph, mark,
## colour] - kept beside IconBook's own table so the story adds its rows without editing it.

const ICONS := {
	"item.jack_lucky_bean": ["sprout", "", Color(0.36, 0.70, 0.30)],
	"item.jack_vine_coil": ["knot", "", Color(0.30, 0.52, 0.22)],
	"item.jack_felling_wedge": ["spike", "", Color(0.66, 0.68, 0.72)],
	"item.jack_golden_egg": ["geode", "glow", Color(0.96, 0.78, 0.34)],
	"item.jack_hearth_charm": ["kindle", "", Color(1.0, 0.66, 0.16)],
	"item.jack_hearth_coals": ["slag", "glow", Color(1.0, 0.48, 0.18)],
	"item.jack_harp_string": ["song", "", Color(0.96, 0.78, 0.34)],
	"item.jack_scorched_bark": ["bark", "", Color(0.34, 0.30, 0.30)],
	"item.jack_kings_horn": ["horn", "", Color(0.96, 0.78, 0.34)],
}
