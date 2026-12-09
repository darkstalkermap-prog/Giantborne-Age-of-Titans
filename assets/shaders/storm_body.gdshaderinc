// The Stormcaller's own body and its plates: what storm_body.gdshader and storm_body_plate.gdshader share (see the
// first for what it draws). STORM_PLATE: both faces drawn, the hollow side dark.

// DESK1: a vertex colour authored as a screen (sRGB) colour, in the space the renderer lights in: unchanged on the
// web's compatibility renderer (its output is sRGB), made linear on the desktop's Forward+.
vec3 desk_vc(vec3 c, bool srgb_out) {
	return srgb_out ? c : mix(pow((c + vec3(0.055)) * (1.0 / (1.0 + 0.055)), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float paint_gain = 0.7;   // (a sheet's paint is lit for a studio: under the game's sun it bleaches)
uniform float graft_gain = 0.7;
uniform float wet : hint_range(0.0, 1.0) = 0.6;
uniform float roughness : hint_range(0.0, 1.0) = 0.8;
uniform vec3 rim_color : source_color = vec3(0.62, 0.70, 0.82);
uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float glow_energy : hint_range(0.0, 8.0) = 0.9;
uniform vec3 glow_color : source_color = vec3(0.36, 0.62, 1.0);
uniform vec3 stone_color : source_color = vec3(0.30, 0.46, 0.95);
uniform float paint_glow : hint_range(0.0, 1.0) = 0.0;
uniform float blue_from : hint_range(0.0, 1.0) = 0.04;
uniform float blue_to : hint_range(0.0, 1.0) = 0.12;
uniform float bright_from : hint_range(0.0, 1.0) = 0.5;
uniform float crack : hint_range(0.0, 1.0) = 0.0;
uniform float crack_scale = 1.0;   // (the cracks' cells for a smaller titan: the Bastion Titan wears this shader too)
uniform float storm_light : hint_range(0.0, 1.0) = 1.0;   // (0: nothing of him is the storm's - no stone, no lit eyes)
uniform float crack_width = 1.0;   // (a split's breadth: stone's cracks gape wider than a casting's)
uniform float scar_gain : hint_range(0.0, 1.0) = 0.55;   // (the lightning's pale scars on bare, unpainted skin; 0: none)
uniform float plate_light : hint_range(0.0, 1.0) = 0.0;   // (1: all of this mesh is lit, no mark needed - the Frostbound's heart-ice)
uniform vec3 crack_color : source_color = vec3(0.015, 0.015, 0.02);   // (a split's inside: dark in bronze and stone; ice splits white)
uniform float crack_lip = 1.5;   // (the split's lips against the plate's paint: lit torn metal, or - under 1 - the shade round a white split in ice)
// (the Rootwarden: `sap` 1 on the bare skin under a bark plate - raw amber wood along a grain, glowing; `charred` - that
//  wood seared black, embers in it, no glow; `grow` under 1 on a plate - regrowing over its wound: eaten away in
//  patches, fresh green bark at the edge of what is there, nothing at 0)
uniform float sap : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sap_color : source_color = vec3(1.0, 0.6, 0.2);
uniform float sap_glow : hint_range(0.0, 8.0) = 1.25;
uniform float charred : hint_range(0.0, 1.0) = 0.0;
uniform float grow : hint_range(0.0, 1.0) = 1.0;
uniform vec3 grow_color : source_color = vec3(0.40, 0.52, 0.22);
// (the Worldbreaker: `wrath` - a cold light rising in the darkest seams of his painted stone, as far as `wrath_glow`
//  lets it (0 for everyone else); `life` - all his light, the eyes' too, going out at his fall)
uniform float wrath : hint_range(0.0, 1.0) = 0.0;
uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float wrath_glow : hint_range(0.0, 8.0) = 0.0;
uniform vec3 wrath_color : source_color = vec3(0.7, 0.84, 1.0);
uniform vec4 tint = vec4(1.0, 1.0, 1.0, 0.0);
uniform vec3 flash = vec3(0.0);

float sb_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float sb_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sb_hash(i), sb_hash(i + vec2(1.0, 0.0)), f.x), mix(sb_hash(i + vec2(0.0, 1.0)), sb_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How far to the nearest edge of a net of cells (a casting's splits run along them).
float sb_cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			float d = length(g + vec2(sb_hash(i + g), sb_hash(i + g + 17.3)) - f);
			if (d < d1) {
				d2 = d1;
				d1 = d;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return d2 - d1;
}

void fragment() {
	vec3 paint = texture(albedo_tex, UV).rgb;
	float net = COLOR.a;
	float mottle = 0.62 + 0.76 * (0.6 * sb_noise(UV2 * 2.6) + 0.4 * sb_noise(UV2 * 7.3 + 3.7));
	// (the lightning's pale scars run on over the grafted hands: thin lines where a slow noise crosses its middle)
	float scar = (1.0 - smoothstep(0.0, 0.035, abs(sb_noise(UV2 * 1.9 + 11.0) - 0.5))) * smoothstep(0.35, 0.6, sb_noise(UV2 * 0.9 + 5.0));
	vec3 graft = desk_vc(COLOR.rgb, OUTPUT_IS_SRGB) * graft_gain * mottle;
	graft = mix(graft, vec3(0.62, 0.63, 0.68) * graft_gain, scar * scar_gain);
	vec3 at = mix(graft, paint * paint_gain, net);
	// a plate cut out of the skin (StormcallerModel.set_plate_crack): dark splits across it, laid in the rest
	// coordinate - a first net as it cracks, a second, finer one when little holds it
	if (crack > 0.001) {
		// (the rest coordinate is in his own metres: cells of 3.2 m, then of 1.3 m, split 0.1 to 0.2 m wide - seen
		//  from the ground - a little bent so no split runs ruled)
		vec2 rest = UV2 / crack_scale;
		vec2 at2 = rest + 0.35 * vec2(sb_noise(rest * 0.7 + 3.0), sb_noise(rest * 0.7 + 19.0));
		float w = mix(0.05, 0.10, crack) * crack_width;
		float e1 = sb_cells(at2 / 3.2 + 31.0) * 3.2;
		float e2 = sb_cells(at2 / 1.3 + 57.0) * 1.3;
		float fine = smoothstep(0.6, 0.85, crack);
		float split = max(1.0 - smoothstep(w * 0.5, w, e1), (1.0 - smoothstep(w * 0.35, w * 0.7, e2)) * fine);
		// (the split's lips: torn metal catches the light beside the dark)
		float lip = max(1.0 - smoothstep(w, w * 2.4, e1), (1.0 - smoothstep(w * 0.7, w * 1.7, e2)) * fine);
		at = mix(at, at * crack_lip + 0.03, clamp(lip - split, 0.0, 1.0) * 0.6);
		at = mix(at, crack_color, split);
	}
	// the sapwood: raw wood, its grain a stretched noise in the rest coordinate (metres) from dark heartwood to pale
	// amber, lit through by thin veins of sap where a slow noise crosses its middle (all glow, it was one flat orange)
	vec3 wood_emit = vec3(0.0);
	if (sap > 0.001) {
		float grain = smoothstep(0.25, 0.75, 0.7 * sb_noise(vec2(UV2.x * 0.5, UV2.y * 3.0) + 7.0) + 0.3 * sb_noise(UV2 * 1.7 + 2.0));
		vec3 wood = mix(vec3(0.30, 0.13, 0.04), sap_color, 0.3 + 0.7 * grain);
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(sb_noise(UV2 * 0.9 + 13.0) - 0.5));
		at = mix(at, wood * paint_gain, sap);
		wood_emit = sap_color * sap * sap_glow * (0.08 + 0.12 * grain + 0.9 * vein);
	}
	if (charred > 0.001) {
		float ember = smoothstep(0.74, 0.92, sb_noise(UV2 * 2.3 + 41.0)) * (0.65 + 0.35 * sin(TIME * 2.7 + UV2.x * 0.8));
		at = mix(at, vec3(0.03, 0.025, 0.02), charred);
		wood_emit = mix(wood_emit, vec3(1.0, 0.34, 0.07) * ember * 1.2, charred);
	}
#ifdef STORM_PLATE
	// (regrowing: patches of a slow noise above `grow` are not there yet; fresh green bark round what is)
	if (grow < 0.999) {
		float n = 0.65 * sb_noise(UV2 * 0.8 + 23.0) + 0.35 * sb_noise(UV2 * 2.6 + 5.0);
		if (n > grow) {
			discard;
		}
		at = mix(at, grow_color * paint_gain * (0.7 + 0.5 * n), 1.0 - smoothstep(0.0, 0.07, grow - n));
	}
	// (the hollow side of the shell: dark, unpainted)
	if (!FRONT_FACING) {
		at = vec3(0.07, 0.065, 0.06) * mottle;
		net = 0.0;
	}
#endif
	float lum = dot(paint, vec3(0.299, 0.587, 0.114));
	// the storm's light: the stone (marked on the vertices; its bronze setting, red over blue in the paint, is not it),
	// and on the head what the paint shows bright and blue
	float marked = max((1.0 - smoothstep(0.25, 0.75, COLOR.r)) * storm_light, plate_light);
	float stone = (1.0 - paint_glow) * net * marked * (1.0 - smoothstep(0.05, 0.14, paint.r - paint.b));
	float eyes = paint_glow * marked * smoothstep(blue_from, blue_to, paint.b - paint.r) * smoothstep(bright_from, bright_from + 0.2, lum);
	at = mix(at, stone_color * (0.25 + 1.6 * lum) * paint_gain, stone * 0.8);
	float flick = 0.75 + 0.25 * sin(TIME * 23.0 + lum * 9.0) * sin(TIME * 7.0);
	vec3 emit = glow_color * (0.3 + 1.4 * lum) * max(stone, eyes) * glow_energy * (0.35 + 2.4 * charge * flick) * life;
	if (wrath_glow > 0.001) {
		float seam = 1.0 - smoothstep(0.05, 0.17, lum);
		emit += wrath_color * seam * net * wrath * life * wrath_glow;
	}
	// the wet sheen at grazing angles (the rain on him), a cold sky in it
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(at, rim_color * 0.55, fres * wet * 0.35);
	ALBEDO = col * mix(vec3(1.0), tint.rgb, clamp(tint.a, 0.0, 1.0));
	ROUGHNESS = clamp(roughness - 0.18 * wet, 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.4;
	EMISSION = flash + emit + wood_emit;
}
