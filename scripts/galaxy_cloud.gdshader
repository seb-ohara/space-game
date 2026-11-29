shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float rotation;
uniform float phase;
uniform float winding;
uniform int arms = 2;
uniform float lane_scale = 1.0;
uniform float opacity = 1.0;
uniform float growth = 1.0;
uniform bool atlas_detail = false;

float hash_point(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float cloud_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 u = fract(p);
	vec2 f = u * u * u * (u * (u * 6.0 - 15.0) + 10.0);
	return mix(mix(hash_point(i), hash_point(i + vec2(1.0, 0.0)), f.x),
		mix(hash_point(i + vec2(0.0, 1.0)), hash_point(i + 1.0), f.x), f.y);
}

// Fade detail above the pixel sampling limit. Zooming in reveals finer structure
// instead of enlarging a baked texture or aliasing the smallest dust lanes.
float sampled_noise(vec2 p, float frequency, float footprint) {
	float footprint_in_cells = footprint * frequency;
	if (footprint_in_cells >= 0.83) {
		return 0.5;
	}
	float detail = 1.0 - smoothstep(0.30, 0.83, footprint_in_cells);
	return mix(0.5, cloud_noise(p * frequency), detail);
}

float bell(float x) {
	return exp(-x * x);
}

float arm_angle(float r, int index) {
	return rotation + TAU * float(index) / float(arms) + winding * pow(r, 0.7)
		+ 0.085 * sin(r * 13.0 + phase + float(index) * 2.1);
}

// Use a stratified field of discrete points rather than converting noise to white grain.
// Subpixel stars conserve their light; invisible frequencies fade into their diffuse disc.
vec2 stellar_points(vec2 p, float frequency, float footprint) {
	float pixel = footprint * frequency;
	if (pixel >= 1.35) {
		return vec2(0.0);
	}
	vec2 cell = floor(p * frequency);
	vec2 offset = vec2(hash_point(cell + 18.7), hash_point(cell - 27.3));
	vec2 to_star = fract(p * frequency) - mix(vec2(0.19), vec2(0.81), offset);
	float flux = pow(hash_point(cell + 8.91), 5.4);
	float intrinsic = mix(0.038, 0.080, flux);
	float width = max(intrinsic, pixel * 0.48);
	float area = intrinsic * intrinsic / (width * width);
	float visibility = 1.0 - smoothstep(0.50, 1.35, pixel);
	float shape = bell(length(to_star) / width);
	float halo = bell(length(to_star) / (width * 2.3));
	return vec2(shape, halo) * flux * area * visibility;
}

vec3 atlas_cloud(vec2 p, float r, float footprint) {
	vec2 seed = vec2(1.73, -2.47) * (phase + rotation * 0.73);
	vec2 bend = vec2(cloud_noise(p * 5.2 + seed), cloud_noise(p.yx * 6.8 - seed)) - 0.5;
	vec2 q = p + bend * 0.115 * smoothstep(0.02, 0.37, r);
	float t = atan(q.y, q.x + 0.00001);
	float qr = length(q);
	// Different scales of structure share a shear, like material stretched along an orbit.
	float shear = (0.48 + 0.86 * qr) * winding;
	vec2 s = mat2(vec2(cos(shear), -sin(shear)), vec2(sin(shear), cos(shear))) * q + seed;
	float complexes = sampled_noise(s, 17.0, footprint * 1.8);
	float mottles = sampled_noise(q - seed, 48.0, footprint);
	float threads = sampled_noise(s + 0.8, 96.0, footprint * 1.8);
	float grains = sampled_noise(s - 2.3, 245.0, footprint * 1.8);
	float patch = 0.52 * complexes + 0.28 * mottles + 0.15 * threads + 0.05 * grains;
	float ragged_edge = 1.0 - smoothstep(0.74, 1.10, r + (complexes - 0.5) * 0.18);
	float outer_disc = exp(-r * 1.95) * ragged_edge;
	float arm_light = 0.0;
	float birth_sites = 0.0;
	float dust_lanes = 0.0;
	float turn = sign(winding);
	int opposite = arms / 2;
	float coil = rotation + winding * pow(qr, 0.7);
	float ripple = qr * 13.0 + phase;
	for (int i = 0; i < arms; i++) {
		float index = float(i);
		bool dominant = i == 0 || i == opposite;
		float profile = cloud_noise(vec2(r * 6.4, index + phase));
		float start = dominant ? 0.18 : 0.28 + 0.12 * profile;
		float end = dominant ? 0.99 - 0.06 * profile : 0.68 + 0.24 * profile;
		float taper = smoothstep(start - 0.10, start + 0.095, r) * (1.0 - smoothstep(end - 0.25, end + 0.12, r));
		float strength = (dominant ? (i == 0 ? 1.0 : 0.79) : 0.25) * taper;
		float centerline = coil + TAU * index / float(arms) + 0.085 * sin(ripple + index * 2.1);
		float d = mod(t - centerline + PI, TAU) - PI;
		// Signed transverse distance. The crest of a primary arm can split and
		// reconnect, while weaker arms break into short sections and feathers.
		float cross_arm = d * max(qr, 0.15) * turn;
		float width = mix(0.048, 0.094, profile) * (dominant ? 1.0 : 0.71);
		float ridge = cross_arm + (mottles - 0.5) * 0.036 + (threads - 0.5) * 0.017;
		float main_band = bell(ridge / width);
		float fork_gap = 0.041 + 0.115 * smoothstep(0.31, 0.76, r) + 0.024 * profile;
		float fork = bell((ridge + fork_gap) / (width * 0.56)) * smoothstep(0.30, 0.62, complexes);
		arm_light += (main_band + fork * 0.67) * strength * (0.29 + 1.0 * smoothstep(0.25, 0.72, patch));
		birth_sites += (bell((ridge + 0.018) / (width * 0.61)) + fork * 0.63) * strength;
		// Dust is foreground optical depth, not a colored stripe of light.
		float edge = ridge - width * (0.64 + 0.41 * complexes);
		float trunk = bell(edge / (0.009 + 0.009 * mottles));
		float filaments = bell((edge - 0.022 - 0.021 * complexes) / 0.009);
		dust_lanes += (trunk + 0.70 * filaments) * (0.32 + 0.68 * threads) * strength;
	}
	float density = min(1.3, birth_sites) * ragged_edge;
	float old_disc = outer_disc * (0.093 + 0.13 * smoothstep(0.25, 0.76, patch));
	float crests = arm_light * outer_disc;
	float bar_angle = arm_angle(0.18, 0);
	vec2 bar = vec2(dot(p, vec2(cos(bar_angle), sin(bar_angle))), dot(p, vec2(-sin(bar_angle), cos(bar_angle))));
	float bar_r = length(bar * vec2(0.90, 1.32));
	float bulge = exp(-pow(bar_r / 0.204, 1.32));
	float core = exp(-pow(bar_r / 0.042, 1.24));
	float knot = smoothstep(0.59, 0.86, patch + (threads - 0.5) * 0.22);
	float emission = smoothstep(0.64, 0.82, 0.50 * mottles + 0.50 * grains) * knot * density;
	float dusty_disc = (0.11 + 1.48 * dust_lanes) * smoothstep(0.33, 0.70, 0.49 * mottles + 0.51 * threads);
	float optical_depth = dusty_disc * (0.55 + 0.45 * ragged_edge);
	vec3 transmission = exp(-optical_depth * vec3(0.73, 1.08, 1.56));
	vec3 light = vec3(1.0, 0.77, 0.54) * (0.69 * bulge) + vec3(1.0, 0.91, 0.73) * (2.6 * core);
	light += vec3(0.69, 0.67, 0.65) * old_disc;
	light += mix(vec3(0.45, 0.55, 0.76), vec3(0.71, 0.80, 0.94), knot) * crests * 0.87;
	light += vec3(1.0, 0.53, 0.48) * emission * 0.65;
	vec2 coarse = stellar_points(p + seed, 174.0, footprint);
	vec2 fine = stellar_points(p - seed * 0.91, 403.0, footprint);
	float stars = (coarse.x * 2.1 + fine.x + coarse.y * 0.13 + fine.y * 0.10) * (0.12 * outer_disc + density * (0.29 + 1.40 * knot));
	light += mix(vec3(0.50, 0.65, 0.98), vec3(0.92, 0.92, 1.0), knot) * stars;
	light *= transmission;
	return vec3(1.0) - exp(-light * opacity);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * 1.16;
	float r = length(p);
	vec3 light = vec3(0.0);
	if (atlas_detail) {
		float footprint = max(length(dFdx(p)), length(dFdy(p)));
		// Keep the luminous disc inside its footprint without paying for the black corners.
		if (r < 1.16) {
			light = atlas_cloud(p, r, footprint) * (1.0 - smoothstep(1.05, 1.16, r));
		}
	} else {
		float theta = atan(p.y, p.x + 0.00001);
		float arm_distance = PI;
		float dust_distance = PI;
		float clumps = 0.0;
		// Same centerline as GalaxyGenerator.cloud_arm_angle().
		for (int i = 0; i < arms; i++) {
			float d = mod(theta - arm_angle(r, i) + PI, TAU) - PI;
			if (abs(d) < arm_distance) {
				arm_distance = abs(d);
				clumps = 0.5 + 0.5 * sin(r * 37.0 + phase + float(i) * 1.9);
			}
			dust_distance = min(dust_distance, abs(d - sign(winding) * 0.12 * lane_scale));
		}
		float width = mix(0.28, 0.115, clamp(r, 0.0, 1.0)) * lane_scale;
		float n = cloud_noise(p * 17.0 + phase) * 0.62 + cloud_noise(p * 69.0 - phase) * 0.26
			+ cloud_noise(p * 180.0) * 0.12;
		float arm = exp(-pow(arm_distance / width, 2.0) * 0.65);
		float disc = smoothstep(0.09, 0.29, r) * (1.0 - smoothstep(0.68, 1.10, r));
		float lane = exp(-pow((dust_distance + (n - 0.5) * 0.14) / 0.052, 2.0));
		float gas = arm * disc * mix(0.62, 1.3, clumps) * (0.17 + n * n) * (1.0 - 0.64 * lane);
		float knots = pow(max(0.0, n * clumps), 2.2) * arm * disc;
		float bulge = exp(-r * 10.8) * (0.84 + n * 0.38);
		float core = exp(-pow(r * 17.0, 1.5));
		light = (vec3(0.16, 0.41, 0.76) * gas + vec3(0.62, 0.29, 0.52) * knots
			+ vec3(0.67, 0.36, 0.17) * bulge + vec3(0.27, 0.27, 0.22) * core) * opacity;
	}
	light *= 1.0 - smoothstep(growth - 0.15, growth + 0.15, r);
	COLOR = vec4(light, 0.0);
}
