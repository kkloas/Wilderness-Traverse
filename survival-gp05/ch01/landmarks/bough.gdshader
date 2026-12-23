shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D sprays : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float season_tint=0.;
// The lower forest has settled frost. High passes supply live snow depth.
uniform float snow_depth=.34;
uniform bool shrub=false;
uniform bool instance_color_tint=false;
uniform bool valley_foliage=false;
varying vec3 crown;
varying float motion;
varying float exposure;

void vertex(){
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float sway=sin(TIME*1.7+wp.x*.63+wp.z*.22)+.45*sin(TIME*3.1+wp.y);
    float tip=smoothstep(.59,.98,UV2.y);
    // Vary the exposed side of each tree. The joint at the trunk stays pinned.
    if(!shrub){
        float seed=dot(MODEL_MATRIX[3].xz,vec2(.872,2.163));
        float tier=sin(seed+VERTEX.y*1.73);
        float exposed=sin(seed+.68*VERTEX.x-.43*VERTEX.z);
        VERTEX.xz*=1.+tip*(.16*exposed+.092*tier);
        VERTEX.y+=tip*(.32*tier+.19*exposed-.24*max(season_tint,0.));
        COLOR.rgb*=mix(vec3(.72,.89,.93),vec3(1.05,1.,.79),.5+.5*exposed);
    }
    VERTEX.x+=sway*.022*tip*smoothstep(.25,1.3,VERTEX.y);
    VERTEX.y+=.011*tip*sin(TIME*2.36+wp.z+wp.y*1.89);
    vec3 branch=normalize(mat3(MODEL_MATRIX)*NORMAL);
    vec3 envelope=normalize(vec3(wp.xz-MODEL_MATRIX[3].xz,1.5).xzy);
    crown=normalize(mix(branch,envelope,.46)+vec3(0.,.11,0.));
    motion=tip;
    // Gradual changes across a canopy, with dark interiors and lighter
    // new growth. Sample the plant root so wind cannot move the colour.
    vec3 origin=MODEL_MATRIX[3].xyz;
    float stand=sin(.15*origin.x+.13*origin.z+sin(.2*origin.z))*.5+.5;
    float height=shrub ? smoothstep(.04,.85,wp.y-origin.y) : smoothstep(.8,9.,wp.y-origin.y);
    exposure=clamp(.43*height+.24*stand+.33*tip,0.,1.);
    // GLES already multiplies COLOR by the per-instance tint when use_colors is set.
    if(shrub && !instance_color_tint)COLOR.rgb*=INSTANCE_CUSTOM.rgb;
    if(shrub && season_tint>0. && UV2.x>.5)VERTEX=vec3(0.);
}

#include "res://mobile/Display.gdshaderinc"
void fragment(){
    // Preserve the perforations between actual leaves well into the middle distance.
    float d=length(VERTEX);
    vec4 f=texture(sprays,UV,-.83);
    bool fir=UV.y>.5&&UV.x<.5;
    ALPHA=shrub && UV2.x>.5?1.:f.a;
    ALPHA_SCISSOR_THRESHOLD=mix(fir?.47:.64,fir?.31:.42,smoothstep(14.,110.,d));
    if(shrub)ALPHA_SCISSOR_THRESHOLD=.54+.47*smoothstep(12.,21.,d);
    float individual=clamp(.5+.91*(f.r-f.g)+.72*(f.b-.5),0.,1.);
    float lit=smoothstep(.36,.84,f.r*.62+f.b*.38);
    float value=dot(COLOR.rgb,vec3(.29,.59,.12));
    vec3 green=value*mix(vec3(.42,.68,.49),vec3(.91,1.09,.51),individual);
    vec3 leaf=mix(COLOR.rgb,green,max(-season_tint,0.)*.84);
    if(shrub)leaf=COLOR.rgb*mix(vec3(.79,.81,.91),vec3(1.29,.69,.81),smoothstep(-1.,0.,season_tint));
    if(shrub && UV2.x>.5){individual=.68;lit=.68;}
    leaf*=UV2.y*(.41+1.11*individual)*(fir?1.03:(shrub?1.13:.68));
    leaf*=mix(.79,1.06,motion)*mix(.71,1.21,lit);
    // A woodier central stem and lower absorption at new growth.
    float stem=(1.-smoothstep(.017,.057,abs(fract(UV.x*2.)-.5)))*(1.-motion);
    leaf=mix(leaf,leaf*vec3(1.22,.64,.46),stem*(shrub?.31:.77));
    if(valley_foliage && shrub && UV2.x<.5){
        float shoot=smoothstep(.1,.96,UV2.y);
        vec3 hue=mix(vec3(.39,.57,.55),vec3(1.06,1.03,.84),.46*individual+.54*shoot);
        leaf*=hue*mix(.52,1.02,exposure);
    }else if(valley_foliage && !shrub){
        vec3 shade=mix(vec3(.46,.64,.68),vec3(1.08,1.17,.96),exposure);
        leaf*=shade*mix(.79,1.16,lit);
    }
    if(season_tint>0.){
        vec3 bare=dot(leaf,vec3(.29,.58,.13))*(fir?vec3(.57,.81,.68):vec3(1.02,.91,.77));
        float frost=smoothstep(.53,.96,f.r)*(.09+.57*smoothstep(.12,.92,crown.y+.18*motion));
        frost*=.06+.94*smoothstep(.0,.37,snow_depth);
        leaf=mix(bare,vec3(.62,.71,.80),frost);
    }
    vec3 twig=normalize(crown+(f.rgb-vec3(.56))*(fir?.91:1.37));
    NORMAL=normalize(mat3(VIEW_MATRIX)*twig);
    ALBEDO=display_rgb(leaf);
    BACKLIGHT=leaf*(fir?.15:.28)*(.35+.65*motion);
    EMISSION=display_rgb(leaf*(valley_foliage ? .012+.021*exposure : .047));
    ROUGHNESS=.94;
}
