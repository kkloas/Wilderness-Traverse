shader_type spatial;
uniform float season_tint=0.;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Shared v0.5.1 surface scans. Keep packed AO/roughness/metal and OpenGL normals linear.
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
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
#include "res://ch02/env/weather.gdshaderinc"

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
    float upper=smoothstep(135.,190.,pos.y+12.*(c.a-.5));
    float cliff=smoothstep(.16,.53,1.-n.y+.32*(patch_n.b-.5)+.19*(detail.g-.5));
    float gully=length((p-vec2(317.,-275.))*vec2(.35,1.));
    float shade_band=(1.-smoothstep(4.,25.,gully));
    float cold_wet=max(shade_band,(1.-upper)*.40);
    float worn=texture(tread_sdf,(p+vec2(-190.,560.))/vec2(360.,512.)).r*6.;
    vec2 q=p-vec2(264.,-83.);
    float hut=1.-smoothstep(2.3,5.,length(q*vec2(.87,1.14))+(patch_n.b-.5)*1.5);
    float canopy=smoothstep(125.,185.,pos.y);
    float breadth=mix(.36,.19,canopy)+(patch_n.b-.5)*.24+(detail.b-.5)*.17;
    float road=1.-smoothstep(breadth-.10,breadth+.17,worn);
    float trampled=1.-smoothstep(.14,.64,worn+.25*(detail.g-.5));
    road*=1.-(.39+.55*canopy)*smoothstep(.31,.61,salt+.28*(patch_n.g-.5));
    road*=1.-.71*smoothstep(191.,212.,pos.y)*smoothstep(.42,.72,patch_n.g+.5*(patch_n.b-.5));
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
    moss*=mix(vec3(.64,.75,.76),vec3(1.45,1.03,.72),upper);
    vec3 sod=mottled*moss;
    float litter=smoothstep(.26,.64,c.b*.29+detail.a*.23+patch_n.a*.48)*.82;
    vec3 bed=mix(sod,soil*mix(vec3(.34,.32,.25),vec3(.95,.72,.47),upper),litter);
    float moss_edge=smoothstep(.19,.82,worn+.39*(detail.g-.5))*(1.-hut);
    bed=mix(bed,soil*vec3(.68,.68,.59),.36*(1.-moss_edge));
    bed=mix(bed,sod*(1.+.13*trampled),upper*(.31+.43*max(-season_tint,0.)));
    vec3 base=mix(bed,soil,road);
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
    hillside*=mix(vec3(.80,.93,.87),vec3(1.53,1.14,.83),upper);
    hillside=mix(hillside,vec3(.113,.125,.135),rock_slope);
    hillside*=.48+3.4*dot(regional,vec3(.26,.57,.17));
    base=mix(base*mix(.55,1.,arm.r),hillside,far_fade);
    base*=mix(vec3(1.),vec3(.65,1.14,.88),max(-season_tint,0.)*upper*(1.-road)*(1.-cliff));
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
    vec2 root=p-vec2(419.,-350.);
    vec2 log_axis=vec2(2.4,1.45);
    vec2 log_pt=root-log_axis*clamp(dot(root,log_axis)/dot(log_axis,log_axis),0.,1.);
    ao*=1.-.62*exp(-dot(log_pt,log_pt)*.39);
    vec2 gate=p-vec2(490.,-510.);
    vec2 local=vec2(dot(gate,vec2(.894427,.447214)),dot(gate,vec2(.447214,-.894427)));
    vec2 left=local-vec2(-2.75,-.65);
    vec2 right=local-vec2(2.85,.4);
    ao*=1.-.79*exp(-dot(left,left)*.55)-.78*exp(-dot(right,right)*.58);
    float tread_sand=1.-smoothstep(.61,1.85,worn);
    vec3 meadow=mix(vec3(.09,.084,.052),vec3(.41,.242,.084),smoothstep(.23,.82,patch_n.r*.37+c.g*.15+detail.b*.23+c.b*.25));
    float grass=(.29+.37*salt)*(1.-tread_sand)*upper*(1.-cliff);
    base=mix(base,meadow*(.34+1.86*mottled+.53*detail.b)*(1.-.4*far_fade),grass);
    float heath=1.-smoothstep(.71,1.15,length((p-vec2(305.,-366.))/vec2(87.,78.))+.29*(salt-.5));
    heath=max(heath,1.-smoothstep(.68,1.18,length((p-vec2(330.,-429.))/vec2(32.,27.))+.22*(salt-.5)));
    vec3 summer=mix(vec3(.042,.086,.026),vec3(.207,.223,.069),smoothstep(.26,.74,salt));
    summer*=.43+2.12*mottled+detail.g*.33;
    base=mix(base,summer,heath*max(-season_tint,0.)*(1.-.24*trampled)*(1.-cliff)*.88);
    float bank_fog=ribbon_fog(pos,CAMERA_POSITION_WORLD);
    float haze=smoothstep(64.,275.,dist);
    float clouds=cloud_shade(pos);
    float dark=1.-wetness*(.31+.19*puddle);
    float drift=smoothstep(.33,.78,c.r*.58+patch_n.g*.42);
    base*=mix(vec3(.86,1.11,.93),vec3(1.19,1.01,.83),drift);
    base*=mix(vec3(1.),vec3(.85,1.13,.91),max(-season_tint,0.)*(1.-road));
    base=mix(base,vec3(.60,.70,.79),max(season_tint,0.)*smoothstep(.64,.96,n.y)*(.31+.53*drift)*(1.-.61*road));
    ALBEDO=base*mix(.68,1.11,c.a)*dark*mix(ao,1.,smoothstep(32.,74.,dist))*(.15+.85*clouds)*(1.-bank_fog);
    EMISSION=vec3(.025,.039,.062)*haze+vec3(.42,.51,.61)*bank_fog;
    ROUGHNESS=mix(mix(.54,.96,arm.g),.48-.26*puddle,wetness);
    SPECULAR=mix(.26,.48,wetness);
    bump-=n*dot(bump,n);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*(.99-.60*puddle)*(1.-far_fade)),0.)).xyz);
}

