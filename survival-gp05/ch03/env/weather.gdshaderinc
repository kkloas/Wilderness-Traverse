// x cloud cover, y wetness, z gust strength, w cumulative wind travel (metres).
uniform vec4 weather_state = vec4(.2,0.,.55,0.);
uniform float bank = 0.;
#include "res://surfaces/cloud_cover.gdshaderinc"
float cloud_shade(vec3 p){
    vec2 at=p.xz+(CLOUD_Y-p.y)*sun_dir.xz/max(.25,sun_dir.y)-vec2(weather_state.w,0.);
    float shadow=smoothstep(.35,.636,coverage(at));
    return 1.-(.39-.30*weather_state.x)*shadow;
}
// Uneven drifting moisture on the lee side. Leave nearby footing legible.
float ribbon_fog(vec3 p,vec3 eye){
    vec2 st=vec2(p.x+.44*p.z-weather_state.w*.74,p.y*2.4+.13*p.z);
    vec4 f=textureLod(field,st*.0054,0.);
    float d=distance(p,eye);
    float near_bank=bank*smoothstep(3.,30.,d)*smoothstep(.38,.75,f.a*.75+f.b*.25)*.66;
    float vapor=smoothstep(.25,.75,weather_state.x)*smoothstep(23.,156.,d);
    float crest=smoothstep(.41,.73,f.a*.63+f.b*.37+.0019*(p.y-251.));
    return max(near_bank,crest*vapor*.58);
}
