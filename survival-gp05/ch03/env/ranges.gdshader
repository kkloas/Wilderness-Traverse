shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
#include "res://ch03/env/weather.gdshaderinc"
varying vec3 position;
varying vec3 slope;
void vertex(){position=VERTEX;slope=NORMAL;}
void fragment(){
    vec3 p=position;
    float d=distance(p,CAMERA_POSITION_WORLD);
    vec3 n=normalize(slope)*sign(slope.y+.00001);
    vec4 block=texture(field,(p.xz+p.y*vec2(.15,.03))*.0012);
    vec4 micro=texture(field,(p.xz+p.y*vec2(.38,-.16))*.0073);
    vec2 strata=vec2(p.x+.76*p.z+.38*p.y,p.y+.49*p.z);
    vec4 tall=texture(field,strata*vec2(.0034,.0016)+.025*block.ba);
    // Shallow light reveals broad spurs. Grey granite breaks through the
    // darker cover where the slope steepens.
    float flutes=.11*(micro.r-.5)+.19*(micro.g-.5)+.31*(tall.g-.5)+.27*(tall.b-.5);
    float fold=clamp(.26+.55*dot(n,sun_dir)+.39*(block.g-.5)+flutes,.01,.99);
    float cliff=smoothstep(.34,.72,1.-n.y+.44*(tall.b-.5)+.2*(micro.g-.5));
    vec3 belt=mix(vec3(.012,.028,.047),vec3(.061,.113,.114),fold);
    // Broken outcrops follow inclined beds. Drainage channels expose a
    // narrow pale edge, with darker faces in the recess below the ledge.
    float bed=p.y+.19*p.x-.09*p.z+11.*(block.b-.5)+4.*(tall.g-.5);
    float lip=abs(fract(bed*.063)-.5);
    float strike=1.-smoothstep(.06,.25,lip);
    float steep=smoothstep(.19,.62,1.-n.y+.21*(tall.b-.5));
    float joint=1.-smoothstep(.027,.15,abs(tall.a-.49+.24*(micro.g-.5)));
    belt+=vec3(.127,.134,.149)*cliff*(.36+.64*fold);
    belt+=vec3(.14,.151,.16)*steep*strike*(.32+.68*micro.g);
    belt*=1.-.43*joint*steep;
    float foot=1.-smoothstep(116.,236.,p.y+24.*(tall.a-.5));
    float haze=1.-exp(-d*(.00071+.00049*weather_state.x));
    float grey=smoothstep(.45,.88,weather_state.x);
    vec3 scatter=mix(vec3(.083,.179,.345),vec3(.354,.507,.684),smoothstep(355.,1740.,d));
    scatter=mix(scatter,vec3(.463,.55,.668),grey*.80);
    float dusk=1.-smoothstep(.12,.39,sun_dir.y);
    scatter=mix(scatter,vec3(.35,.32,.36),dusk*.44);
    vec3 mist=vec3(.524,.656,.801);
    vec3 col=mix(belt*cloud_shade(p)*(.89+.22*micro.b),scatter,haze);
    col=mix(col,mist,foot*(.09+.21*weather_state.x)+grey*.19);
    // A broken bank in world space. The upper boundary never follows the camera.
    vec4 vapor=texture(field,(p.xz-vec2(weather_state.w,0.))*.00036);
    float cap=225.+69.*(vapor.a-.39)+51.*(vapor.b-.5)+38.*(block.b-.5)+24.*(micro.b-.5)+31.*weather_state.x;
    float depth=cap-p.y;
    float sea=smoothstep(-12.,18.,depth)*smoothstep(.135,.45,vapor.a+.36*(block.a-.5));
    float pearl=clamp(.74-.0048*depth+.49*(block.b-.5)+.33*(micro.b-.5),.15,1.);
    col=mix(col,mix(vec3(.33,.46,.60),vec3(.83,.865,.914),pearl),sea*(.68-.22*haze)*mix(.25,.78,smoothstep(.24,.64,weather_state.x)));
    ALBEDO=mix(col,mist,max(bank,smoothstep(.68,1.,weather_state.x)*.55));
}
