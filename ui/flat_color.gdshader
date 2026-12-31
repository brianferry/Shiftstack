shader_type canvas_item;
// The picture's shape in one flat color: the outline round a locked class.

uniform vec4 ink : source_color;

void fragment() {
	COLOR = vec4(ink.rgb, texture(TEXTURE, UV).a * ink.a);
}
