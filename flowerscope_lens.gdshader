shader_type canvas_item;
render_mode unshaded;

uniform float fog : hint_range(0.0, 1.0) = 0.0;
uniform float elapsed = 0.0;
uniform sampler2D view_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec2 p = (UV - 0.5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float radius = length(p);
	vec3 shell = vec3(.028,.054,.069);
	vec3 brass = vec3(.86,.66,.32);
	float rim = smoothstep(.448, .451, radius) - smoothstep(.457, .461, radius);
	float ticks = step(.96, cos(atan(p.y,p.x) * 48.0)) * step(.423,radius) * step(radius,.436);
	vec3 frame = mix(shell, brass, rim * .72 + ticks * .7);
	if (radius < .422) {
		vec2 uv = SCREEN_UV;
		float shine = 0.0;
		if (fog > 0.0) {
			// Refracting beads accelerate and slide down the lens.
			float drift = sin(floor(p.x*16.0) * 19.43);
			vec2 grid = p*vec2(16.0,10.0) - vec2(0.0,drift+elapsed*(.7+.45*drift));
			vec2 seed = fract(sin(floor(grid)*mat2(vec2(13.3,12.3),vec2(8.5,36.3)))*628.25);
			vec2 q = (fract(grid) - .5 + (seed-.5)*.40) / (.38+.94*seed.y);
			float drop = 1.0 - smoothstep(.13,.18,length(q));
			uv += q * .13 * drop * fog;
			shine = (1.0-smoothstep(.02,.055,length(q+vec2(.055,.09)))) * fog;
		}
		vec3 scene = textureLod(view_tex,uv,4.7*fog).rgb;
		scene = mix(scene,vec3(.83,.94,1.0),.58*fog) + shine*.39;
		vec2 aim = abs(p);
		float mark = (1.0-step(.0015,min(aim.x,aim.y))) * step(.024,radius) * step(radius,.081);
		scene *= 1.0 - .48 * mark;
		frame = mix(scene,shell,.43*smoothstep(.33,.422,radius));
	}
	COLOR = vec4(frame,1.0);
}
