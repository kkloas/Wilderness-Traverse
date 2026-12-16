shader_type spatial;
render_mode cull_disabled,specular_disabled,world_vertex_coords;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform float season_tint=0.;
#include "res://ch03/env/snow.gdshaderinc"
#include "res://ch03/env/weather.gdshaderinc"
varying vec3 col;
varying vec3 wp;
void vertex(){
    wp=VERTEX;
    vec3 base=MODEL_MATRIX[3].xyz;
    float dist=distance(base,CAMERA_POSITION_WORLD);
    float blade=UV.y;
    float seed=step(1.5,abs(UV.x));
    float flex=abs(UV.x)-seed;
    vec4 wave=textureLod(field,(base.xz-vec2(weather_state.w,0.))*vec2(.009,.005),0.);
    float gust=smoothstep(.21,.83,wave.a*.70+wave.b*.30);
    float exposure_mul=clamp(INSTANCE_CUSTOM.b,0.12,1.85);
    float ripple=sin(base.x*1.9+base.z*2.7+flex*3.1-TIME*3.5);
    float wind=weather_state.z*exposure_mul*(.23+.77*gust+.11*ripple);
    float bend=blade*(.30+.70*blade)*(.79+.34*flex);
    float arc=min(.78,.09+.51*wind);
    float height=max(.0,wp.y-base.y);
    vec2 away=base.xz-CAMERA_POSITION_WORLD.xz;
    float brush=1.-smoothstep(.18,.75,length(away));
    VERTEX+=height*bend*brush*vec3(away.x,-.49,away.y);
    VERTEX+=height*bend*vec3(arc,-.48*arc*arc,arc*(.16*ripple+.39*(wave.b-.5)));
    float snow=local_snow(base.xz);
    float pressed=smoothstep(.24,.94,snow+.24*(INSTANCE_CUSTOM.g-.5));
    VERTEX.y-=height*pressed*.89;
    VERTEX=mix(VERTEX,base,smoothstep(27.,44.,dist));
    float gold=smoothstep(.30,.90,INSTANCE_CUSTOM.g+.21*(flex-.5)+.16*min(season_tint,0.));
    vec3 body=mix(vec3(.085,.142,.026),vec3(.412,.269,.055),gold);
    vec3 tips=mix(vec3(.31,.362,.097),vec3(.78,.528,.166),gold);
    col=mix(vec3(.029,.033,.01),body,smoothstep(.08,.72,blade));
    col=mix(col,tips,smoothstep(.48,1.,blade));
    col=mix(col,vec3(.86,.605,.23),seed*smoothstep(.67,1.,blade));
    float heath=(1.-smoothstep(66.,147.,abs(base.x-1606.)))*(1.-smoothstep(30.,71.,abs(base.z+1035.)));
    col*=mix(vec3(1.),vec3(1.14,.55,.49),heath*(.65+.29*season_tint));
    col=mix(col,vec3(.57,.61,.68),min(.93,snow)*(.84-.24*blade));
    col*=INSTANCE_CUSTOM.r*(.72+.42*flex)*(.91+.26*gust)*mix(.73,1.07,step(0.,UV.x));
    NORMAL=vec3(0.,1.,0.);
}
void fragment(){
    float mist=ribbon_fog(wp,CAMERA_POSITION_WORLD);
    ALBEDO=col*cloud_shade(wp)*(1.-.39*weather_state.y)*(1.-mist);
    NORMAL=normalize((VIEW_MATRIX*vec4(.05,1.,.0,0.)).xyz);
    EMISSION=col*.064+vec3(.51,.57,.66)*mist;
}

