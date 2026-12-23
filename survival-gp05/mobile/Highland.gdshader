shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Android GLES. Seven textures including drift_field. Keep the route, stone
// and shore masks in mesh UVs. No height texture or vertex texture reads.
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform sampler2D trail_color : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D alpine_color : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D broken_rock : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D talus_shade : hint_default_black, repeat_disable, filter_linear_mipmap;
uniform sampler2D station_shade : hint_default_black, repeat_disable, filter_linear_mipmap;
uniform vec4 talus_bounds=vec4(0.);
uniform vec4 station_bounds=vec4(0.);
uniform float season_tint=0.;
uniform bool stone_belt=false;
uniform bool north_slope=false;
#include "res://ch03/env/snow.gdshaderinc"
#include "res://ch03/env/weather.gdshaderinc"
#include "res://mobile/Display.gdshaderinc"

varying highp vec3 pos;
varying vec3 slope;

void vertex(){
    pos=VERTEX;
    slope=NORMAL;
}

void fragment(){
    highp vec3 eye=CAMERA_POSITION_WORLD-pos;
    highp float dist=length(eye);
    vec3 n=normalize(slope);
    highp vec2 st=pos.xz+vec2(.13,-.23)*pos.y;
    vec4 broad=texture(field,st*.0022);
    vec4 med=texture(field,st*.016);
    vec4 fine=texture(field,st*.127);
    float near_ground=1.-smoothstep(34.,130.,dist);
    float forest=north_slope ? 1.-smoothstep(154.,229.,pos.y+11.*(med.g-.5)) : 0.;
    float road=north_slope ? 1.-smoothstep(30.,69.,pos.y) : 0.;
    float station=stone_belt && !north_slope ? 1.-smoothstep(62.,112.,distance(pos.xz,vec2(1781.,-679.))) : 0.;
    float width=.32+.29*forest+.78*road+.17*station+.24*(fine.b-.5)+.2*(med.a-.5);
    float path=(1.-smoothstep(width*.29,width+.39,UV.x))*smoothstep(.04,.58,med.g+.28*(fine.r-.5));
    float cut=smoothstep(.14,.42,1.-n.y+.19*(broad.g-.5)+.15*(med.a-.5));
    vec2 rocks_uv=(pos.xz-talus_bounds.xy)*talus_bounds.zw;
    vec2 deposit=texture(talus_shade,rocks_uv).rg;
    float stone=smoothstep(.23,.81,UV.y+.37*(med.b-.5)+.18*(fine.g-.5)+.22*deposit.g);
    float rock=max(cut,stone);
    float tread=path*(1.-.64*stone)*(1.-.75*cut);
    float tint=clamp(.5*med.a+.28*broad.g+.22*fine.b,0.,1.);
    vec3 grass=texture(alpine_color,st*.146).rgb;
    vec3 dirt=texture(trail_color,st*.31+.016*med.ba).rgb;
    // Two projections let the granite follow the steep faces as well as the flats.
    vec3 slab=texture(broken_rock,pos.xz*.142+med.gb*.036).rgb;
    highp vec2 face=vec2(dot(pos.xz,vec2(.76,-.65)),pos.y+.29*pos.x+.32*pos.z);
    vec3 fissure=texture(broken_rock,face*.116+.043*med.gb).rgb;
    vec3 granite=mix(slab,fissure,cut)*mix(vec3(.64,.68,.76),vec3(.99,.93,.84),med.g);
    float russet=smoothstep(.27,.74,tint+.14*season_tint);
    vec3 turf=grass*mix(vec3(.44,.69,.36),vec3(1.09,.93,.58),russet);
    turf=mix(turf,turf*vec3(.45,.59,.53),forest);
    turf=mix(turf,vec3(dot(turf,vec3(.27,.56,.17)))*vec3(1.08,.97,.79),max(0.,season_tint)*.92);
    vec3 soil=mix(dirt,vec3(dot(dirt,vec3(.27,.56,.17))),.27)*vec3(1.14,1.07,.97);
    vec3 ground=mix(mix(turf,granite,rock),soil,tread);
    float shade=cloud_shade(pos);
    vec2 station_uv=(pos.xz-station_bounds.xy)*station_bounds.zw;
    float mask=texture(station_shade,station_uv).r;
    float contact=clamp(.62*near_ground*deposit.r+.65*mask*station,0.,.8);
    vec3 far_turf=mix(vec3(.044,.082,.033),vec3(.27,.209,.098),russet);
    vec3 ridge=mix(far_turf,vec3(.154,.159,.174),rock)*(.51+.79*med.g+.23*fine.b);
    ridge=mix(ridge,vec3(.031,.062,.076),forest*.54);
    ridge=mix(ridge,vec3(.04,.067,.103)*(.51+.83*broad.a),smoothstep(140.,780.,dist)*.77);
    ground=mix(ground,ridge,(1.-near_ground)*.81);
    float load_snow=local_snow(pos.xz);
    float drift=load_snow+(.38*(med.b-.5)+.29*(fine.g-.5))*min(1.,5.*load_snow);
    float snow=smoothstep(.052,.53,drift)*smoothstep(.56,.91,n.y);
    snow*=1.-.61*path*(1.-smoothstep(.23,.63,drift));
    vec3 powder=vec3(.65,.72,.79)*(.79+.18*med.g+.09*fine.a);
    ground=mix(ground,powder,snow);
    float wet=weather_state.y*(1.-snow)*(.55+.45*med.a);
    ground*=(1.-.49*wet)*(1.-contact)*(.72+.23*med.b+.22*fine.g+.12*broad.a);
    vec3 normal=normalize(n+vec3(med.b-.5,0.,fine.g-.5)*(.055+.19*rock)*(1.-.86*snow));
    float rough=mix(.91,.32,wet);
    float spec=mix(.16,.50,wet);

    // The lake is part of the same height mesh. Keep the survey shoreline exact.
    if(stone_belt && !north_slope && UV.x>8.){
        vec2 a=texture(field,pos.xz*vec2(.037,.119)+vec2(.024,.008)*weather_state.w).rg-.5;
        vec2 b=texture(field,pos.zx*vec2(.36,.19)-vec2(.046,.079)*weather_state.w).gb-.5;
        float edge=UV.x+.82*b.x+.51*a.y;
        float water=smoothstep(11.59,12.36,edge);
        float depth=smoothstep(11.8,16.,UV.x);
        vec2 ripple=(a+.36*b)*(.072+.055*weather_state.z);
        float rim=1.-clamp(eye.y/max(.01,dist),0.,1.);
        vec3 lake=mix(vec3(.077,.185,.169),vec3(.014,.064,.096),depth);
        lake=mix(lake,vec3(.155,.231,.274),.59*rim*rim);
        ground*=1.-.42*smoothstep(8.,11.95,edge);
        ground=mix(ground,lake*(.76+.36*med.a+.15*b.y),water);
        normal=normalize(mix(normal,vec3(ripple.x,1.,ripple.y),water));
        rough=mix(rough,.38,water);
        spec=mix(spec,.11,water);
    }
    float mist=ribbon_fog(pos,CAMERA_POSITION_WORLD);
    float haze=1.-exp(-dist*.00056);
    NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
    ALBEDO=highland_rgb(ground*shade*(1.-mist));
    EMISSION=display_rgb(vec3(.047,.095,.176)*haze+vec3(.51,.57,.66)*mist);
    SPECULAR=spec;
    ROUGHNESS=rough;
}
