shader_type spatial;
render_mode unshaded, fog_disabled;

// Packed by the plume renderer. The glow migrates from the core to the
// underside of each rising billow, leaving cooler, blue-grey ash on top.
varying vec3 dye;
void vertex() {
	dye = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	face *= sign(dot(face,NORMAL));
	vec3 n = mat3(INV_VIEW_MATRIX) * normalize(mix(face,NORMAL,0.36));
	float wrap = clamp(0.5 + 0.5 * dot(n, vec3(0.38,0.83,0.4)),0.0,1.0);
	float edge = pow(1.0-max(0.,dot(NORMAL,normalize(-VERTEX))),3.);
	vec3 soot = mix(vec3(.095,.09,.14),vec3(.43,.42,.47),wrap);
	vec3 dust = mix(vec3(.34,.26,.25),vec3(.92,.83,.69),wrap);
	vec3 smoke = mix(soot,dust,dye.y);
	smoke *= mix(vec3(.49,.57,.76),vec3(1.),dye.z);
	smoke += edge * vec3(.08,.089,.105);
	float t = dye.x - n.y * min(dye.x*.62,.23) + .055 * edge;
	vec3 fire = mix(vec3(.61,.125,.095),vec3(.99,.31,.065),smoothstep(.12,.48,t));
	fire = mix(fire,vec3(1.,.71,.11),smoothstep(.40,.74,t));
	fire = mix(fire,vec3(1.,.98,.75),smoothstep(.69,1.04,t));
	ALBEDO = mix(smoke,fire,smoothstep(.06,.33,t));
}
