shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 weather_state;
uniform float rainfall;
varying float intensity;
void vertex(){
    vec3 size=vec3(19.,11.,19.);
    float speed=9.0+INSTANCE_CUSTOM.a*4.;
    vec3 delta=vec3(weather_state.w*1.32,-TIME*speed,-TIME*.72);
    vec3 local=mod(INSTANCE_CUSTOM.xyz*size+delta-CAMERA_POSITION_WORLD,size)-size*.5;
    float d=length(local);
    vec3 side=INV_VIEW_MATRIX[0].xyz;
    vec3 tip=vec3(-.42*weather_state.z,1.,.06);
    vec3 point=local+side*VERTEX.x*(.0035+d*.00057)+tip*VERTEX.y*(.103+.119*INSTANCE_CUSTOM.a);
    POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*point,1.);
    intensity=rainfall*smoothstep(.52,1.45,d)*(1.-smoothstep(6.,9.45,d))*(.13+.35*INSTANCE_CUSTOM.a);
}
void fragment(){
    ALBEDO=vec3(.72,.82,.96);
    ALPHA=intensity*(1.-abs(UV.y*2.-1.));
}
