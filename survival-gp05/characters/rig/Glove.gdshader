shader_type spatial;
varying vec3 pos;
void vertex(){
	pos=VERTEX;
}
void fragment(){
	vec3 f=sin(pos*2600.);
	float grain=(f.x*f.y+f.z)*.06;
	ALBEDO=COLOR.rgb*(.40+grain);
	ROUGHNESS=.85+grain;
}
