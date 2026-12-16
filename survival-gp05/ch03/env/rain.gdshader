shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 weather_state;
uniform float rainfall;
uniform float snowfall=0.;
varying float intensity;
void vertex(){
    vec3 size=vec3(19.,11.,19.);
    float speed=mix(9.0+INSTANCE_CUSTOM.a*4.,.75+INSTANCE_CUSTOM.a*.94,snowfall);
    // Fine drizzle and slow, windblown snow share the same emitter.
    float flutter=sin(TIME*2.7+INSTANCE_CUSTOM.x*148.)*snowfall;
    vec3 delta=vec3(weather_state.w*1.32+.25*flutter,-TIME*speed,-TIME*.72+.13*flutter);
    vec3 local=mod(INSTANCE_CUSTOM.xyz*size+delta-CAMERA_POSITION_WORLD,size)-size*.5;
    float d=length(local);
    vec3 side=INV_VIEW_MATRIX[0].xyz;
    vec3 tip=vec3(-.42*weather_state.z,1.,.06);
    float thickness=mix(.006+d*.001,.026+d*.0027,snowfall)*(.77+.66*INSTANCE_CUSTOM.a);
    float streak=mix(.155+.18*INSTANCE_CUSTOM.a,.025+.036*INSTANCE_CUSTOM.a,snowfall);
    vec3 point=local+side*VERTEX.x*thickness+tip*VERTEX.y*streak;
    POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*point,1.);
    intensity=rainfall*smoothstep(.52,1.45,d)*(1.-smoothstep(6.,9.45,d))*(.19+.43*INSTANCE_CUSTOM.a+.13*snowfall);
}
void fragment(){
    ALBEDO=mix(vec3(.72,.82,.96),vec3(.94,.96,1.),snowfall);
    ALPHA=intensity*mix((1.-abs(UV.y*2.-1.)),1.-smoothstep(.05,.5,length(UV-.5)),snowfall);
}
