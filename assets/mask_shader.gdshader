void fragment() {
	vec4 color = texture(TEXTURE, UV);
	// Use SCREEN_UV to sample the full-screen mask texture correctly
	vec4 mask = texture(mask_texture, SCREEN_UV);
	
	// Use the Red channel of the mask as Alpha (assuming we draw white on black)
	color.a = mask.r;
	
	COLOR = color;
}
