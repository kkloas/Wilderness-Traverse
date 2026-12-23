shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform sampler2D granite_map : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
#include "res://ch03/env/weather.gdshaderinc"
uniform float season_tint=0.;
uniform vec4 valley_fog=vec4(0.);
uniform float snow_depth=0.;
varying vec3 position;
varying vec3 slope;
void vertex(){position=VERTEX;slope=NORMAL;}
#include "res://mobile/Display.gdshaderinc"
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
    // Broken outcrops along drainage channels. A pale dry side borders
    // a narrow dark cleft, without repeating contours across the wall.
    float strike=smoothstep(.55,.74,tall.a+.24*(micro.g-.5));
    float steep=smoothstep(.19,.62,1.-n.y+.21*(tall.b-.5));
    float joint=1.-smoothstep(.027,.15,abs(tall.a-.49+.24*(micro.g-.5)));
    belt+=vec3(.127,.134,.149)*cliff*(.36+.64*fold);
    belt+=vec3(.092,.095,.1)*steep*strike*(.32+.68*micro.g);
    belt*=1.-.43*joint*steep;
    float foot=1.-smoothstep(76.,185.,p.y+24.*(tall.a-.5));
    if(season_tint>0.){
        float shelf=smoothstep(.61,.93,n.y+.24*(micro.g-.5));
        float frost=smoothstep(.31,.77,.64*block.a+.36*tall.b);
        belt=mix(belt,vec3(.29,.37,.46)*(.42+.67*fold),shelf*frost*(1.-foot)*(.14+.71*smoothstep(0.,.32,snow_depth)));
    }
    // Broken granite faces catch the light above shadowed gullies. Fade
    // the small joints first so the distant divide reads as one mass.
    float ribs=smoothstep(.16,.59,1.-n.y+.12*(block.b-.5));
    float sunlit=smoothstep(-.32,.86,dot(n,sun_dir)+.38*(tall.g-.5));
    vec3 face=mix(vec3(.054,.072,.096),vec3(.331,.337,.335),sunlit);
    face*=.63+.61*tall.a+.16*strike-.36*joint;
    belt=mix(belt,face,ribs*(1.-smoothstep(760.,1540.,d))*.86);
    // UV carries the exposed divide and the incised channels of the mesh.
    // A dark headwall feeds pale, widening talus and sheltered snow pockets.
    if(UV.x>.001){
        vec2 bed=vec2(p.x-.61*p.z+.38*p.y,p.y+.19*p.z)+13.*(micro.ba-.5);
        vec4 crack=texture(field,bed*vec2(.009,.0023)+.032*micro.ag);
        vec4 chips=texture(field,vec2(p.z+.71*p.x,p.y-.34*p.x)*.0028+.019*crack.ba);
        float grain=texture(granite_map,bed*.0067+.12*crack.ba).g;
        float split=clamp(.41*crack.g+.37*chips.g+.22*chips.r+2.6*(grain-.057),.0,1.);
        float cleft=smoothstep(.24,.8,.38*UV.y+.38*crack.b+.24*tall.g+.41*(split-.5));
        float fall=smoothstep(107.,253.,p.y+74.*(block.b-.5));
        float scree=smoothstep(.36,.69,.24*cleft+.36*crack.a+.35*micro.b+.32*(split-.5)+.14*(1.-fall));
        float stone=smoothstep(.28,.81,.63*fall+.33*ribs+.38*scree+.31*(crack.a-.5));
        float light=clamp(.32+.74*dot(n,sun_dir)+.36*(tall.g-.5),.03,1.);
        float flake=.31+.46*crack.g+.96*split-.34*joint;
        vec3 heath=mix(vec3(.034,.064,.052),vec3(.143,.084,.047),smoothstep(-1.,0.,season_tint));
        vec3 granite=mix(vec3(.079,.084,.094),vec3(.249,.243,.233),scree);
        vec3 rock=mix(heath,granite,stone)*flake*(.39+1.21*light)*(.67+.52*micro.a);
        rock*=1.-.42*cleft*(1.-scree);
        if(season_tint>0.){
            float pocket=.52*n.y+.21*cleft+.36*(micro.b-.5)+.31*(chips.g-.5)+.46*(split-.5);
            float frost=smoothstep(.49,.69,pocket+.22*smoothstep(.0,.74,snow_depth));
            frost*=smoothstep(.0,.22,snow_depth)*smoothstep(.15,.56,n.y)*(.28+.72*fall);
            rock=mix(rock,vec3(.64,.75,.86)*(.43+.67*light)*(.74+.48*chips.g),frost);
        }
        belt=mix(belt,rock,UV.x*(1.-smoothstep(934.,1800.,d)));
    }
    if(UV.y<-.5){
        // The connected lower slopes are wooded below the exposed ribs.
        vec4 crown=texture(field,(p.xz+vec2(.18,-.06)*p.y)*.048+micro.ba*.025);
        float c=smoothstep(.18,.76,.43*crown.b+.29*crown.g+.28*micro.a);
        float cut=smoothstep(.08,.44,1.-n.y+.25*(micro.g-.5)+.17*(tall.b-.5));
        vec3 grove=mix(vec3(.009,.025,.02),vec3(.066,.132,.059),c);
        grove*=mix(vec3(1.),vec3(1.86,1.,.74),smoothstep(-1.,.12,season_tint)*block.b);
        vec3 slate=mix(vec3(.036,.042,.049),vec3(.207,.195,.177),strike*.68+.32*c);
        vec3 slope_color=mix(grove,slate,cut)*(.41+.89*fold+.16*micro.a);
        belt=mix(slope_color,belt,.14+.33*smoothstep(.01,.55,snow_depth));
    }
    float haze=1.-exp(-d*(.00056+.00062*weather_state.x));
    float grey=smoothstep(.45,.88,weather_state.x);
    vec3 scatter=mix(vec3(.102,.173,.248),vec3(.389,.525,.651),smoothstep(355.,1740.,d));
    scatter=mix(scatter,vec3(.463,.55,.668),grey*.80);
    float dusk=1.-smoothstep(.12,.39,sun_dir.y);
    scatter=mix(scatter,vec3(.35,.32,.36),dusk*.44);
    vec3 mist=vec3(.524,.656,.801);
    vec3 col=mix(belt*cloud_shade(p)*(.89+.22*micro.b),scatter,haze);
    col=mix(col,mist,foot*(.09+.21*weather_state.x)+grey*.19);
    // A broken bank in world space. The upper boundary never follows the camera.
    vec4 vapor=texture(field,(p.xz-vec2(weather_state.w,0.))*.00036);
    float cap=155.+62.*(vapor.a-.39)+46.*(vapor.b-.5)+32.*(block.b-.5)+20.*(micro.b-.5)+49.*weather_state.x;
    cap+=smoothstep(.25,.74,weather_state.x)*(83.*(block.a-.46)+41.*(tall.b-.54));
    float depth=cap-p.y;
    float sea=smoothstep(-11.,28.,depth)*smoothstep(.19,.58,vapor.a+.52*(block.a-.5));
    // Wind pushes fingers of cloud up the ravines, below the exposed lip.
    float wisp=cap+34.*UV.y+67.*(tall.a-.5)+60.*(block.a-.5)-p.y;
    sea=max(sea,UV.x*smoothstep(.26,.68,weather_state.x)*smoothstep(-28.,36.,wisp)
                *smoothstep(.29,.66,vapor.b+.58*(block.g-.5)));
    float pearl=clamp(.74-.0048*depth+.49*(block.b-.5)+.33*(micro.b-.5),.15,1.);
    col=mix(col,mix(vec3(.33,.46,.60),vec3(.83,.865,.914),pearl),sea*(.68-.22*haze)*mix(.25,.78,smoothstep(.24,.64,weather_state.x)));
    // The playable surface uses engine fog, the distant ranges use aerial
    // perspective. Carry the former over the shared rim, then ease it out.
    if(UV2.x>0. && valley_fog.a>0.){
        float air=1.-exp(-d*valley_fog.a);
        vec3 toe=mix(belt*cloud_shade(p),valley_fog.rgb,air);
        col=mix(col,toe,UV2.x);
    }
    ALBEDO=display_rgb(mix(col,mist,max(bank,smoothstep(.68,1.,weather_state.x)*.55)));
}
