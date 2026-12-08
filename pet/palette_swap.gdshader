// Palette swap for the repeated body segment (SPEC §2, §5 band_palettes).
// The segment is drawn once in 3 magenta "key" colors; this swaps them for one
// color set (even segments use sets[0], odd use sets[1]). Every other color
// (outline, legs) passes through. A missed key color stays magenta on purpose.
shader_type canvas_item;

uniform vec3 key0;
uniform vec3 key1;
uniform vec3 key2;
uniform vec3 set0;
uniform vec3 set1;
uniform vec3 set2;
// 0 = normal colours, 1 = a white silhouette (evolution screen, design §5.5).
uniform float white = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (distance(c.rgb, key0) < 0.01) {
		c.rgb = set0;
	} else if (distance(c.rgb, key1) < 0.01) {
		c.rgb = set1;
	} else if (distance(c.rgb, key2) < 0.01) {
		c.rgb = set2;
	}
	c.rgb = mix(c.rgb, vec3(1.0), white);
	COLOR = c;
}
