shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
#include "res://ch02/env/weather.gdshaderinc"
uniform float season_tint=0.;
uniform vec2 lower_bend;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
#include "res://ch01/env/heath.gdshaderinc"
varying vec3 color;
varying vec3 crown;
varying vec3 wp;
#include "res://mobile/Display.gdshaderinc"
void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float dist=distance(wp,CAMERA_POSITION_WORLD);
    float blade=UV.x;
    float gust=textureLod(field,(wp.xz-vec2(weather_state.w,0.))*.014,0.).a;
    float lee=smoothstep(1.,7.,distance(wp.xz,vec2(421.,-352.)));
    float wind=(.21+.79*lee)*weather_state.z*(.19+.81*gust+.14*sin(wp.x*1.9+wp.z*2.7-TIME*3.5));
    VERTEX*=1.-(UV.y<-.5?smoothstep(62.,96.,dist):smoothstep(26.,42.,dist));
    // Keep the lower forest's grass tint and sway through the shared bend.
    float rise=smoothstep(21.,48.,distance(wp.xz,lower_bend));
    VERTEX+=transpose(mat3(MODEL_MATRIX))*vec3(mix(.136,.147,rise)*wind*blade*blade,0.,.013*wind*blade);
    if(handheld_output && OUTPUT_IS_SRGB){
        vec3 summer=mix(vec3(.68,1.04,.63),vec3(.99,.85,.72),COLOR.a);
        color=COLOR.rgb*mix(vec3(1.),summer,max(-season_tint,0.));
    }else color=COLOR.rgb*INSTANCE_CUSTOM.rgb;
    crown=normalize(mat3(MODEL_MATRIX)*NORMAL);
    color*=mix(vec3(1.),vec3(.55,1.25,.82),rise*max(-season_tint,0.)*(.68+.32*gust));
    if(season_tint>0.)winter_cover(VERTEX,color,wp,UV);
}
void fragment(){
    float mist=ribbon_fog(wp,CAMERA_POSITION_WORLD);
    vec3 leaf=heath_tint(color,wp,UV);
    ALBEDO=leaf*cloud_shade(wp)*(1.-.33*weather_state.y)*(1.-mist);
    vec3 n=UV.y<-.5?crown:vec3(.05,1.,.0);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    EMISSION=leaf*.066+vec3(.51,.57,.66)*mist;
    if(handheld_output && OUTPUT_IS_SRGB){
        vec3 blade=mix(leaf,vec3(dot(leaf,vec3(.28,.59,.13))),.2);
        blade*=mix(vec3(1.),vec3(.48,.59,.46),max(-season_tint,0.));
        if(season_tint>0.)blade/=1.+2.8*blade;
        ALBEDO=display_rgb(blade*cloud_shade(wp)*(1.-.23*weather_state.y)*(1.-mist));
        EMISSION=display_rgb(blade*.029)+vec3(.51,.57,.66)*mist;
    }
}

