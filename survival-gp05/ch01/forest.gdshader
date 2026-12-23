shader_type spatial;
uniform float season_tint=0.;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Shared v0.5.1 surface scans. Keep packed AO/roughness/metal and OpenGL normals linear.
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform sampler2D forest_shade : hint_default_black,repeat_disable,filter_linear_mipmap;
uniform sampler2D tread_sdf : repeat_disable,filter_linear_mipmap;
uniform sampler2D trail_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D trail_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D trail_norm : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D alpine_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D alpine_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D alpine_norm : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D lichen_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D lichen_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D lichen_norm : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D range_color : source_color,repeat_enable,filter_linear_mipmap;
#include "res://ch01/env/weather.gdshaderinc"

varying vec3 pos;
varying vec3 slope;
void vertex(){
    pos=VERTEX;
    slope=NORMAL;
}

void fragment(){
    float dist=distance(CAMERA_POSITION_WORLD,pos);
    vec3 n=normalize(slope);
    vec2 p=pos.xz;
    vec2 st=p+vec2(.073,-.085)*pos.y;
    vec4 c=texture(field,st*.00203);
    vec4 patch_n=texture(field,st*.0183);
    vec4 detail=texture(field,st*.092);
    float salt=patch_n.b*.41+patch_n.a*.37+detail.a*.22;
    vec2 ridge_uv=mat2(vec2(.81,.58),vec2(-.58,.81))*st;
    float upper=smoothstep(45.,99.,pos.y+12.*(c.a-.5));
    float cliff=smoothstep(.16,.53,1.-n.y+.32*(patch_n.b-.5)+.19*(detail.g-.5));
    float gully=abs(p.x-30.-.22*(p.y+48.)+(patch_n.a-.5)*3.);
    float shade_band=(1.-smoothstep(2.,12.,gully))*smoothstep(-109.,-60.,p.y)*(1.-smoothstep(-42.,-6.,p.y));
    float cold_wet=max(shade_band,upper*.39);
    vec2 path_uv=(p+vec2(24.,180.))/vec2(320.,304.);
    float worn=texture(tread_sdf,path_uv).r*6.;
    vec2 q=p-vec2(264.,-83.);
    float hut=1.-smoothstep(2.3,5.,length(q*vec2(.87,1.14))+(patch_n.b-.5)*1.5);
    float forest=smoothstep(2.,10.,pos.y);
    // One worn footpath, registered to the same bends as the route and map.
    // The drier inside edge breaks into loose grit, moss and leaf litter.
    float approach=1.-smoothstep(8.,28.,pos.y);
    vec4 grain=texture(field,p*.32+detail.ba*.028);
    float abrasion=.38*(detail.a-.5)+.27*(patch_n.b-.5)+.14*(grain.g-.5);
    float breadth=mix(.35,.59,approach)+abrasion;
    float road=1.-smoothstep(breadth-.124,breadth+.216,worn);
    road*=1.-.33*forest*smoothstep(.48,.73,salt+.31*(detail.g-.5));
    float margin=smoothstep(.23,.71,worn)*(1.-smoothstep(.85,1.68,worn));
    float bank_edge=approach*smoothstep(.43,1.97,worn);
    float damp=bank_edge*(1.-smoothstep(-23.,-.4,p.x))*smoothstep(-26.,27.,p.y);
    cold_wet=max(cold_wet,damp*.68);
    cliff=max(cliff,bank_edge*smoothstep(.13,.39,1.-n.y+.16*(detail.g-.5)+.08*(grain.b-.5)));
    vec2 local=p-vec2(49.,-124.);
    float along=dot(local,vec2(.82,-.573));
    float across=dot(local,vec2(.573,.82));
    float edge=length(vec2(along/39.,(across+3.*sin(along*.15))/18.));
    float glade=1.-smoothstep(.64,1.1,edge+.078*sin(across*.55+along*.22)+.16*(salt-.5));
    // Keep a narrow scuffed centre through the flowering heath.
    float step_wear=1.-smoothstep(.16+abrasion,.47+abrasion,worn);
    road=mix(road,step_wear,glade);
    road=max(road,hut*smoothstep(.15,.64,salt));
    vec2 uv=st*.288+.015*patch_n.ba;
    vec2 humus=ridge_uv*.195+.019*patch_n.ag;
    vec3 dirt=texture(trail_color,uv).rgb;
    vec2 trail_relief=texture(trail_norm,uv).rg*2.-1.;
    vec2 arm=texture(trail_arm,uv).rg;
    float dust=dot(dirt,vec3(.26,.57,.17));
    vec3 soil=mix(dirt,vec3(dust),.33)*vec3(1.26,1.19,1.08);
    // Mineral islands and broken yellow-green understory, darker in the fir stands.
    vec3 mottled=texture(alpine_color,humus).rgb;
    vec3 moss=mix(vec3(.34,.57,.32),vec3(1.05,.95,.58),smoothstep(.23,.74,salt));
    moss*=mix(vec3(1.),vec3(.55,.68,.72),upper);
    vec3 sod=mottled*moss;
    float litter=smoothstep(.26,.64,c.b*.29+detail.a*.23+patch_n.a*.48)*.82;
    vec3 bed=mix(sod,soil*mix(vec3(.75,.68,.47),vec3(.34,.32,.25),upper),litter);
    float moss_edge=smoothstep(.22,.96,worn+.38*(detail.g-.5))*(1.-hut);
    bed=mix(bed,soil*vec3(.68,.68,.59),.41*(1.-moss_edge));
    vec3 base=mix(bed,soil,road);
    // Keep the soil visible under the canopy. Moss fills hollows between
    // weathered plates and copper leaves gather at the shoulder.
    vec3 herbs=mix(vec3(.032,.064,.014),vec3(.159,.23,.055),smoothstep(.23,.71,salt));
    herbs*=mix(vec3(.78,1.22,.91),vec3(1.16,.90,.69),smoothstep(-1.,.17,season_tint));
    herbs*=.48+2.05*mottled+.45*grain.g;
    float herb_patch=smoothstep(.28,.73,patch_n.r*.51+.34*detail.b+.3*grain.a+.17*damp);
    base=mix(base,herbs,bank_edge*herb_patch*(.76-.53*litter));
    float flakes=smoothstep(.5,.79,grain.r*.45+grain.a*.29+detail.g*.26+.12*(1.-road));
    vec3 loam=mix(.77*soil,soil*vec3(1.52,1.24,.84),smoothstep(.24,.69,detail.b+.22*(grain.a-.5)));
    base=mix(base,loam,road*approach*.91);
    base=mix(base,soil*vec3(1.19,.83,.42),margin*flakes*.62*approach);
    vec2 slope_r=texture(alpine_norm,humus).rg*2.-1.;
    slope_r=mat2(vec2(.81,.58),vec2(-.58,.81))*slope_r;
    vec2 relief=mix(slope_r,trail_relief,max(road,litter*.65));
    vec3 bump=vec3(relief.x,0.,-relief.y);
    arm=mix(texture(alpine_arm,humus).rg,arm,max(road,litter*.65));

    if(cliff>.001){
        // Two steep projections; unlike a flat xz texture they retain stone scale on vertical banks.
        vec2 east=vec2(pos.z,-pos.y)*.207+patch_n.ba*.031;
        vec2 north=vec2(pos.x,-pos.y)*.207+patch_n.ga*.031;
        float face=smoothstep(.18,.82,abs(n.z)/(abs(n.x)+abs(n.z)+.0001));
        vec3 rock=mix(texture(lichen_color,east).rgb,texture(lichen_color,north).rgb,face);
        vec2 ar=mix(texture(lichen_arm,east).rg,texture(lichen_arm,north).rg,face);
        vec2 rx=texture(lichen_norm,east).rg*2.-1.;
        vec2 rz=texture(lichen_norm,north).rg*2.-1.;
        vec3 rock_bump=mix(vec3(0.,rx.y,rx.x),vec3(rz.x,rz.y,0.),face);
        base=mix(base,rock*mix(vec3(.59,.64,.59),vec3(1.12,1.06,.98),smoothstep(.25,.72,salt)),cliff);
        bump=mix(bump,rock_bump,cliff);
        arm=mix(arm,ar,cliff);
    }

    float far_fade=smoothstep(38.,144.,dist)*(1.-road*.63);
    vec3 regional=texture(range_color,st*.0128).rgb;
    float rock_slope=smoothstep(.13,.61,1.-n.y+.22*(c.b-.5));
    vec3 hillside=mix(vec3(.049,.074,.035),vec3(.16,.117,.062),smoothstep(.28,.75,c.a*.62+c.b*.38));
    hillside=mix(hillside,vec3(.113,.125,.135),rock_slope);
    hillside*=.48+3.4*dot(regional,vec3(.26,.57,.17));
    float wooded=smoothstep(26.,112.,dist)*smoothstep(.62,.88,n.y);
    vec3 crown=mix(vec3(.019,.051,.026),vec3(.124,.162,.054),smoothstep(.19,.78,grain.r*.48+patch_n.a*.52));
    crown*=mix(vec3(.79,1.13,.76),vec3(1.22,.91,.72),smoothstep(-1.,0.,season_tint));
    hillside=mix(hillside,crown,wooded*.74);
    base=mix(base*mix(.55,1.,arm.r),hillside,far_fade);
    float clump=texture(field,st*.122).g*.61+patch_n.g*.39;
    vec3 fresh=mix(vec3(.049,.114,.039),vec3(.206,.267,.092),smoothstep(.26,.75,clump));
    float roots=texture(trail_arm,uv*2.35).r;
    fresh*=mix(.74,1.15,roots)*mix(.72,1.13,smoothstep(.23,.72,salt));
    fresh*=mix(vec3(1.),vec3(1.18,.78,.88),smoothstep(-1.,0.,season_tint));
    fresh*=.46+2.13*mottled+detail.g*.34;
    base=mix(base,fresh,glade*(1.-cliff)*.89*(1.-road));
    // From the open switchback the ground continues well past the last
    // grass meshes. Resolve low, broken mats and half-buried rock shelves
    // on the same hillside, even where the turf scan has lost its grain.
    float shoulder=1.-smoothstep(51.,99.,length((p-vec2(51.,-122.))*vec2(.83,1.)));
    float undergrowth=shoulder*(1.-hut)*smoothstep(.37,1.58,worn);
    if(undergrowth>.001){
        vec3 w=n*n;
        vec3 block=pos*.15+.038*patch_n.rgb;
        vec4 tufts=texture(field,block.xy)*w.z+texture(field,block.zy)*w.x+grain*w.y;
        float lit=smoothstep(.29,.73,.52*tufts.b+.26*salt+.31*detail.g-.13*n.z);
        float humid=smoothstep(.21,.74,.51*tufts.g+.33*patch_n.r+.24*grain.a+.14*n.z);
        vec3 yew=mix(vec3(.013,.036,.015),vec3(.125,.172,.052),lit);
        yew*=mix(vec3(.86,1.02,.88),vec3(1.62,.85,.55),smoothstep(-1.,.04,season_tint));
        float tuft=humid*(.32+.48*far_fade+.18*(1.-glade));
        vec3 fleece=mix(base,yew,tuft);
        float gash=smoothstep(.11,.37,1.-n.y+.22*(tufts.r-.5)+.19*(detail.b-.5));
        vec3 slate=texture(lichen_color,block.xy).rgb*w.z+texture(lichen_color,block.zy).rgb*w.x+mottled*w.y;
        float mineral=smoothstep(.018,.171,slate.g+.041*(grain.r-.5));
        vec3 outcrop=mix(vec3(.032,.032,.026),vec3(.202,.188,.164),mineral);
        outcrop*=.61+.76*tufts.a+.22*detail.g;
        fleece=mix(fleece,outcrop,gash*(1.-.53*humid));
        fleece*=clamp(.41+.56*tufts.r+.56*detail.b+.35*(grain.g-.5),.37,1.48);
        base=mix(base,fleece,undergrowth);
        bump+=undergrowth*.41*vec3(tufts.b-.5,0.,tufts.r-.5);
    }
    float wetness=clamp(.025+.80*cold_wet+.13*shade_band+.28*(salt-.28)+weather_state.y*.73,0.,1.);
    float puddle=smoothstep(.46,.71,detail.a*.31+patch_n.b*.41+patch_n.a*.28)*smoothstep(.74,1.,n.y)*wetness;
    // Contact only: keep the original height map and path geometry untouched.
    vec2 posts=abs(q)-vec2(2.45,1.42);
    float feet=dot(posts,posts);
    vec2 embankment=max(abs(q-vec2(-.21,-2.22))-vec2(2.93,.18),vec2(0.));
    vec2 footprint=max(abs(q)-vec2(2.5,1.55),vec2(0.));
    vec2 cup=q-vec2(-.44,2.02);
    float ao=1.-.55*exp(-feet*14.)-.18*exp(-feet*1.8);
    ao*=1.-.61*exp(-dot(embankment,embankment)*6.);
    ao*=1.-.34*exp(-dot(footprint,footprint)*.66);
    ao*=1.-.76*exp(-dot(cup,cup)*105.);
    vec2 root=p-vec2(28.,-48.);
    vec2 log_axis=vec2(7.2,-4.2);
    vec2 log_pt=root-log_axis*clamp(dot(root,log_axis)/dot(log_axis,log_axis),0.,1.);
    ao*=1.-.62*exp(-dot(log_pt,log_pt)*.39);
    float contact=texture(forest_shade,path_uv).r;
    float bounds=min(min(path_uv.x,path_uv.y),min(1.-path_uv.x,1.-path_uv.y));
    base*=1.-.69*contact*smoothstep(0.,.018,bounds);
    float bank_fog=ribbon_fog(pos,CAMERA_POSITION_WORLD);
    float haze=smoothstep(64.,275.,dist);
    float clouds=cloud_shade(pos);
    float dark=1.-wetness*(.31+.19*puddle);
    base*=1.-.17*road*forest;
    base*=mix(vec3(1.055,1.014,.93),vec3(.71,.845,.77),shade_band*(.81+.19*patch_n.b));
    float drift=smoothstep(.33,.78,c.r*.58+patch_n.g*.42);
    base*=mix(vec3(.86,1.11,.93),vec3(1.19,1.01,.83),drift);
    base*=mix(vec3(1.),vec3(.85,1.13,.91),max(-season_tint,0.)*(1.-road));
    if(season_tint>0.){
        float cover=smoothstep(.12,.89,drift+.33*(detail.g-.5)+.21*(patch_n.a-.5));
        float snow=smoothstep(.56,.94,n.y)*(.31+.59*cover)*(1.-.65*road);
        base=mix(base,vec3(1.06,.96,.83)*dot(base,vec3(.29,.58,.13)),.78);
        base=mix(base,vec3(.60,.69,.77)*(.89+.21*detail.b),snow);
    }
    ALBEDO=base*mix(.68,1.11,c.a)*dark*mix(ao,1.,smoothstep(32.,74.,dist))*(.15+.85*clouds)*(1.-bank_fog);
    EMISSION=vec3(.061,.099,.153)*haze+vec3(.42,.51,.61)*bank_fog;
    ROUGHNESS=mix(mix(.54,.96,arm.g),.48-.26*puddle,wetness);
    SPECULAR=mix(.26,.48,wetness);
    bump-=n*dot(bump,n);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*(.99-.60*puddle)*(1.-far_fade)),0.)).xyz);
}
