shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D sprays : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float season_tint=0.;
uniform bool shrub=false;
varying vec3 crown;
varying float motion;

void vertex(){
    vec3 wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    float sway=sin(TIME*1.7+wp.x*.63+wp.z*.22)+.45*sin(TIME*3.1+wp.y);
    float tip=smoothstep(.59,.98,UV2.y);
    VERTEX.x+=sway*.022*tip*smoothstep(.25,1.3,VERTEX.y);
    VERTEX.y+=.011*tip*sin(TIME*2.36+wp.z+wp.y*1.89);
    vec3 branch=normalize(mat3(MODEL_MATRIX)*NORMAL);
    vec3 envelope=normalize(vec3(wp.xz-MODEL_MATRIX[3].xz,1.5).xzy);
    crown=normalize(mix(branch,envelope,.46)+vec3(0.,.11,0.));
    motion=tip;
    if(shrub)COLOR.rgb*=INSTANCE_CUSTOM.rgb;
}

void fragment(){
    // Preserve the perforations between actual leaves well into the middle distance.
    float d=length(VERTEX);
    vec4 f=texture(sprays,UV,-.83);
    bool fir=UV.y>.5&&UV.x<.5;
    ALPHA=f.a;
    ALPHA_SCISSOR_THRESHOLD=mix(fir?.47:.64,fir?.31:.42,smoothstep(14.,110.,d));
    if(shrub)ALPHA_SCISSOR_THRESHOLD=.54+.47*smoothstep(12.,21.,d);
    float individual=clamp(.5+.91*(f.r-f.g)+.72*(f.b-.5),0.,1.);
    float lit=smoothstep(.36,.84,f.r*.62+f.b*.38);
    float value=dot(COLOR.rgb,vec3(.29,.59,.12));
    vec3 green=value*mix(vec3(.51,.86,.47),vec3(.84,1.19,.51),individual);
    vec3 leaf=mix(COLOR.rgb,green,max(-season_tint,0.)*.84);
    if(shrub)leaf=COLOR.rgb*mix(vec3(.81,.92,.83),vec3(1.29,.69,.81),smoothstep(-1.,0.,season_tint));
    leaf*=UV2.y*(.41+1.11*individual)*(fir?1.08:(shrub?1.04:.68));
    leaf*=mix(.79,1.06,motion)*mix(.71,1.21,lit);
    // A woodier central stem and lower absorption at new growth.
    float stem=(1.-smoothstep(.017,.057,abs(fract(UV.x*2.)-.5)))*(1.-motion);
    leaf=mix(leaf,leaf*vec3(1.22,.64,.46),stem*.77);
    leaf=mix(leaf,vec3(.71,.80,.87),max(season_tint,0.)*smoothstep(.50,.95,f.r)*.69);
    vec3 twig=normalize(crown+(f.rgb-vec3(.56))*(fir?.91:1.37));
    NORMAL=normalize(mat3(VIEW_MATRIX)*twig);
    ALBEDO=leaf;
    BACKLIGHT=leaf*(fir?.15:.28)*(.35+.65*motion);
    EMISSION=leaf*.047;
    ROUGHNESS=.94;
}
