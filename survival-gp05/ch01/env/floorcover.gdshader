shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
#include "res://ch01/env/weather.gdshaderinc"
uniform float season_tint=0.;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
#include "res://ch01/env/heath.gdshaderinc"
varying vec3 color;
varying vec3 crown;
varying vec3 wp;
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float dist=distance(wp,CAMERA_POSITION_WORLD);
    float blade=UV.x;
    float gust=textureLod(field,(wp.xz-vec2(weather_state.w,0.))*.014,0.).a;
    float wind=weather_state.z*(.19+.81*gust+.14*sin(wp.x*1.9+wp.z*2.7-TIME*3.5));
    VERTEX*=1.-(UV.y<-.5?smoothstep(62.,96.,dist):smoothstep(26.,42.,dist));
    VERTEX+=transpose(mat3(MODEL_MATRIX))*vec3(.136*wind*blade*blade,0.,.013*wind*blade);
    color=COLOR.rgb*INSTANCE_CUSTOM.rgb;
    crown=normalize(mat3(MODEL_MATRIX)*NORMAL);
}
void fragment(){
    float mist=ribbon_fog(wp,CAMERA_POSITION_WORLD);
    vec3 leaf=heath_tint(color,wp,UV);
    ALBEDO=leaf*cloud_shade(wp)*(1.-.33*weather_state.y)*(1.-mist);
    vec3 n=UV.y<-.5?crown:vec3(.05,1.,.0);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    EMISSION=leaf*.066+vec3(.51,.57,.66)*mist;
}
