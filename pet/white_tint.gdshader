// Turns a sprite into a white silhouette (alpha kept). Used for the head and tail
// on the evolution screen (design §5.5); segments get the same from palette_swap.
shader_type canvas_item;

uniform float white = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb = mix(c.rgb, vec3(1.0), white);
	COLOR = c;
}
