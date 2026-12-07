// J1 (docs/systems/J1.md): Jack's farm clothes, drawn as the next pass over his person.gdshader body (JackProps.
// dress_jack copies the body material's maps and palette here). Only the texels of the role atlas's cloth band
// (band_tex, as person.gdshader reads it) are drawn again - the rest is discarded - and those split by height in
// the body's own space (waist_y, the mesh's bounds): above it an undyed linen shirt, its sleeves rolled; below,
// brown wool trousers with two darker patches at the knees; over the shirt a pair of leather braces, front and back,
// over each shoulder. The atlas's own light pattern (its folds and seams) stays in all of it.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D band_tex : hint_default_black, filter_nearest, repeat_disable;
uniform vec3 shirt : source_color = vec3(0.74, 0.66, 0.52);
uniform vec3 trousers : source_color = vec3(0.40, 0.31, 0.22);
uniform vec3 patch_col : source_color = vec3(0.30, 0.27, 0.20);
uniform vec3 braces : source_color = vec3(0.24, 0.15, 0.09);
uniform float waist_y = 0.85;
uniform float shoulder_y = 1.3;
uniform float knee_y = 0.45;
uniform float brace_x = 0.085;
uniform float brace_w = 0.022;
uniform float half_width = 0.22;
uniform float normal_depth = 1.0;

varying vec3 mp;

void vertex() {
	mp = VERTEX;
}

void fragment() {
	ivec2 size = textureSize(band_tex, 0);
	ivec2 px = clamp(ivec2(UV * vec2(size)), ivec2(0), size - 1);
	int band = int(texelFetch(band_tex, px, 0).b * 5.0);
	if (band != 3) {
		discard;
	}
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 col;
	float rough = texture(orm_tex, UV).g;
	if (mp.y < waist_y) {
		col = trousers;
		// a patch on each knee, a little skewed, its stitched edge darker
		vec2 k = vec2(abs(mp.x) - half_width * 0.42, mp.y - knee_y);
		k = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * k;
		vec2 box = abs(k) - vec2(half_width * 0.24, 0.06);
		float in_patch = step(max(box.x, box.y), 0.0);
		float seam = in_patch * (1.0 - step(max(box.x, box.y), -0.008));
		col = mix(col, patch_col, in_patch);
		col *= 1.0 - seam * 0.35;
		rough = max(rough, 0.9);
	} else {
		col = shirt;
		// the braces: a strap over each shoulder, down the chest and the back to the trousers
		float lean = (mp.y - waist_y) / max(shoulder_y - waist_y, 0.01);
		float x = abs(mp.x) - brace_x * mix(1.0, 1.25, lean);
		float strap = (1.0 - smoothstep(brace_w * 0.8, brace_w, abs(x))) * step(mp.y, shoulder_y + 0.03);
		col = mix(col, braces, strap);
		rough = mix(rough, 0.6, strap);
		// a band of the trousers' waist showing over the hips
		col = mix(col, trousers * 0.9, 1.0 - smoothstep(0.0, 0.045, mp.y - waist_y));
	}
	ALBEDO = a * col;
	ROUGHNESS = rough;
	SPECULAR = 0.3;
	AO = texture(orm_tex, UV).r;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = normal_depth;
}
