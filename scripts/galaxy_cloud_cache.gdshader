shader_type canvas_item;
render_mode unshaded, blend_add;

// The cached atlas contains emitted light, not opacity. Add it over the chart's
// existing starfield just as the live cloud shader did.
void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb, 1.0);
}
