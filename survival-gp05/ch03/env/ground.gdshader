shader_type spatial;
uniform float season_tint=0.;
uniform bool stone_belt=false;
uniform sampler2D broken_rock : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
#include "res://ch03/env/snow.gdshaderinc"
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D field : repeat_enable, filter_linear_mipmap_anisotropic;

uniform sampler2D trail_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D trail_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D trail_norm : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D alpine_color : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D alpine_norm : repeat_enable,filter_linear_mipmap;
uniform sampler2D alpine_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D range_color : source_color,repeat_enable,filter_linear_mipmap;
#include "res://ch03/env/weather.gdshaderinc"
varying vec3 pos;
varying vec3 slope;
varying float snow_load;
void vertex(){
    pos=VERTEX;
    slope=NORMAL;
    snow_load=local_snow(pos.xz);
}
// Angular rubble on exposed patches. The nearest two centres give a dark
// joint and the centre offset gives each block its own light-facing facet.
vec4 rubble(vec2 uv,float footprint){
    vec2 cell=floor(uv);
    vec2 rel=fract(uv);
    vec2 nearest=vec2(0.);
    vec2 runner=vec2(0.);
    float mineral=0.;
    float first=9.;
    float second=9.;
    for(int j=-1;j<=1;j++){
        for(int i=-1;i<=1;i++){
            vec2 tile=vec2(float(i),float(j));
            uvec2 k=uvec2(ivec2(cell+tile))*uvec2(1597334677u,3812015801u);
            uint h=(k.x^k.y)*2246822519u;
            h=(h^(h>>16u))*3266489917u;
            h=h^(h>>16u);
            vec2 jitter=vec2(float(h&65535u),float(h>>16u))/65535.;
            vec2 delta=tile+.025+.95*jitter-rel;
            float d=dot(delta,delta);
            if(d<first){
                runner=nearest;
                second=first;
                first=d;
                nearest=delta;
                mineral=float((h>>7u)&255u)/255.;
            }else{
                if(d<second){
                    runner=delta;
                    second=d;
                }
            }
        }
    }
    // Signed distance to the bisector in cell units. Integrate the dark gap
    // over a pixel instead of letting its width collapse during a tracking shot.
    float joint=.5*(second-first)/max(.08,length(nearest-runner));
    float aa=.018+.55*footprint;
    float rim=stone_belt ? smoothstep(.055-aa,.055+aa,joint) : smoothstep(.008,.125,second-first);
    return vec4(nearest,rim,mineral);
}
void fragment(){
    float dist=distance(CAMERA_POSITION_WORLD,pos);
    vec2 st=pos.xz+vec2(.13,-.23)*pos.y;
    vec4 med=texture(field,st*.016);
    vec4 broad=texture(field,st*.00158);
    vec4 fine=texture(field,st*.125);
    vec3 n=normalize(slope);
    float path_width=.28+(med.b-.5)*.32+(fine.g-.5)*.26;
    float rubbed=1.-smoothstep(path_width-.05,path_width+.42,UV.x);
    float tread=rubbed*(1.-smoothstep(.14,.71,UV.y));
    tread*=.24+.61*smoothstep(.3,.67,med.g+.27*(fine.r-.5));
    // Break up the tread on exposed stone. Keep the saddle, pale cleft,
    // old camp and cloud lip readable even before the snowpack builds.
    float upper=smoothstep(554.,586.,pos.x)*(1.-smoothstep(661.,680.,pos.x));
    float outcrop=smoothstep(.41,.8,UV.y);
    float worn=smoothstep(.29,.68,med.g*.49+med.a*.34+fine.r*.17);
    tread*=1.-max(outcrop,upper*.87)*(.57+.43*worn);
    float clearing=1.-smoothstep(.9,2.45,length(pos.xz-vec2(687.,-905.)));
    tread=max(tread,clearing*smoothstep(.21,.78,med.r*.24+fine.b*.44+.34));
    vec2 sod=st*.146;
    vec3 scrub=texture(alpine_color,sod).rgb;
    float grain=clamp(dot(scrub,vec3(1.7,2.1,1.4)),0.,1.);
    float drift=snow_load+(.45*(med.b-.5)+.23*(med.a-.5)+.13*(fine.g-.5)+.21*(grain-.5))*min(1.,snow_load*5.);
    float snow=smoothstep(.052,.53,drift)*smoothstep(.57,.91,n.y);
    float buried=smoothstep(.21,.64,drift)*smoothstep(.61,.91,n.y);
    tread*=1.-buried;
    snow*=1.-.62*tread;
    vec2 road=st*.299+.012*med.ba;
    vec3 dirt=texture(trail_color,road).rgb;
    float foundation=1.;
    if(clearing>0.){
        // SurveyRig tripod footprint in the site's right/forward basis.
        vec2 local=pos.xz-vec2(687.,-905.);
        vec2 pad=vec2(abs(dot(local,vec2(.894427,.447214))),dot(local,vec2(.447214,-.894427))+1.02);
        float foot=min(length(pad-vec2(1.82,0.)),length(local-vec2(.91232,-1.82463)));
        foundation=mix(.36,1.,smoothstep(.29,.94,foot));
        vec2 small=st.yx*.94+med.ga*.033;
        vec3 gravel=texture(trail_color,small).rgb;
        dirt=mix(dirt,gravel*vec3(.77,.72,.66),.48*clearing);
    }
    vec3 soil=mix(dirt,vec3(dot(dirt,vec3(.26,.57,.17))),.32)*vec3(1.24,1.19,1.16);
    float m=med.a*.54+med.b*.28+fine.b*.18;
    vec3 patches=mix(vec3(.39,.55,.26),vec3(1.27,1.01,.52),smoothstep(.28,.69,m));
    float stony=smoothstep(.21,.83,(1.-n.y)*1.73+UV.y*.83+(med.a-.5)*.53);
    vec3 meadow=scrub*mix(patches,vec3(.81,.84,.93),stony);
    // Dry heath between the two raised shoulders. Leave the basin distinct.
    float heath=stone_belt ? (1.-smoothstep(66.,147.,abs(pos.x-1606.)))*
                (1.-smoothstep(30.,71.,abs(pos.z+1035.))) : 0.;
    float russet=heath*(.57+.35*season_tint);
    meadow*=mix(vec3(1.),vec3(1.33,.61,.53),russet);
    meadow*=1.+.14*rubbed;
    vec3 albedo=mix(meadow,soil,tread);
    vec2 relief=mix(texture(alpine_norm,sod).rg,texture(trail_norm,road).rg,tread)*2.-1.;
    vec2 arm=mix(texture(alpine_arm,sod).rg,texture(trail_arm,road).rg,tread);
    float wet=(1.-snow)*weather_state.y*(.59+.41*smoothstep(.19,.58,med.g*arm.r))*smoothstep(.38,.88,n.y);
    float pool=smoothstep(.47,.69,fine.a*.19+med.b*.56+med.a*.25)*tread;
    float mix_far=smoothstep(35.,128.,dist)*(1.-tread);
    vec3 satmap=texture(range_color,st*.013).rgb;
    vec3 broadmap=texture(range_color,mat2(vec2(.81,.58),vec2(-.58,.81))*st*.003).rgb;
    float band=dot(satmap*1.85+broadmap,vec3(.299,.587,.114));
    float straw=smoothstep(.27,.66,broad.b*.45+broad.g*.29+med.a*.26);
    vec3 hill=mix(vec3(.054,.085,.034),vec3(.54,.342,.105),straw);
    float seams=(med.a-.5)*.29+(med.b-.5)*.17+(satmap.r-.23)*.36;
    float cliff=smoothstep(.16,.38,1.-n.y+(broad.g-.5)*.27+seams);
    hill=mix(hill,vec3(.142,.154,.177)*(.69+.66*med.g),cliff);
    float tongue=smoothstep(.36,.77,UV.y+.27*(med.b-.5)+.17*(fine.g-.5));
    hill=mix(hill,vec3(.179,.163,.143)*(.72+.49*med.b),tongue*.78);
    float hollow=(1.-smoothstep(205.,244.,pos.y))*smoothstep(.28,.72,med.a+.16*med.g);
    hill=mix(hill,vec3(.059,.104,.051),.58*hollow*(1.-tongue));
    hill=mix(hill,vec3(.025,.061,.107)*(.43+.87*broad.a+.44*broad.g),smoothstep(118.,794.,dist));
    // Sharper valley facets dissolve into cooler, desaturated ridges.
    float folded=smoothstep(130.,540.,dist);
    float walls=smoothstep(.14,.58,1.-n.y+.14*(med.a-.5));
    float grassline=smoothstep(-270.,82.,pos.y+77.*(broad.a-.5));
    vec3 belt=mix(vec3(.014,.053,.056),vec3(.103,.124,.077),grassline);
    belt=mix(belt,vec3(.141,.148,.171),walls);
    float gullies=smoothstep(.11,.71,abs(n.x+.58*n.z)+.22*med.b);
    hill=mix(hill,belt*(.34+band*1.76)*(.53+.66*gullies),.82*folded);
    albedo=mix(albedo*mix(.60,1.,arm.r),hill*(.26+band*1.97),mix_far);
    float apron=stone_belt ? (1.-smoothstep(36.,125.,abs(pos.x-1052.-.27*(pos.z+821.))))*
                (1.-smoothstep(92.,177.,abs(pos.z+875.))) : 0.;
    float block=smoothstep(.53,.87,UV.y+apron*.24+(med.b-.5)*.46+(fine.a-.5)*.23);
    // Sleeves of low fir, wind-dried heath and fresh scree use different
    // colour ranges even when seen above the mesh LOD transition.
    float rubble_band=apron;
    float gravel=0.;
    float exposure=1.-smoothstep(145.,340.,dist);
    if(stone_belt){
        vec2 q=pos.xz;
        float bend=1.25*sin(q.y*.15)+.64*sin(q.x*.37+q.y*.29);
        float ledge=sin(q.x*.34-q.y*.117+bend);
        float seam=ledge+.41*cos(q.y*.19+q.x*.16)+.53*sin(.091*q.x-.058*q.y)+.21*sin(.64*q.x+.51*q.y);
        // Erode the broad, repeating lobes at three scales. The long
        // troughs still line up with the gaps in the instanced rock bands.
        float cuts=dot(med.rgb-.5,vec3(1.67,-.97,.88))+1.61*(fine.g-.5)+.87*(fine.b-.5);
        float split=seam+.53*cuts;
        float green=apron*smoothstep(.61,1.17,split+cuts*.46+.58*(broad.a-.5));
        float tor=1.-smoothstep(12.,47.,distance(q,vec2(1044.,-1027.)));
        float divide=1.-smoothstep(38.,104.,length((q-vec2(1239.,-1037.))*vec2(.76,1.35)));
        float pasture=1.-smoothstep(28.,81.,distance(q,vec2(1766.,-642.)));
        float crest=1.-smoothstep(44.,115.,distance(q,vec2(843.,-952.)));
        float rim=1.-smoothstep(12.,39.,distance(q,vec2(1954.,-1007.)));
        // The high fan widens towards the shoulder. The heath has smaller,
        // separate stone islands with the same edges as the visible mesh.
        vec2 ridge=q-vec2(846.,-958.);
        vec2 fan=vec2(dot(ridge,vec2(.71,-.70)),dot(ridge,vec2(.70,.71)));
        fan.y+=2.31*sin(fan.x*.182)+2.35*(med.r-.5);
        float spine=1.-smoothstep(.53,1.18,length(fan/vec2(34.,9.2)));
        float chips=smoothstep(.39,.72,.46*med.r+.32*fine.g+.22*broad.b);
        float terrace=heath*(1.-smoothstep(-.71,.21,split))*(.27+.55*chips);
        gravel=max(max(spine,terrace),max(apron-green,tor*(.26+.54*chips)));
        float grass=max(max(divide,crest),max(pasture,tor));
        float patch=smoothstep(.31,.69,.56*med.b+.27*fine.a+.17*broad.g);
        float gr=clamp(grass+green,0.,1.);
        vec3 moss=mix(vec3(.043,.092,.021),vec3(.191,.312,.057),patch);
        vec3 peat=mix(vec3(.032,.012,.004),vec3(.137,.062,.015),patch);
        vec3 cover=mix(moss,peat,heath);
        // Grass from the valley through to the slab apron stays visible
        // between the bright bands, even beyond the last geometry cluster.
        cover=mix(cover,moss*vec3(.66,.73,.81),green);
        cover*=.68+.61*texture(field,st*.42).b;
        albedo=mix(albedo,cover*(.44+band*1.53)*(.62+.73*fine.g),max(gr,heath)*(.81+.14*heath-.39*tread));
        rubble_band=max(gravel,max(rim,tor*.57));
        block*=1.-.98*max(gr,heath);
        block=max(block,gravel);
        block=max(block,rubble_band*smoothstep(.23,.57,.66*med.a+.34*fine.g+.19*apron));
        // Small plates remain as broken pale flecks high on the slopes.
        block=max(block,gr*smoothstep(.63,.78,.54*fine.g+.31*med.b+.15*fine.a));
    }
    if(block>.001 || (stone_belt && n.y<.87)){
        vec3 face=pow(abs(n),vec3(4.));
        face/=max(.001,face.x+face.y+face.z);
        vec3 uvw=pos*.25+.053*med.agr;
        vec3 stone=texture(broken_rock,uvw.zy).rgb*face.x+
                   texture(broken_rock,uvw.xz).rgb*face.y+
                   texture(broken_rock,uvw.xy).rgb*face.z;
        float value=dot(stone,vec3(.26,.57,.17));
        float plates=smoothstep(.12,.45,1.-n.y+.21*(med.a-.5)+.18*(fine.r-.5));
        stone=(mix(stone,vec3(value),.62)+.028)*vec3(1.12,1.07,1.02)*(.53+.61*med.a+.32*fine.r);
        float rock_mix=max(block,plates*(1.-.72*heath))*(.97-.59*smoothstep(100.,490.,dist));
        float summit=1.-smoothstep(8.,36.,distance(pos.xz,vec2(687.,-905.)));
        rock_mix*=1.-.88*summit*smoothstep(.18,.49,med.a+.48*(fine.g-.5));
        // Resolve cracks only while they cover pixels. An analytic joint
        // edge keeps the high frequency layer from sparkling during a pan.
        float stone_fade=1.-(stone_belt ? smoothstep(176.,385.,dist) : smoothstep(87.,245.,dist));
        if(stone_fade>.001){
            vec2 bed=pos.xz+pos.y*vec2(.31,.42);
            vec2 split=texture(field,bed*.47).br-.5;
            vec2 uv=mat2(vec2(.87,.49),vec2(-.49,.87))*bed;
            vec2 cell=uv*vec2(2.37,3.63)+.54*med.ba+.41*fine.ag+.24*split;
            float footprint=max(length(dFdx(cell)),length(dFdy(cell)));
            vec4 chip=rubble(cell,footprint);
            float facet=clamp(.96+.84*chip.x-.56*chip.y,.42,1.49);
            facet+=gravel*(.36*chip.w-.09);
            float fissure=mix(.19-.107*gravel,facet,chip.z);
            float flake=texture(field,cell*.26).g;
            float shade=fissure*(.68+.62*flake);
            float resolve=1.-(stone_belt ? smoothstep(.17,.55,footprint) : smoothstep(.22,.86,footprint));
            shade=mix(.82,shade,resolve);
            // The second, wider set of fractures is fixed in the same bed.
            // At grazing angles it remains legible after the small chips merge.
            if(gravel>.001){
                vec2 strata=uv.yx*vec2(1.41,1.08)+.45*med.ag+.22*split;
                float span=max(length(dFdx(strata)),length(dFdy(strata)));
                vec4 slab=rubble(strata,span);
                float area=1.-smoothstep(.14,.51,span);
                float grey=.81+.63*slab.w+.65*slab.x-.39*slab.y;
                float plate=mix(.062,grey,slab.z);
                float blend=smoothstep(28.,102.,dist);
                shade*=mix(1.,plate,area*gravel*(.34+.46*blend));
                shade=mix(shade,plate*(.77+.47*flake),area*gravel*blend*.42);
            }
            stone*=mix(1.,shade,stone_fade*(.33+.55*rubble_band));
            vec3 fresh=mix(vec3(.227,.219,.217),vec3(.582,.568,.559),.63*med.b+.37*flake);
            fresh*=max(.073,shade)*(.87+.53*fine.b);
            stone=mix(stone,fresh,gravel*stone_fade*.88);
            relief=mix(relief,chip.xy*1.18,rock_mix*stone_fade*resolve*(.25+.48*gravel));
        }
        stone*=mix(vec3(1.),vec3(1.89,1.89,1.94),rubble_band*(1.-.88*gravel*stone_fade));
        albedo=mix(albedo,stone,rock_mix*(1.-tread));
    }
    // Bright slabs break the meadow into discontinuous islands above the treeline.
    float crown=1.-smoothstep(6.,37.,distance(pos.xz,vec2(687.,-905.)));
    if(crown>.001){
        float green=smoothstep(.22,.74,med.a+.33*(fine.g-.5));
        vec3 turf=mix(vec3(.051,.099,.021),vec3(.189,.263,.074),green)*(.42+.96*fine.a);
        albedo=mix(albedo,turf,crown*(1.-tread)*.61);
    }
    float shade=cloud_shade(pos); albedo*=.72+.22*med.b+.22*fine.g+.13*broad.a;
    float haze=1.-exp(-dist*.00056);
    float mist=ribbon_fog(pos,CAMERA_POSITION_WORLD)*(1.-.61*gravel*exposure);
    albedo=mix(albedo,vec3(.145,.195,.235),haze);
    float ao=.94*foundation;
    albedo*=mix(vec3(.83,1.04,.91),vec3(1.19,1.03,.86),smoothstep(.2,.83,broad.g));
    albedo*=mix(vec3(1.),vec3(.68,1.19,.83),max(-season_tint,0.)*(1.-tread)*(1.-block));
    vec3 powder=mix(vec3(.43,.56,.71),vec3(.84,.89,.93),med.a*.61+fine.b*.27+broad.g*.12);
    powder*=.91+.14*grain+.048*fine.a;
    albedo=mix(albedo,powder,snow);
    ALBEDO=albedo*mix(ao,1.,smoothstep(34.,53.,dist))*shade*(1.-mist)*(1.-wet*(.42+.19*pool));
    EMISSION=vec3(.047,.095,.176)*haze+vec3(.51,.57,.66)*mist;
    ROUGHNESS=mix(mix(mix(.55,.96,arm.g),.39-.24*pool,wet),.91,snow);
    SPECULAR=mix(mix(.22,.57,wet),.14,snow);
    vec3 bump=vec3(relief.x,0.,-relief.y);
    bump=mix(bump,vec3(fine.g-.5,0.,med.a-.5)*.082+bump*.11,snow);
    vec3 facets=vec3(med.b-.5,0.,med.g-.5)*(.10+.59*cliff);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+mix(bump*(.91-.70*pool*wet),facets,mix_far)),0.)).xyz);
    // Only the traverse grid encodes a shoreline above the 0..8 trail range.
    if(UV.x>8.){
        float depth=smoothstep(11.8,16.,UV.x);
        vec2 a=texture(field,pos.xz*vec2(.037,.119)+vec2(.024,.008)*weather_state.w).rg-.5;
        vec2 b=texture(field,pos.zx*vec2(.36,.19)-vec2(.046,.079)*weather_state.w).gb-.5;
        vec2 ripple=(a+.36*b)*(.072+.055*weather_state.z);
        float edge=UV.x+.82*b.x+.51*a.y;
        float water=smoothstep(11.59,12.36,edge);
        ALBEDO*=1.-.41*smoothstep(8.,11.95,edge)*(1.-snow);
        float grazing=pow(1.-clamp(normalize(CAMERA_POSITION_WORLD-pos).y,0.,1.),3.);
        vec3 bed=mix(vec3(.043,.122,.116),vec3(.137,.278,.218),fine.b*.58+med.r*.42);
        vec3 basin=mix(vec3(.009,.051,.086),vec3(.026,.127,.142),med.a*.55+broad.b*.45);
        vec3 lake=mix(bed,basin,depth);
        lake=mix(lake,vec3(.144,.214,.255),grazing*.64);
        ALBEDO=mix(ALBEDO,lake*shade*(1.-mist),water);
        NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(normalize(vec3(ripple.x,1.,ripple.y)),0.)).xyz,water));
        ROUGHNESS=mix(ROUGHNESS,.36+.12*weather_state.y,water);
        SPECULAR=mix(SPECULAR,.095,water);
    }
    // March a short horizontal bank in the valley, clipped by the surveyed slopes.
    if(pos.y < 174.) {
        vec3 ray=pos-CAMERA_POSITION_WORLD;
        float trans=1.;
        vec3 cloud=vec3(0.);
        for(int i=0;i<12;i++){
            float alt=-176.+float(i)*8.;
            float t=(CAMERA_POSITION_WORLD.y+alt)/max(1.,-ray.y);
            vec2 at=CAMERA_POSITION_WORLD.xz+ray.xz*t;
            vec4 f=textureLod(field,(at-vec2(weather_state.w,0.))*.00036,0.);
            vec4 g=textureLod(field,at*.0014,0.);
            float top=f.a*.51+f.b*.21+g.a*.17+g.b*.11;
            float rho=smoothstep(.40,.585,top-abs(alt+134.)*.0032);
            rho*=smoothstep(0.,.14,1.-t)*mix(.28,.47,weather_state.x)*smoothstep(.045,.245,-ray.y/length(ray));
            cloud+=trans*rho*mix(vec3(.83,.87,.93),vec3(.26,.36,.51),float(i)/11.);
            trans*=1.-rho;
        }
        ALBEDO*=trans;
        EMISSION=EMISSION*trans+cloud;
    }

}
