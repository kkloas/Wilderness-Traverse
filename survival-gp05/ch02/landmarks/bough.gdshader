shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D sprays : repeat_disable, filter_linear_mipmap;
void vertex(){
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float wav=sin(TIME*1.7+wp.x*.63+wp.z*.22)+.45*sin(TIME*3.1+wp.y);
    VERTEX.x+=wav*.012*max(0.,UV2.y-.6)*smoothstep(.35,1.4,VERTEX.y);
}
uniform float season_tint=0.;
#include "res://mobile/Display.gdshaderinc"
void fragment(){
    vec4 f=texture(sprays,UV);
    // Preserve enough coverage when a crown is only a handful of texels.
    float d=length(VERTEX);
    ALPHA=f.a;
    ALPHA_SCISSOR_THRESHOLD=mix(.53,.33,smoothstep(12.,95.,d));
    vec3 leaf=COLOR.rgb*UV2.y*(.32+1.31*f.r)*vec3(.84+.32*f.g,.94+.1*f.b,1.);
    leaf=mix(leaf,vec3(dot(leaf,vec3(.32,.56,.12))),.15)*.91;
    float warm=max(-season_tint,0.);
    vec3 green=vec3(dot(leaf,vec3(.33,.52,.15)))*vec3(.64,1.10,.56);
    leaf=mix(leaf,green,warm*.71);
    leaf=mix(leaf,vec3(.71,.80,.87),max(season_tint,0.)*smoothstep(.50,.95,f.r)*.69);
    ALBEDO=display_rgb(leaf);
    EMISSION=display_rgb(leaf*.112);
    SPECULAR=.12;
    ROUGHNESS=.89;
}
