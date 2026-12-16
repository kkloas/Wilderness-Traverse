shader_type spatial;
render_mode cull_back;

uniform bool stone = false;
uniform vec4 dark_tone : source_color = vec4(.075, .059, .046, 1.0);
uniform vec4 light_tone : source_color = vec4(.30, .16, .090, 1.0);
uniform vec4 weather_tone : source_color = vec4(.142, .106, .085, 1.0);
uniform vec3 footing_a;
uniform vec3 footing_b;
uniform vec3 footing_c;
varying vec3 world_p;
varying vec3 world_n;

float hash3(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(
		mix(mix(hash3(i), hash3(i+vec3(1,0,0)), f.x),
			mix(hash3(i+vec3(0,1,0)), hash3(i+vec3(1,1,0)), f.x), f.y),
		mix(mix(hash3(i+vec3(0,0,1)), hash3(i+vec3(1,0,1)), f.x),
			mix(hash3(i+vec3(0,1,1)), hash3(i+vec3(1,1,1)), f.x), f.y), f.z);
}

float runoff(vec3 p, vec3 root, float breakup) {
	vec3 delta = p-root;
	float r = length(delta.xz);
	float theta = atan(delta.z, delta.x + .000001);
	float fingers = sin(theta * 7.0 + breakup * .6) * .045 + .04 * cos(theta * 13.0);
	return (1.0-smoothstep(.13,.38,r + fingers)) * smoothstep(-.19,-.015,delta.y + breakup*.035);
}

void vertex() {
	world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Work near the origin to keep fine grain numerically stable.
	vec3 p = world_p - vec3(687.0,280.66,-905.0);
	float coarse = grain(p * 4.4);
	float mid = grain(p * 24.0);
	float footprint = max(length(dFdx(p)), length(dFdy(p)));
	float fine = mix(grain(p * 108.0), .5, smoothstep(.002,.015,footprint));
	float drip = grain(p * vec3(22.0,2.6,22.0));
	if (stone) {
		float ox = max(runoff(p,footing_a,mid),max(runoff(p,footing_b,mid),runoff(p,footing_c,mid)));
		float strata = sin((p.y + p.x*.10 - p.z*.14) * 49.0 + coarse * 4.1);
		float mineral = clamp(.72*coarse + mid*.24 + strata*.055 + fine*.11,0.0,1.0);
		vec3 grey = mix(dark_tone.rgb,light_tone.rgb,mineral);
		float ground_damp = 1.0 - smoothstep(-.01,.18,p.y);
		grey = mix(grey,grey*.67,ground_damp*.63);
		ALBEDO = mix(grey,weather_tone.rgb,clamp(ox*(.65+.48*drip),0.0,.86));
		ROUGHNESS = .89 + .08 * fine;
	} else {
		float patch = smoothstep(.26,.67,coarse*.59+mid*.25+drip*.21);
		float pit = smoothstep(.45,.78,fine*.69+mid*.31);
		vec3 oxide = mix(dark_tone.rgb,light_tone.rgb,patch*(.70+.30*max(world_n.y,0.0)));
		ALBEDO = mix(oxide,weather_tone.rgb,pit*.37) * (.88+.22*fine);
		METALLIC = mix(.40,.07,patch);
		ROUGHNESS = mix(.64,.96,clamp(patch*.82+pit*.22,0.0,1.0));
	}
}
