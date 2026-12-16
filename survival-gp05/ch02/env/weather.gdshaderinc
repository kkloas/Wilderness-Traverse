// x cloud cover, y wetness, z gust strength, w cumulative wind travel (metres).
uniform vec4 weather_state = vec4(.2,0.,.55,0.);
uniform float bank = 0.;
#include "res://surfaces/cloud_cover.gdshaderinc"
float cloud_shade(vec3 p){
    vec2 at=p.xz+(CLOUD_Y-p.y)*sun_dir.xz/max(.25,sun_dir.y)-vec2(weather_state.w,0.);
    float shadow=smoothstep(.325,.68,coverage(at));
    return 1.-(.295-.21*weather_state.x)*shadow;
}
// Uneven drifting moisture on the lee side. Leave nearby footing legible.
float ribbon_fog(vec3 p,vec3 eye){
    vec2 st=vec2(p.x+.44*p.z-weather_state.w*.74,p.y*2.4+.13*p.z);
    vec4 f=textureLod(field,st*.0054,0.);
    return bank*smoothstep(20.,64.,distance(p,eye))*(.25+.75*smoothstep(-2.,14.,eye.y-p.y))*smoothstep(.38,.75,f.a*.75+f.b*.25)*.91;
}

