shader_type spatial;
render_mode blend_mix, specular_disabled;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D shingle : source_color, repeat_enable, filter_linear_mipmap;
#include "res://mobile/Display.gdshaderinc"

void fragment(){
    // UV.x measures distance upstream from the road. Water moves west,
    // leaving the gravel and the wakes tied to the actual stones.
    float fast=smoothstep(5.,15.,UV.x);
    vec2 run=UV;
    vec3 gravel=texture(shingle,run*.73).rgb;
    vec4 pool=texture(noise_tex,run*vec2(.034,.083));
    float depth=UV2.x+.036*(pool.r-.5)+.018*(gravel.r-.12);
    float wet=smoothstep(-.025,.029,depth);
    float deep=smoothstep(.02,.214,depth);
    float edge=1.-smoothstep(.014,.215,-depth+.175*(pool.g-.5)+.052*(gravel.g-.15));
    edge*=smoothstep(2.86,3.58,abs(run.x))*smoothstep(-22.,-21.,run.x)*(1.-smoothstep(41.27,43.,run.x));
    float wake=UV2.y;
    float churn=clamp(.15*fast+.89*wake+.26*(pool.b-.5),0.,1.);
    vec2 line=run+vec2(.19*pool.b,.115*pool.g);
    vec3 current=texture(noise_tex,line*vec2(.093,.36)+vec2(.105,-.02)*TIME).rab;
    vec3 crosswave=texture(noise_tex,line.yx*vec2(.61,.187)+vec2(.047,.098)*TIME).bgr;
    vec2 wave=current.rg-.5+.61*(crosswave.gb-.5);
    vec2 sway=wave*(.22+.59*churn);
    vec3 normal=normalize(NORMAL+(VIEW_MATRIX*vec4(sway.x,0.,sway.y,0.)).xyz*wet);
    float grazing=pow(clamp(1.-abs(dot(VIEW,normal)),0.,1.),2.2);
    // The moving highlights are broken by the trees above the cut.
    float light=smoothstep(.35,.76,pool.a+.55*wave.x+.21*crosswave.b-.09);
    vec3 reflection=mix(vec3(.029,.07,.057),vec3(.249,.352,.415),light);
    vec3 bottom=texture(shingle,run*.73+.034*sway).rgb;
    vec3 bed=bottom*vec3(.65,.69,.57)*(.63+.54*pool.r);
    vec3 water=mix(bed,vec3(.013,.077,.066),.21+.57*deep);
    water=mix(water,reflection,.076+grazing*.48);
    // Narrow streamers on the downstream side and aerated seams at drops.
    vec2 pull=texture(noise_tex,line*vec2(.29,.89)+vec2(.27,.014)*TIME).rg;
    float flake=.44*current.r+.22*crosswave.r+.19*current.b+.15*pull.r;
    float foam=smoothstep(.59,.751,flake+.25*churn+.11*wake)*(.32+.68*churn);
    foam*=smoothstep(.0,.066,depth);
    foam*=smoothstep(.16,.66,pull.g+.21*crosswave.g);
    water=mix(water,vec3(.54,.62,.63),foam);
    vec3 silt=texture(shingle,run.yx*2.3+.08*pool.gb).rgb;
    vec3 bank=mix(gravel,silt,.38)*vec3(.58,.612,.57)*(.34+.96*pool.g);
    ALBEDO=highland_rgb(mix(bank,water,wet));
    NORMAL=normal;
    ALPHA=edge*mix(.69,min(.98,.49+.24*deep+.18*grazing+.18*foam),wet);
    SPECULAR=0.;
    ROUGHNESS=mix(.85,.27,wet);
}
