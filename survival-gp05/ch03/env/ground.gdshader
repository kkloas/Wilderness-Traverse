shader_type spatial;
uniform float season_tint=0.;
uniform bool stone_belt=false;
uniform bool north_slope=false;
uniform bool sedge_enabled=false;
uniform vec2 fork_tip=vec2(0.);
uniform vec2 slab_crest=vec2(0.);
uniform vec2 fir_turn=vec2(0.);
uniform vec2 shoulder=vec2(0.);
uniform vec2 road_bend=vec2(0.);
uniform vec2 forest_exit=vec2(0.);
uniform sampler2D station_shade : hint_default_black,repeat_disable,filter_linear_mipmap;
uniform vec4 station_bounds=vec4(0.);
uniform sampler2D talus_shade : hint_default_black,repeat_disable,filter_linear_mipmap;
uniform vec4 talus_bounds=vec4(0.);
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
uniform sampler2D granite_normal : repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D granite_arm : repeat_enable,filter_linear_mipmap;
uniform sampler2D pass_elevation : repeat_disable,filter_nearest;
uniform vec2 pass_origin;
uniform float survey_step=1.;
varying float shelter;
varying float pass_mask;
varying vec3 pos;
varying vec3 slope;
varying float snow_load;
// Signed curvature over two baselines. Opposing samples cancel the grade
// on a planar slope and keep the shaded seams in the same place at any LOD.
float hollow_at(ivec2 cell, int span, float altitude){
    ivec2 u=ivec2(span,0);
    ivec2 v=u.yx;
    float across=texelFetch(pass_elevation,cell-u,0).r+texelFetch(pass_elevation,cell+u,0).r;
    float along=texelFetch(pass_elevation,cell-v,0).r+texelFetch(pass_elevation,cell+v,0).r;
    return (across+along-4.*altitude)/float(span);
}

void vertex(){
    pos=VERTEX;
    slope=NORMAL;
    snow_load=local_snow(pos.xz);
    pass_mask=0.;
    shelter=0.;
    if(north_slope){
        // Retreat into the fir understory below the exposed granite steps.
        pass_mask=smoothstep(154.,222.,pos.y)*smoothstep(105.,149.,distance(pos.xz,vec2(1954.,-1007.)));
        pass_mask*=1.-smoothstep(2330.,2430.,pos.x);
    }else if(stone_belt){
        vec2 delta=(pos.xz-vec2(922.,-1042.))/vec2(198.,182.);
        float divide=smoothstep(1080.,1154.,pos.x)*(1.-smoothstep(1805.,1910.,pos.x));
        divide*=smoothstep(-1214.,-1117.,pos.z)*(1.-smoothstep(-717.,-607.,pos.z));
        divide*=smoothstep(86.,124.,distance(pos.xz,vec2(1781.,-679.)));
        divide*=1.-smoothstep(8.,8.8,UV.x);
        pass_mask=max(1.-smoothstep(.65,1.,length(delta)),divide);
    }else{
        vec2 delta=(pos.xz-vec2(426.,-700.))/vec2(161.,203.);
        float entry=1.-smoothstep(.56,1.,length((pos.xz-vec2(477.,-559.))/vec2(102.,63.)));
        float high=1.-smoothstep(.67,1.,length((pos.xz-vec2(502.,-922.))/vec2(256.,129.)));
        high*=smoothstep(24.,52.,distance(pos.xz,vec2(687.,-905.)));
        pass_mask=max(1.-smoothstep(.65,1.,length(delta)),max(entry,high));
    }
    if(pass_mask>0.){
        ivec2 cell=ivec2(round((pos.xz-pass_origin)/survey_step));
        ivec2 size=textureSize(pass_elevation,0);
        if(all(greaterThanEqual(cell,ivec2(19))) && all(lessThan(cell,size-ivec2(19)))){
            float valley=.54*hollow_at(cell,4,pos.y)+.46*hollow_at(cell,19,pos.y);
            shelter=smoothstep(.02,.82,valley);
        }
    }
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
#include "res://mobile/Display.gdshaderinc"
void fragment(){
    float dist=distance(CAMERA_POSITION_WORLD,pos);
    vec2 st=pos.xz+vec2(.13,-.23)*pos.y;
    vec4 med=texture(field,st*.016);
    vec4 broad=texture(field,st*.00158);
    vec4 fine=texture(field,st*.125);
    vec3 n=normalize(slope);
    float path_width=.28+(med.b-.5)*.32+(fine.g-.5)*.26;
    float station=stone_belt ? 1.-smoothstep(62.,112.,distance(pos.xz,vec2(1781.,-679.))) : 0.;
    float rubbed=1.-smoothstep(path_width-.05,path_width+.42,UV.x);
    float tread=rubbed*(1.-smoothstep(.14,.71,UV.y));
    tread*=.24+.61*smoothstep(.3,.67,med.g+.27*(fine.r-.5));
    float woodland=north_slope ? 1.-smoothstep(162.,234.,pos.y+14.*(med.g-.5)) : 0.;
    if(north_slope){
        // Worn slabs first, then a narrow forest trail widening into the valley road.
        float width=.40+.32*woodland+.69*(1.-smoothstep(31.,66.,pos.y))+.23*(fine.b-.5);
        tread=max(tread,(1.-smoothstep(width*.43,width+.38,UV.x))*(.41+.42*woodland));
    }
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
    // Intermittent wear through the meadow, away from the lake and scree.
    tread=max(tread,station*rubbed*(.33+.55*smoothstep(.24,.68,med.b*.61+fine.a*.39)));
    // The two exposed crossings read as a narrow, broken line in the turf.
    // UV.x follows the baked bends, including the lee fork at the saddle.
    float col=stone_belt ? smoothstep(812.,844.,pos.x)*(1.-smoothstep(972.,1003.,pos.x))
                         *(1.-smoothstep(-940.,-916.,pos.z)) :
                         smoothstep(-856.,-824.,pos.z)*(1.-smoothstep(-628.,-601.,pos.z))*
                         (1.-smoothstep(485.,510.,pos.x));
    float ridge_wear=col*(1.-smoothstep(.34,.96,UV.x+.19*(fine.a-.5)))*(.53+.33*med.g);
    // Intermittent scuffing follows the width of a foot track, not the walkable bench.
    float trace=1.-smoothstep(.09,.46,UV.x+.22*(fine.r-.5));
    ridge_wear*=mix(1.,trace,pass_mask);
    tread=max(tread,ridge_wear);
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
    float notch=0.;
    float lee_wall=0.;
    float exposure=1.-smoothstep(145.,340.,dist);
    if(stone_belt){
        vec2 q=pos.xz;
        float bend=1.25*sin(q.y*.15)+.64*sin(q.x*.37+q.y*.29);
        float ledge=sin(q.x*.34-q.y*.117+bend);
        float seam=ledge+.41*cos(q.y*.19+q.x*.16)+.53*sin(.091*q.x-.058*q.y)+.21*sin(.64*q.x+.51*q.y);
        // Same long grass seams as TraverseRocks._turf_seam.
        float river=(1.-smoothstep(65.,109.,abs(q.x-1046.)))*(1.-smoothstep(88.,118.,abs(q.y+878.)));
        float moor=(1.-smoothstep(41.,81.,abs(q.x-1606.)))*(1.-smoothstep(26.,49.,abs(q.y+1035.)));
        seam+=1.43*river*sin(.119*(q.x-.23*q.y)+1.53*sin(.066*q.y));
        seam+=moor*(.52+1.47*sin(.26*q.y-.12*q.x+.76*cos(q.x*.23)));
        // Erode the broad, repeating lobes at three scales. The long
        // troughs still line up with the gaps in the instanced rock bands.
        float cuts=dot(med.rgb-.5,vec3(1.67,-.97,.88))+1.61*(fine.g-.5)+.87*(fine.b-.5);
        float split=seam+.53*cuts;
        float green=apron*smoothstep(.61,1.17,split+cuts*.46+.58*(broad.a-.5));
        float tor=1.-smoothstep(12.,47.,distance(q,vec2(1044.,-1027.)));
        float divide=1.-smoothstep(38.,104.,length((q-vec2(1239.,-1037.))*vec2(.76,1.35)));
        // Follow the shoulder through the notch. The two sides remain
        // different even when the nearby blade meshes have faded out.
        float shoulder_z=q.y+1023.-.12*(q.x-1307.)-12.*sin((q.x-1296.)*.046);
        notch=smoothstep(1194.,1236.,q.x)*(1.-smoothstep(1528.,1560.,q.x));
        notch*=1.-smoothstep(29.,63.,abs(shoulder_z));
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
        // Match the gravel fan and its broken, grassy margins to the
        // actual fault above the lower pass, right down to the crossing.
        vec2 toe=q-vec2(1353.,-818.);
        float fall=toe.x+.49*toe.y+2.15*sin(.16*toe.y)+1.94*cuts;
        float chute=(1.-smoothstep(1.1,7.2,abs(fall)))*(1.-smoothstep(21.,32.,abs(toe.y)));
        gravel=max(gravel,chute*(.6+.38*chips));
        float grass=max(max(divide,crest),max(pasture,tor));
        float patch=smoothstep(.31,.69,.56*med.b+.27*fine.a+.17*broad.g);
        float gr=clamp(max(grass,station*.83)+green,0.,1.);
        vec3 moss=mix(vec3(.043,.092,.021),vec3(.191,.312,.057),patch);
        vec3 peat=mix(vec3(.046,.025,.009),vec3(.178,.105,.034),patch);
        vec3 turf=mix(vec3(.060,.072,.030),vec3(.205,.218,.092),patch);
        moss=mix(moss,turf,station);
        vec3 cover=mix(moss,peat,heath);
        if(notch>.0){
            // Long bands of straw in the wind and dark turf on the lee side.
            // The seam also controls the height of the loose verge stones.
            vec2 sweep=vec2(.063*q.x,.36*q.y+.11*q.x+1.62*med.r);
            vec4 sedge=texture(field,sweep);
            float straw_tip=smoothstep(.33,.72,.47*sedge.g+.36*med.b+.17*fine.a);
            vec3 mat=mix(vec3(.036,.064,.024),vec3(.159,.153,.058),straw_tip);
            mat*=.71+.57*grain+.23*sedge.r;
            float wear=(1.-smoothstep(.26,.98,UV.x+.27*(sedge.g-.5)))*(.6+.4*worn);
            mat=mix(mat,soil*vec3(.63,.54,.41)*(.47+.91*grain),wear*.9);
            mat*=1.-.38*wear;
            cover=mix(cover,mat,notch);
            gr=max(gr,notch);
            float ribs=smoothstep(.35,1.23,-split+.46*(sedge.a-.5));
            gravel=max(gravel,notch*ribs*smoothstep(.36,.79,UV.y)*(.47+.42*chips));
            float u=q.y+1042.;
            float groove=abs(abs(q.x-.52*u-1.22*sin(.22*u)-1294.)-13.+.23*cuts);
            float channel=(1.-smoothstep(.24,1.89,groove))*(1.-smoothstep(11.,25.,abs(u)));
            cover*=1.-.46*channel;
            gravel=max(gravel,channel*(.18+.51*chips));
        }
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
        block=max(block,gr*(1.-.95*notch)*smoothstep(.63,.78,.54*fine.g+.31*med.b+.15*fine.a));
        // Jointed granite shows through the steep face across the water.
        // Debris comes to rest along the damp foot of the wall.
        float bowl=length((q-vec2(1612.,-884.))/vec2(73.,54.));
        float cliff_belt=1.-smoothstep(1.72,2.39,bowl);
        if(cliff_belt>.0 && UV.x<=8.){
            vec2 strike=vec2(.108*q.y-.074*q.x+.59*med.r,.039*pos.y+.013*q.x);
            vec3 joint=texture(field,strike).rgb;
            float ledges=smoothstep(.21,.76,.63*joint.b+.37*med.g);
            float face=smoothstep(.035,.21,1.-n.y+.11*(joint.g-.5));
            float beach=1.-smoothstep(1.06,1.36,bowl+.076*(fine.r-.5));
            float wall_side=smoothstep(16.,61.,dot(q-vec2(1612.,-884.),vec2(.86,-.4)));
            float split_face=smoothstep(.56,.88,.67*joint.r+.33*med.g);
            lee_wall=wall_side*cliff_belt*face*(1.-.72*ledges+.28*split_face);
            block=max(block,cliff_belt*max(face,beach)*(.6+.4*ledges));
            gravel=max(gravel,cliff_belt*beach*(.37+.51*ledges));
        }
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
        stone_fade*=(1.-pass_mask)*mix(.23,1.,smoothstep(3.,27.,dist));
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
    albedo*=mix(vec3(1.),vec3(.41,.51,.64),lee_wall);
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
    albedo*=mix(vec3(1.),vec3(.68,1.19,.83),max(-season_tint,0.)*(1.-tread)*(1.-block)*(1.-notch));
    albedo=mix(albedo,vec3(dot(albedo,vec3(.28,.58,.14)))*vec3(1.,.99,.78),station*.23*(1.-tread));
    // Granite beds cut across the fall line. Wind-scoured faces carry
    // streaks of snow between dark ribs instead of a solid white cover.
    if(!north_slope && UV.x<=8.){
        float flank=smoothstep(.05,.29,1.-n.y+.064*(med.g-.5))*smoothstep(1.4,5.,UV.x);
        float high=smoothstep(158.,222.,pos.y+38.*(broad.a-.5))*(1.-station);
        vec2 rake=vec2(pos.x-.48*pos.z+.33*pos.y,pos.y+.31*pos.z)+3.2*(med.ba-.5);
        vec4 bed=texture(field,rake*vec2(.008,.002)+.014*med.ba);
        // Blend perpendicular projections to avoid smearing strata on a steep wall.
        vec2 face_uv=pos.zy*vec2(.012,.009)+.06*bed.ba;
        float seam=mix(texture(broken_rock,face_uv).g,texture(broken_rock,pos.xy*.013+.08*bed.ab).g,
                        smoothstep(.1,.75,abs(n.z)));
        float chips=texture(range_color,pos.xz*.031+.05*bed.bg).g;
        float split=clamp(2.84*seam+3.85*chips+.38*bed.g,.08,.95);
        float debris=smoothstep(.37,.71,.38*bed.b+.24*med.b+.22*split+.16*bed.g+.26*(UV.y-.5));
        float ledges=smoothstep(.11,.36,1.-n.y+.22*(bed.g-.5));
        float exposed=high*flank*(.41+.59*max(ledges,debris));
        float value=.19+.38*bed.g+.87*split+.19*med.a;
        vec3 granite=mix(vec3(.046,.049,.058),vec3(.184,.179,.167),debris)*value;
        float autumn=1.-abs(season_tint);
        vec3 dry=vec3(.194,.097,.044)*(.31+.77*med.g+.59*fine.g);
        albedo=mix(albedo,dry,autumn*high*(1.-block)*(1.-tread)*(.17+.61*flank));
        albedo=mix(albedo,granite,exposed*(.32+.59*smoothstep(8.,59.,dist)));
        albedo*=mix(1.,.31+1.08*split,high*smoothstep(17.,67.,dist)*(.36+.54*flank));
        snow*=1.-exposed*(.32+.64*smoothstep(.22,.74,bed.b+.89*(split-.5)));
        // Wind leaves intermittent patches of worn stone on a snowy saddle.
        float scour=ridge_wear*(1.-smoothstep(.31,.71,med.b+.21*(fine.g-.5)));
        snow*=1.-scour*.67;
        albedo=mix(albedo,soil*vec3(.68,.59,.52)*(.71+.49*fine.g),ridge_wear*(1.-buried));
    }
    // Retain soil grain under the grass, with darker, cooler pockets under
    // the tree canopy and at the foot of the same stones that cast shadows.
    if(station>.0){
        vec2 uv=(pos.xz-station_bounds.xy)*station_bounds.zw;
        float margin=min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y));
        float local=station*smoothstep(0.,.085,margin);
        float shadow=textureLod(station_shade,uv,smoothstep(26.,95.,dist)*2.).r;
        float wear=clamp(tread+.15*med.g,0.,1.);
        vec3 mulch=mix(vec3(.054,.088,.031),vec3(.156,.176,.073),med.a);
        mulch=mix(mulch,vec3(.181,.131,.076),wear);
        mulch*=.33+1.13*grain+.35*fine.b;
        albedo=mix(albedo,mulch,local*(.54-.15*wear));
        float track=local*rubbed*(1.-smoothstep(11.,32.,dist));
        vec3 grit=texture(trail_color,pos.xz*.83+med.gb*.045).rgb;
        albedo=mix(albedo,grit*vec3(.84,.78,.58),track*(.29+.27*fine.b));
        albedo*=1.-local*shadow*.71;
        wet*=1.-local*.55*(1.-tread);
    }
    if(woodland>0.){
        vec3 moss=mix(vec3(.032,.057,.016),vec3(.14,.167,.052),med.a);
        vec3 duff=mix(vec3(.060,.034,.019),vec3(.225,.146,.059),fine.b);
        vec3 floor_tone=mix(moss,duff,smoothstep(.27,.78,med.g+.23*(fine.g-.5)+.11*season_tint));
        floor_tone*=.46+grain*.79+.22*fine.a;
        albedo=mix(albedo,floor_tone,woodland*(1.-tread)*(.81-.62*block)*(1.-haze));
        albedo=mix(albedo,soil*vec3(.92,.81,.68),tread*woodland*.56);
    }
    if(north_slope){
        // Granite courses cross the actual riding surface. Align their
        // joints with the broad corrugations cut into the collision grid.
        vec2 f=pos.xz-fork_tip;
        vec2 arm_left=vec2(dot(f,vec2(-.646,-.763)),dot(f,vec2(.763,-.646)));
        float start=smoothstep(.35,3.4,arm_left.x)*(1.-smoothstep(26.,48.,arm_left.x));
        start*=1.-smoothstep(2.4,8.,abs(arm_left.y)+1.55*(med.b-.5));
        vec2 outlay=pos.xz-slab_crest;
        float fan=1.-smoothstep(29.,47.,length(outlay*vec2(.86,.68))+7.*(med.r-.5));
        float bed=max(fan,start);
        if(bed>.004){
            vec2 g=vec2(dot(pos.xz,vec2(.59,.81)),dot(pos.xz,vec2(.81,-.59)));
            vec2 joints=g*vec2(.229,.114)+.29*med.gb+.043*fine.rg;
            joints.y+=.33*floor(joints.x);
            vec2 groove=abs(fract(joints+.5)-.5);
            float seam=min(groove.x,groove.y*2.3);
            vec3 raw=texture(broken_rock,g*.33+.008*med.rg).rgb;
            float value=dot(raw,vec3(.23,.67,.10));
            float fracture=1.-smoothstep(.001,.032,seam);
            float rim=smoothstep(.011,.026,seam)*(1.-smoothstep(.026,.065,seam));
            vec3 rock=mix(raw,vec3(value),.58)*vec3(1.24,1.21,1.18);
            float polish=1.-smoothstep(.35,3.8,UV.x+.36*(fine.r-.5));
            rock=(rock+vec3(.057,.063,.067))*(1.02+.53*med.a+.26*grain+.29*rim-.96*fracture+.12*polish);
            float exposure=bed*(.84+.16*smoothstep(.44,.78,UV.y));
            albedo=mix(albedo,rock,exposure);
            block=max(block,exposure);
            snow*=1.-exposure*(.38+.19*polish+.22*rim);
            relief=mix(relief,vec2(fine.a-.5,fine.g-.5)*.16+vec2(.11,-.09)*rim,exposure);
        }
        // Fir litter and moss begin on the shaded branch at the junction.
        float entry=smoothstep(.4,5.,f.x)*(1.-smoothstep(6.,16.,abs(f.y+.29*f.x)))*(1.-smoothstep(32.,53.,f.x));
        vec2 fir=pos.xz-fir_turn;
        float needles=max(entry,1.-smoothstep(52.,89.,length(fir*vec2(.81,1.))));
        if(needles>.01){
            float moss=smoothstep(.29,.77,med.r+.33*(fine.g-.5));
            vec3 litter=mix(vec3(.112,.060,.025),vec3(.043,.082,.018),moss);
            litter=mix(litter,vec3(.135,.086,.041),tread*.9)*(.46+.61*grain+.56*fine.a);
            albedo=mix(albedo,litter,needles*(.83-.28*block));
            wet=max(wet,needles*(.16+.14*med.g));
            snow*=1.-.67*needles;
        }
        // The grazed lip, road and field margins live on the actual height
        // mesh. The bend seen from the shoulder remains fixed during descent.
        vec2 lip=(pos.xz-shoulder)*vec2(.71,.93);
        float lawn=1.-smoothstep(9.,22.,length(lip)+3.2*(med.r-.5));
        vec3 mat=mix(vec3(.067,.101,.024),vec3(.224,.184,.061),smoothstep(.31,.75,med.b+.21*(fine.g-.5)));
        albedo=mix(albedo,mat*(.56+.94*grain),lawn*(.87-.58*tread));
        vec2 v=pos.xz-forest_exit;
        if(v.y<59.){
            float d=road_bend.x-pos.x;
            float arc=32.*smoothstep(0.,82.,d)-66.*smoothstep(82.,175.,d);
            float dz=abs(v.y-arc);
            float width=2.43+.48*(fine.g-.5);
            float roadbed=(1.-smoothstep(width-.25,width+.35,dz))*smoothstep(-246.,-217.,d)*(1.-smoothstep(151.,175.,d));
            float rut=smoothstep(.02,.33,abs(dz-.82));
            vec3 gravel_color=mix(vec3(.175,.163,.144),vec3(.31,.29,.25),fine.r);
            gravel_color*=.86+.26*rut+.47*(grain-.5);
            float track=abs(v.x+.035*v.y);
            float field_zone=max(abs(v.x+1.)*.67,abs(v.y+25.)*1.19);
            float plots=(1.-smoothstep(18.,25.,field_zone))*(1.-smoothstep(-10.,-4.,v.y));
            float seam=abs(fract((v.x+.21*v.y)*.066)-.5);
            float rows=.5+.5*cos(9.*(v.x+.21*v.y));
            vec3 crop=mix(vec3(.052,.079,.022),vec3(.184,.185,.049),.31*rows+.66*med.a);
            crop*=.7+.72*grain;
            albedo=mix(albedo,crop,plots*smoothstep(.01,.042,seam)*smoothstep(1.4,2.1,track));
            albedo=mix(albedo,gravel_color,roadbed);
            wet=max(wet,roadbed*weather_state.y*.48);
        }
    }
    // Small pockets beneath scree and ground cover. Fade before the
    // distant colour map takes over, and let snow bury the footprint.
    float near_ground=1.-smoothstep(55.,136.,dist);
    vec2 footprint_uv=(pos.xz-talus_bounds.xy)*talus_bounds.zw;
    vec2 deposits=texture(talus_shade,footprint_uv).rg;
    float contact=deposits.r*near_ground;
    vec3 stone_bump=vec3(0.);
    float rock_weight=0.;
    if(pass_mask>.001){
        // The plan and the two cliff projections share the same rock, roughness
        // and normal set as the fallen blocks. Blend tangent slopes in world space.
        vec3 weights=pow(abs(n),vec3(4.));
        weights/=dot(weights,vec3(1.));
        vec3 p=pos*.128;
        vec2 a=p.zy;
        vec2 b=p.xz;
        vec2 c=p.xy;
        vec2 mx=texture(granite_normal,a).rg*2.-1.;
        vec2 my=texture(granite_normal,b).rg*2.-1.;
        vec2 mz=texture(granite_normal,c).rg*2.-1.;
        stone_bump=weights.x*vec3(0.,-mx.y,mx.x)+weights.y*vec3(my.x,0.,-my.y)+weights.z*vec3(mz.x,-mz.y,0.);
        stone_bump-=n*dot(n,stone_bump);
        vec2 surface=weights.x*texture(granite_arm,a).rg+weights.y*texture(granite_arm,b).rg+weights.z*texture(granite_arm,c).rg;
        float weathering=weights.x*texture(broken_rock,a).g+weights.y*texture(broken_rock,b).g+weights.z*texture(broken_rock,c).g;
        vec2 bed=vec2(pos.x-.54*pos.z,pos.y+.17*pos.z+.24*pos.x);
        float mid=smoothstep(6.,33.,dist);
        vec4 seam=texture(field,bed*vec2(.057,.027)+.039*med.ba);
        float strata=texture(broken_rock,bed*.029+.016*seam.bg).g;
        float fleck=texture(broken_rock,st*.48+.009*fine.ag).r;
        float rubble_cover=smoothstep(.12,.72,deposits.g+.26*(fine.r-.5));
        float cut=smoothstep(.052,.34,1.-n.y+.17*(seam.r-.5)+.08*(fine.g-.5));
        float outcrop=smoothstep(.35,.81,UV.y+.35*(seam.g-.5)+.45*(fine.a-.5)+.29*(med.b-.5));
        // Windward ribs remain dark. Pale weathered blocks collect in
        // bands below the lip, exposing underlying brown turf in between.
        float facets=texture(broken_rock,bed*.084+.014*med.rb).r;
        // The projected strata collapse to lines where the slope runs
        // parallel to the projection. Fall back to the three rock planes.
        float upright=smoothstep(.13,.56,abs(dot(n,vec3(.54,-.30,1.))));
        float broken=weights.x*texture(broken_rock,a*.34).r+weights.y*texture(broken_rock,b*.34).r+weights.z*texture(broken_rock,c*.34).r;
        facets=mix(broken,facets,upright*.68);
        strata=mix(broken,strata,upright);
        fleck=mix(weathering,fleck,smoothstep(.43,.82,n.y));
        float joint=smoothstep(.032,.154,facets+.058*(seam.b-.5));
        float streak=smoothstep(.32,.66,.5*seam.r+.23*med.g+.28*fine.a+.28*(joint-.45));
        float stone_cover=max(rubble_cover,max(cut*(.58+.42*streak),outcrop));
        // Damp scree gathers in the runnels below the cirque walls.
        float basin=stone_belt && !north_slope ? 1.-smoothstep(91.,216.,length(pos.xz-vec2(1612.,-884.))) : 0.;
        float chute=basin*shelter*smoothstep(.18,.72,streak)*(1.-.64*cut);
        stone_cover=max(stone_cover,chute);
        if(north_slope)stone_cover*=1.-.54*woodland*(1.-cut);
        float dry=1.-abs(season_tint);
        // Sparse dark brush, rust-coloured heath and light fans of crushed granite.
        float leaves=smoothstep(.23,.76,.46*seam.a+.45*med.a+.28*fine.g-.29*shelter);
        vec3 turf=mix(vec3(.023,.018,.014),vec3(.144,.076,.035),leaves);
        turf=mix(turf,mix(vec3(.019,.035,.012),vec3(.093,.134,.036),leaves),max(-season_tint,0.));
        turf*=.38+.74*fine.b+.46*grain+.28*dry*seam.g;
        float value=clamp(.32+4.2*weathering+2.2*strata+1.45*fleck+.38*(seam.b-.5),.13,1.85);
        vec3 rock=mix(vec3(.077,.072,.068),vec3(.221,.209,.183),max(rubble_cover,.58*outcrop));
        rock=mix(rock,vec3(.058,.057,.063),cut*(1.-.66*rubble_cover)*(.5+.42*med.b));
        rock*=value*mix(.38,1.,surface.r)*(.56+.64*joint+.51*streak);
        float scree=stone_cover*(1.-.49*cut)*smoothstep(.41,.77,streak+.35*(fine.g-.5));
        rock+=vec3(.13,.12,.11)*scree*(.19+joint+fleck);
        rock*=mix(vec3(1.),vec3(.66,.72,.81),chute);
        vec3 land=mix(turf,rock,stone_cover);
        land=mix(land,soil*vec3(.57,.48,.41)*(.48+.61*fine.g),tread*.74);
        float interior=pass_mask*(1.-smoothstep(255.,471.,dist));
        float detail=mix(.28,.95,mid);
        float rock_grain=smoothstep(.016,.13,weathering+.025*(fine.b-.5));
        land*=.64+.29*rock_grain+.42*grain+.26*(joint-.5);
        vec3 grit=texture(trail_color,pos.xz*.73+.006*med.ba).rgb;
        vec3 near_bed=mix(vec3(.026,.024,.021),vec3(.197,.174,.137),rock_grain);
        near_bed*=.37+.77*grain+.27*surface.r;
        near_bed=mix(near_bed,grit*vec3(.98,.89,.83),.29+.41*trace);
        // Soil collects in weathered joints and in the shallow tread.
        float silt=max(.73*tread,(1.-joint)*(.38+.53*shelter));
        land=mix(land,near_bed,stone_cover*(1.-mid)*(.14+.74*silt));
        albedo=mix(albedo,land,interior*max(detail,mix(.66,.91,mid)*stone_cover));
        albedo*=1.-interior*(.36*shelter+.13*(1.-leaves));
        rock_weight=interior*stone_cover;
        arm=mix(arm,surface,rock_weight);
        // Wind clears ribs first. Broken shadowed channels retain fine pockets of snow.
        float pack=.31*shelter+.34*deposits.g+.73*(fine.b-.5)+.71*(seam.g-.5)+1.65*(weathering-.06);
        float bare=smoothstep(.41,.95,cut+.43*outcrop-pack+.13);
        float mantle=smoothstep(.04,.44,drift)*smoothstep(.32,.83,n.y);
        float pocket=smoothstep(.29,.66,.2*pack+.29*joint+.22*rock_grain+.28*fine.r+.24*streak);
        float wind=clamp(.63*stone_cover+.44*cut+.25*bare,.0,1.);
        float crust=mantle*mix(1.,pocket,wind)*(.98-.32*bare);
        snow=mix(snow,crust*(1.-.48*tread),interior);
        // The world already applies distance fog. Avoid a second uniform blue
        // veil on these slopes, keeping the simulated passing cloud banks.
        haze*=1.-.85*interior;
    }
    if(notch>.0){
        vec3 moss=vec3(.032,.052,.013)*(.79+grain)*(1.-.25*weather_state.y);
        albedo=mix(albedo,moss,notch*contact*(1.-smoothstep(.25,.71,block))*smoothstep(1.87,3.4,UV.x)*.86);
    }
    float summer_grass=max(-season_tint,0.)*(1.-block)*(1.-tread)*(1.-station);
    vec3 sod_tint=mix(vec3(.58,.72,.85),vec3(.93,1.,.82),smoothstep(.26,.76,med.a+.22*(fine.b-.5)));
    albedo*=mix(vec3(1.),sod_tint,summer_grass);
    // The exposed crest carries a continuous short sward. The survey's
    // granite channel widens into long stone runs below the wind gap.
    if(!stone_belt && !north_slope){
        vec2 offset=pos.xz-vec2(424.26,-709.46);
        float axis=dot(offset,vec2(-.57,-.82));
        float drop=dot(offset,vec2(-.82,.57));
        float west=1.-smoothstep(94.,154.,abs(axis-.36*drop));
        west*=smoothstep(-34.,-9.,drop)*(1.-smoothstep(148.,200.,drop));
        if(west>.001){
            float warm=max(-season_tint,0.);
            float cut=smoothstep(.21,.51,1.-n.y+.12*(med.b-.5));
            float sand=smoothstep(.35,.73,UV.y+.19*(fine.g-.5)+.22*(med.b-.5));
            float tongue=sand*smoothstep(.43,1.91,UV.x);
            float leaf=clamp(.34*grain+.52*med.b+.32*fine.g+.18*broad.a-.19,.0,1.);
            vec3 hay=mix(vec3(.063,.029,.012),vec3(.196,.105,.033),leaf);
            // The short, pale sward ends in darker islands of dwarf scrub.
            float tuft=smoothstep(.33,.67,.49*med.b+.29*fine.a+.22*grain-.16*shelter);
            vec3 herb=mix(vec3(.036,.071,.02),vec3(.177,.256,.056),tuft)*(.74+.56*leaf);
            vec3 meadow=mix(hay,herb,warm);
            float fir=1.-smoothstep(168.,196.,pos.y+21.*(broad.a-.5)+16.*(med.r-.5));
            meadow=mix(meadow,vec3(.015,.048,.021)*(.41+grain+leaf),fir);
            vec3 flags=mix(vec3(.095,.099,.115),vec3(.35,.34,.345),smoothstep(.24,.78,leaf+.51*(fine.r-.5)));
            // Anchor slope texture to two oblique projections. The two opposed
            // faces of the gully must retain similar apparent grain size.
            vec2 rake=vec2(.78*pos.x-.62*pos.z,pos.y+.17*pos.x+.26*pos.z);
            vec2 dip=vec2(.62*pos.x+.78*pos.z,pos.y-.38*pos.x+.31*pos.z);
            float field_noise=texture(field,rake*.138).a*.53+texture(field,dip*.192).g*.47;
            flags*=clamp(.91+1.42*(field_noise-.5)+1.25*(fine.a-.5),.28,1.61);
            vec3 cover=mix(meadow,flags,tongue);
            cover*=clamp(.69+.68*grain+.51*(fine.r-.5)+.44*(med.a-.5),.4,1.62);
            float band=smoothstep(.12,.91,texture(field,dip*.026).r+.41*(med.a-.5));
            float joint=texture(broken_rock,rake*.083+med.ag*.09).g;
            float chip=texture(broken_rock,dip*.13+fine.rb*.026).g;
            float crust=smoothstep(.027,.169,joint+.53*chip+.16*(field_noise-.5));
            // Grey, fluted bedrock feeds lighter, fine-grained debris. Orient
            // the breaks across the dip rather than painting vertical stripes.
            vec2 joint_uv=vec2(dot(pos,vec3(.38,-.24,.93)),pos.y+.34*pos.x-.16*pos.z);
            vec4 strut=texture(field,joint_uv*vec2(.075,.021)+.026*med.ab);
            float split=smoothstep(.25,.74,.64*strut.b+.36*strut.a+.19*(field_noise-.5));
            float backwall=smoothstep(3.,7.,UV.x);
            float high=smoothstep(194.,243.,pos.y+11.*(med.a-.5));
            float bluff=backwall*smoothstep(.39,.64,1.-n.y+.2*(split-.5)+.15*(band-.5)+.12*high);
            bluff*=1.-.7*tongue*(1.-high);
            float crevice=smoothstep(.42,.89,.67*strut.g+.33*med.r+.36*(joint-.1));
            vec3 slab=mix(vec3(.026,.028,.036),vec3(.201,.204,.209),split);
            slab*=mix(.36,1.27,crust)*(.48+crevice+.52*field_noise);
            cover=mix(cover,slab,bluff);
            cover*=1.+.29*backwall*tongue*(1.-bluff);
            cover*=mix(.64,1.29,crust)*mix(.78,1.16,band);
            cover*=1.-.26*backwall*shelter*(1.-.81*tongue);
            rock_weight=max(rock_weight,west*bluff);
            cover*=mix(vec3(1.),vec3(.76,.84,.89),fir);
            // Compress the tracked earth between ragged, root-bound edges.
            float verge=UV.x+.34*(fine.b-.5)+.21*(med.b-.5)+.24*(grain-.5);
            float worn=1.-smoothstep(.26,.66,verge);
            worn=max(worn,.68*(1.-smoothstep(.3,.76,UV.x)));
            worn*=.62+.38*smoothstep(.17,.54,grain+.42*(fine.g-.5));
            vec3 grit=texture(trail_color,road.yx*1.96+.023*fine.rg).rgb;
            vec3 grit_soil=mix(soil,grit,.34+.38*smoothstep(.19,.68,verge));
            grit_soil*=vec3(1.04,1.02,.95)*(.66+.73*grain+.15*crust);
            cover=mix(cover,grit_soil,worn);
            float edge=1.-smoothstep(.02,.17,abs(verge-.52));
            cover*=1.-.29*edge;
            albedo=mix(albedo,cover,west*mix(.65,.93,smoothstep(6.,42.,dist)));
            albedo*=1.-west*(.12*cut+.11*shelter);
            // Darken the compressed print, leaving the drift intact in
            // sheltered hollows. Snow depth still comes from Snowpack.
            snow*=1.-west*(.18*worn+.14*bluff*(1.-shelter));
            albedo*=mix(vec3(1.),vec3(.66,.79,.94),west*max(0.,season_tint));
        }
    }
    // Continuous alpine turf under the blades. The broad western shoulder
    // carries broken streaks of frost-shattered granite, while the eastern
    // ribs above the tarn alternate light faces with darker gullies.
    float shoulder_zone=smoothstep(193.,225.,pos.y)*(1.-smoothstep(170.,341.,dist));
    if(shoulder_zone>.001 && UV.x<=8.){
        vec2 along=vec2(.86*pos.x-.51*pos.z,.51*pos.x+.86*pos.z);
        vec4 mats=texture(field,along*vec2(.014,.035)+.027*fine.gb);
        float rib=clamp(.41*med.g+.28*mats.g+.31*fine.b+.25*(mats.r-.5),.0,1.);
        float high_meadow=1.-smoothstep(.62,1.,length((pos.xz-vec2(476.,-586.))/vec2(81.,99.)));
        float rig=1.-smoothstep(18.,62.,distance(pos.xz,vec2(687.,-905.)));
        float scarp=1.-smoothstep(75.,147.,distance(pos.xz,vec2(1612.,-884.)));
        float dry_grass=max(1.-abs(season_tint),0.);
        vec3 greens=mix(vec3(.018,.036,.009),vec3(.148,.19,.047),smoothstep(.19,.8,rib));
        greens=mix(greens,vec3(.114,.061,.027)*(.22+1.66*rib),dry_grass);
        float sward=max(max(high_meadow,rig),max(heath,.43*scarp));
        float turf_cover=sward*(1.-tread)*smoothstep(.52,.9,n.y)*(1.-.89*contact);
        albedo=mix(albedo,greens,turf_cover*.58*shoulder_zone);
        float slope_break=smoothstep(.13,.48,1.-n.y+.23*(mats.g-.5));
        float cuts=smoothstep(.19,.66,rib+.28*(mats.a-.5));
        vec3 outcrop=mix(vec3(.032,.037,.041),vec3(.216,.208,.183),cuts);
        float rim=shoulder_zone*scarp*(1.-tread)*slope_break;
        albedo=mix(albedo,outcrop,rim*.63);
        float chips=smoothstep(.47,.72,mats.g*.45+fine.a*.33+med.r*.22+.08*UV.y);
        float speckle=smoothstep(.58,.83,mats.r+.15*(mats.b-.5));
        albedo=mix(albedo,vec3(.29,.287,.27),speckle*chips*max(high_meadow,rig)*shoulder_zone*.65*smoothstep(4.,26.,dist));
        albedo*=1.+shoulder_zone*(.34*(mats.g-.5)+.43*(mats.r-.5));
    }
    // Below the grass crest, fir stands climb sheltered gullies in groups.
    // The same granite ribs appear through the pass from both chapters.
    if(!stone_belt && !north_slope && dist>28.){
        float spur=smoothstep(520.,592.,pos.x)*smoothstep(-634.,-549.,pos.z);
        float slope_zone=max(spur,1.-smoothstep(170.,219.,pos.y))*smoothstep(28.,82.,dist);
        if(slope_zone>.001){
            vec2 rake=vec2(.81*pos.x+.47*pos.z-.19*pos.y,pos.y+.32*pos.z-.28*pos.x);
            vec4 grain_bed=texture(field,rake*vec2(.046,.014)+.017*med.gb);
            vec3 quartz=texture(broken_rock,rake*.055+.07*med.ra).rgb;
            float edge=smoothstep(.028,.184,quartz.g+.073*(grain_bed.b-.5));
            float scree=smoothstep(.57,.79,.45*grain_bed.r+.26*med.g+.29*broad.b+.31*(edge-.5));
            float ledge=smoothstep(.13,.47,1.-n.y+.21*(grain_bed.a-.5)+.18*(med.g-.5));
            float rock=max(ledge,scree*(.6+.4*ledge));
            vec4 crowns=texture(field,(pos.xz+vec2(.18,-.06)*pos.y)*.083+med.ba*.017);
            float c=smoothstep(.19,.8,.48*crowns.b+.30*crowns.a+.22*med.g+.27*(fine.a-.5));
            float needles=1.-smoothstep(154.,208.,pos.y+44.*(med.a-.5)+33.*(broad.g-.5)+12.*(c-.5));
            vec3 fir=mix(vec3(.011,.029,.018),vec3(.084,.139,.051),c);
            fir=mix(fir,fir*vec3(1.81,.96,.86),smoothstep(-1.,.16,season_tint)*smoothstep(.24,.69,broad.a));
            vec3 mats=mix(vec3(.072,.054,.029),vec3(.125,.161,.043),max(-season_tint,0.));
            vec3 heath=mix(mats*(.37+.94*c),fir,needles);
            vec3 slab=mix(vec3(.033,.034,.04),vec3(.229,.216,.19),edge);
            slab*=.56+.68*grain_bed.r+.42*med.g+.28*(fine.r-.5);
            vec3 flank=mix(heath,slab,rock)*(.67+.53*broad.a+.33*(med.b-.5));
            albedo=mix(albedo,flank,slope_zone*(.74+.19*spur));
            albedo*=1.-.28*slope_zone*(1.-edge)*ledge;
        }
    }
    // Fade from the metre-scale survey to sedge roots and mineral grit.
    float foot_zone=(1.-smoothstep(7.,28.,dist))*smoothstep(165.,218.,pos.y);
    float bare_rock=max(rock_weight,block*(1.-.82*tread));
    float earth=max(gravel,block)*near_ground*(1.-station)*(1.-.78*bare_rock);
    if(foot_zone>.0 && UV.x<=8.){
        mat2 turn=mat2(vec2(.8,.6),vec2(-.6,.8));
        vec2 close_uv=turn*(pos.xz+pos.y*vec2(.18,-.09))*.82+.04*fine.ra;
        vec3 crumbs=texture(trail_color,close_uv).rgb;
        vec3 mat_grass=texture(alpine_color,close_uv*.83).rgb;
        vec2 chips=texture(trail_norm,close_uv).rg*2.-1.;
        vec2 roots=texture(alpine_norm,close_uv*.83).rg*2.-1.;
        float worn=smoothstep(.21,.8,tread+.36*trace+.31*(fine.a-.5)+.26*contact);
        float grit=max(worn,.74*bare_rock);
        vec3 fine_bed=mix(mat_grass,crumbs,grit);
        float light=dot(fine_bed,vec3(.26,.59,.15));
        float speck=clamp(sqrt(max(light,.001)*9.4),.47,1.59);
        vec3 worn_soil=crumbs*vec3(.66,.62,.54)*(.48+.58*med.g);
        vec3 cover=mix(albedo,worn_soil,.39*worn);
        cover*=mix(1.,speck,.87-.39*grit);
        // Fine buff thatch between the standing shoots, matted across
        // the tread. Use the source texture's high-frequency red channel.
        vec2 comb=turn*pos.xz;
        vec2 weave=vec2(comb.x+.36*fine.b,comb.y+.086*fine.g+.021*mat_grass.g);
        vec4 litter=texture(field,weave*vec2(.035,.31));
        vec4 peat=texture(field,(pos.zx+.061*fine.ba)*vec2(.121,.049));
        float moss=clamp(1.-grit-.31*contact,0.,1.)*smoothstep(.68,.91,n.y);
        float light_tip=smoothstep(.58,.82,litter.r+.41*(peat.g-.5));
        float weave_shadow=clamp(.38+.54*peat.r+.47*litter.r+.22*(litter.g-.5),.34,1.41);
        cover*=mix(1.,weave_shadow,moss);
        vec3 blade=mix(vec3(.13,.085,.029),vec3(.19,.20,.054),max(-season_tint,0.));
        cover=mix(cover,blade*(.41+.79*light),.55*light_tip*moss);
        cover*=mix(1.,.70+.63*peat.g,worn);
        vec2 micro=mix(roots,chips,grit)+moss*.43*(vec2(litter.r,peat.g)-.5);
        vec3 flakes=texture(broken_rock,close_uv*.57).rgb;
        float fine_rock=smoothstep(.42,.9,bare_rock)*smoothstep(.42,.89,n.y);
        vec3 dust=mix(.56*crumbs,flakes*vec3(1.12,1.11,1.15),.59);
        cover=mix(cover,dust,.59*fine_rock*(1.-.61*worn));
        albedo=mix(albedo,cover,foot_zone);
        relief=relief*(1.-foot_zone*.48)+transpose(turn)*micro*foot_zone*.93;
        stone_bump+=foot_zone*.64*vec3(chips.x*.8+chips.y*.6,0.,chips.x*.6-chips.y*.8);
        stone_bump-=n*dot(n,stone_bump);
        arm.g=mix(arm.g,.83,foot_zone*.51);
    }
    // Continue the pale return of the summit spur into the rubble below
    // the terrace, where the steep triangles can otherwise read as soil.
    float toe=0.;
    float apron_dist=distance(pos.xz,vec2(1954.,-1007.));
    if(stone_belt && apron_dist<33.){
        toe=(1.-smoothstep(15.,33.,apron_dist))*(1.-smoothstep(.72,.96,n.y));
        vec2 dip=vec2(.47*pos.z-.88*pos.x,pos.y-.28*pos.z);
        float shard=texture(broken_rock,dip*.218+med.rg*.031).g;
        float plane=smoothstep(.011,.13,shard+.032*(fine.b-.5));
        vec3 bed=mix(vec3(.061,.059,.056),vec3(.213,.215,.211),plane);
        albedo=mix(albedo,bed*(.68+.64*med.a),.94*toe);
        ao=mix(ao,.84,toe*.65);
    }
    // Keep the colour and broken borders of the sedge beds beyond the
    // last blades. Sample the same windward patches as the clump roots.
    if(sedge_enabled && pos.y>182. && UV.x<=8. && dist<290.){
        float cover=smoothstep(182.,214.,pos.y)*smoothstep(.66,.91,n.y);
        cover*=smoothstep(.36,1.18,UV.x)*(1.-smoothstep(.34,.72,UV.y))*(1.-bare_rock);
        cover*=smoothstep(3.,15.,dist)*(1.-smoothstep(162.,290.,dist));
        cover*=smoothstep(9.,16.,apron_dist)*(1.-smoothstep(.02,.28,drift));
        vec4 sod=texture(field,pos.xz*vec2(.032,.058));
        vec4 seed=texture(field,pos.xz*.204);
        float gold=smoothstep(.27,.76,sod.g+.26*(seed.r-.5));
        float tuft=smoothstep(.27,.69,.54*sod.b+.29*seed.g+.17*fine.a);
        vec3 leaf=mix(vec3(.042,.081,.015),vec3(.213,.237,.062),gold);
        leaf=mix(leaf,leaf*vec3(1.34,.71,.62),smoothstep(-1.,0.,season_tint));
        leaf*=.57+.73*tuft+.48*(seed.a-.5);
        albedo=mix(albedo,leaf,cover*(.24+.37*tuft));
    }
    albedo*=1.-contact*(.69-.36*toe);
    albedo=mix(albedo,vec3(dot(albedo,vec3(.3,.57,.13)))*vec3(.85,.79,.70),.74*earth);
    vec3 powder=mix(vec3(.43,.56,.71),vec3(.84,.89,.93),med.a*.61+fine.b*.27+broad.g*.12);
    powder*=.91+.14*grain+.048*fine.a;
    if(season_tint>0.){
        // Dormant turf shows through between drifts, even after the snow thaws.
        float turf=(1.-.74*block)*(1.-.82*tread)*(1.-haze);
        vec3 dry=dot(albedo,vec3(.29,.58,.13))*vec3(1.06,.94,.78);
        albedo=mix(albedo,dry,.91*turf);
        // Keep grain and slope breaks visible on sunlit, deep snow.
        powder*=1.-.34*smoothstep(.18,.72,snow)*smoothstep(.18,.64,dot(n,sun_dir))*(1.-.7*weather_state.x);
        float rime=smoothstep(.01,.22,snow_load)*smoothstep(.43,.81,n.y);
        albedo=mix(albedo,powder,rime*(.16+.42*med.a)*turf);
    }
    albedo=mix(albedo,powder,snow);
    ALBEDO=albedo*mix(ao,1.,smoothstep(34.,53.,dist))*shade*(1.-mist)*(1.-wet*(.42+.19*pool));
    EMISSION=vec3(.047,.095,.176)*haze+vec3(.51,.57,.66)*mist+.058*ALBEDO*toe;
    ROUGHNESS=mix(mix(mix(.55,.96,arm.g),.39-.24*pool,wet),.91,snow);
    SPECULAR=mix(mix(mix(.22,.13,rock_weight),.57,wet),.14,snow);
    vec3 bump=vec3(relief.x,0.,-relief.y);
    bump=mix(bump,vec3(fine.g-.5,0.,med.a-.5)*.082+bump*.11,snow);
    vec3 facets=vec3(med.b-.5,0.,med.g-.5)*(.10+.59*cliff);
    vec3 grain_normal=mix(bump*(.91-.70*pool*wet),facets,mix_far);
    grain_normal=mix(grain_normal,stone_bump*.72,rock_weight*(1.-.89*snow));
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+grain_normal),0.)).xyz);
    // Only the traverse grid encodes a shoreline above the 0..8 trail range.
    if(UV.x>8.){
        float depth=smoothstep(11.8,16.,UV.x);
        vec2 a=texture(field,pos.xz*vec2(.037,.119)+vec2(.024,.008)*weather_state.w).rg-.5;
        vec2 b=texture(field,pos.zx*vec2(.36,.19)-vec2(.046,.079)*weather_state.w).gb-.5;
        vec2 ripple=(a+.36*b)*(.072+.055*weather_state.z);
        float edge=UV.x+.82*b.x+.51*a.y;
        float water=smoothstep(11.59,12.36,edge);
        ALBEDO*=1.-.41*smoothstep(8.,11.95,edge)*(1.-snow);
        vec3 view=normalize(CAMERA_POSITION_WORLD-pos);
        float grazing=pow(1.-clamp(view.y,0.,1.),3.);
        vec3 bed=mix(vec3(.032,.066,.047),vec3(.098,.135,.099),fine.b*.58+med.r*.42);
        vec3 basin=mix(vec3(.003,.017,.022),vec3(.007,.051,.054),med.a*.55+broad.b*.45);
        // A dark wet skirt follows the actual water mask. Shallow patches
        // keep the bank visible under ripples before the bottom drops away.
        float shoal=clamp(depth+.36*(med.g-.5)+.21*a.x,0.,1.);
        vec3 lake=mix(bed,basin,smoothstep(.06,.86,shoal));
        lake*=.72+.38*med.a+.17*b.y;
        ALBEDO*=mix(vec3(1.),vec3(.54,.61,.66),smoothstep(8.3,11.7,edge)*(1.-snow));
        lake=mix(lake,vec3(.103,.176,.195),grazing*.55);
        // Intersect the reflected sightline with the bowl in plan view.
        // Its eastern lip stands above the outlet, shading more of the water.
        vec2 center=vec2(1612.,-884.);
        vec2 radii=vec2(73.,54.);
        vec2 ray=-view.xz+ripple*.73;
        vec2 offset=(pos.xz-center)/radii;
        vec2 step_uv=ray/radii;
        float c=dot(offset,step_uv);
        float r2=max(.000001,dot(step_uv,step_uv));
        float t=(sqrt(max(0.,c*c+(1.16-dot(offset,offset))*r2))-c)/r2;
        vec2 hit=pos.xz+ray*t;
        float rise=t*max(.004,view.y+1.4*ripple.y);
        float height=smoothstep(9.,53.,dot(hit-center,vec2(.86,-.4)));
        vec3 wall=texture(field,.036*hit+vec2(.007*rise,0.)).rgb;
        float top=4.+height*(26.+14.*(wall.g-.5))+4.*wall.b;
        vec2 shore=(hit-center)/radii;
        float theta=atan(shore.y,shore.x);
        float arc=smoothstep(-1.64,-1.22,theta)*(1.-smoothstep(.18,.68,theta));
        float ribs=1.-smoothstep(.036,.29,abs(theta+.81));
        ribs+=.87*(1.-smoothstep(.025,.22,abs(theta+.18)));
        top=mix(top,28.+17.*ribs+8.*(wall.g-.5),arc);
        // The low northern lip and the high eastern wall occlude different
        // parts of the moving cloud deck reflected across the basin.
        top=max(top,smoothstep(26.,56.,center.y-hit.y)*(16.+13.*wall.g));
        float reflected=(1.-smoothstep(top-2.,top+2.,rise))*smoothstep(.01,.34,shoal);
        vec2 mirror=pos.xz+(ray+ripple*.59)*(CLOUD_Y-pos.y)/max(.17,view.y+ripple.y);
        float cloud=smoothstep(.446,.606,coverage(mirror-vec2(weather_state.w,0.))+.21*(weather_state.x-.33));
        float glint=cloud*(.21+.44*grazing)*(.31+.69*shoal)*(1.-.67*weather_state.y);
        lake=mix(lake,vec3(.185,.253,.282),glint);
        vec3 reflection=mix(vec3(.004,.014,.017),vec3(.031,.052,.053),wall.b*.61+wall.r*.39);
        lake=mix(lake,reflection*(.86+.36*b.x+.23*wall.g),reflected*(.68+.26*grazing));
        ALBEDO=mix(ALBEDO,lake*shade*(1.-mist),water);
        NORMAL=normalize(mix(NORMAL,(VIEW_MATRIX*vec4(normalize(vec3(ripple.x,1.,ripple.y)),0.)).xyz,water));
        ROUGHNESS=mix(ROUGHNESS,.36+.12*weather_state.y,water);
        SPECULAR=mix(SPECULAR,.095*(1.-reflected),water);
    }
    // March a short horizontal bank in the valley, clipped by the surveyed slopes.
    if(pos.y < 174. && (!north_slope || CAMERA_POSITION_WORLD.y>182.)) {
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
            // The depth pass already veils the trees and their ground.
            // Avoid a second opaque layer underneath the fir crowns.
            if(!stone_belt && !north_slope)rho*=mix(.085,1.,smoothstep(421.,512.,pos.x));
            if(north_slope)rho*=smoothstep(182.,216.,CAMERA_POSITION_WORLD.y)*smoothstep(48.,148.,dist);
            rho*=smoothstep(0.,.14,1.-t)*mix(.28,.47,weather_state.x)*smoothstep(.045,.245,-ray.y/length(ray));
            cloud+=trans*rho*mix(vec3(.83,.87,.93),vec3(.26,.36,.51),float(i)/11.);
            trans*=1.-rho;
        }
        ALBEDO*=trans;
        EMISSION=EMISSION*trans+cloud;
    }
    ALBEDO=highland_rgb(ALBEDO);
    EMISSION=display_rgb(EMISSION);

}
