shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float season;
varying vec3 point;
varying vec3 normal_ws;
void vertex(){
    point=VERTEX;
    normal_ws=NORMAL;
}
void fragment(){
    vec2 st=point.xz+point.y*vec2(.31,.83);
    vec3 grime=texture(grain,st*.19).rgb;
    vec3 rough=texture(grain,st*4.3).rgb;
    vec3 pigment=COLOR.rgb;
    float lightness=dot(pigment,vec3(.25,.55,.2));
    float top=abs(normal_ws.y);
    float chalk=smoothstep(.12,.26,lightness)*(1.-top);
    float run=texture(grain,st*vec2(1.2,.054)).g;
    pigment*=.54+.43*grime.g+.36*rough.r;
    pigment*=1.-chalk*(.22+.45*smoothstep(.48,.7,run*.54+grime.b*.46));
    float snow=step(1.5,season)*smoothstep(.83,.97,top)*smoothstep(.13,.51,grime.r);
    ALBEDO=mix(pigment,vec3(.42,.48,.56),snow*.44);
    ROUGHNESS=.91;
    SPECULAR=.13;
}
