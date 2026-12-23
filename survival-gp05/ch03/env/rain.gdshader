shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec4 weather_state;
uniform float rainfall;
uniform float snowfall=0.;
uniform vec3 hut_center=vec3(0.,-1000.,0.);
uniform vec2 hut_right=vec2(1.,0.);
varying float intensity;
varying float flake;
void vertex(){
    vec3 size=vec3(19.,11.,19.);
    // Changing speed in TIME * speed would teleport the entire shower.
    // Switch each particle while it is transparent, at a stable threshold.
    float change=snowfall-(.04+.92*INSTANCE_CUSTOM.y);
    flake=step(0.,change);
    float speed=mix(9.0+INSTANCE_CUSTOM.a*4.,.75+INSTANCE_CUSTOM.a*.94,flake);
    // Fine drizzle and slow, windblown snow share the same emitter.
    float seed=INSTANCE_CUSTOM.x*148.;
    float flutter=(.26*sin(TIME*2.7+seed)+.34*sin(TIME*.93+seed*2.1))*flake;
    float eddy=sin(seed+weather_state.w*.16+INSTANCE_CUSTOM.z*23.)*flake;
    vec3 delta=vec3(weather_state.w*mix(1.32,.87,flake)+flutter,-TIME*speed+.24*eddy,-TIME*.72+.47*eddy);
    vec3 local=mod(INSTANCE_CUSTOM.xyz*size+delta-CAMERA_POSITION_WORLD,size)-size*.5;
    float d=length(local);
    vec3 side=INV_VIEW_MATRIX[0].xyz;
    vec3 tip=vec3(-.42*weather_state.z,1.,.06);
    float thickness=mix(.006+d*.001,.026+d*.0027,flake)*(.77+.66*INSTANCE_CUSTOM.a);
    float streak=mix((.155+.18*INSTANCE_CUSTOM.a)*(.61+.39*rainfall),.025+.036*INSTANCE_CUSTOM.a,flake);
    vec3 point=local+side*VERTEX.x*thickness+tip*VERTEX.y*streak;
    POSITION=PROJECTION_MATRIX*vec4(mat3(VIEW_MATRIX)*point,1.);
    // Sparse first drops, then successive bands. Keep a stable threshold per
    // particle so changing the rain rate never resets positions or flickers.
    float order=fract(dot(INSTANCE_CUSTOM.xz,vec2(17.32,8.73)));
    float count=sqrt(rainfall);
    float live=smoothstep(order*.87,order*.87+.13,count);
    intensity=count*live*smoothstep(.52,1.45,d)*(1.-smoothstep(6.,9.45,d))*(.19+.43*INSTANCE_CUSTOM.a+.17*flake);
    vec3 rel=CAMERA_POSITION_WORLD+local-hut_center;
    vec2 roof=abs(vec2(dot(rel.xz,hut_right),dot(rel.xz,vec2(-hut_right.y,hut_right.x))));
    float edge=max(roof.x-4.21,roof.y-2.73);
    intensity*=smoothstep(-.12,.1,max(edge,rel.y-3.28+.39*roof.y));
    intensity*=smoothstep(0.,.04,abs(change));
}
void fragment(){
    ALBEDO=mix(vec3(.72,.82,.96),vec3(.94,.96,1.),flake);
    ALPHA=intensity*mix((1.-abs(UV.y*2.-1.)),1.-smoothstep(.05,.5,length(UV-.5)),flake);
}
