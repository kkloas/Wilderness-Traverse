shader_type spatial;
render_mode cull_disabled,specular_disabled,world_vertex_coords;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform float season_tint=0.;
uniform float sedge_range=0.;
#include "res://ch03/env/snow.gdshaderinc"
#include "res://ch03/env/weather.gdshaderinc"
uniform sampler2D station_shade : hint_default_black,repeat_disable,filter_linear_mipmap;
uniform vec4 station_bounds=vec4(0.);
varying vec3 cover_normal;
varying vec3 col;
varying float blade_side;
varying flat vec3 face_tint;
varying vec3 wp;
void vertex(){
    wp=VERTEX;
    vec3 base=MODEL_MATRIX[3].xyz;
    float dist=distance(base,CAMERA_POSITION_WORLD);
    float blade=UV.y;
    float seed=step(1.5,abs(UV.x));
    float flex=abs(UV.x)-seed;
    vec4 wave=textureLod(field,(base.xz-vec2(weather_state.w,0.))*vec2(.009,.005),0.);
    float gust=smoothstep(.21,.83,wave.a*.70+wave.b*.30);
    float exposure_mul=clamp(INSTANCE_CUSTOM.b,0.12,1.85);
    float ripple=sin(base.x*1.9+base.z*2.7+flex*3.1-TIME*3.5);
    float wind=weather_state.z*exposure_mul*(.23+.77*gust+.11*ripple);
    float bend=blade*(.30+.70*blade)*(.79+.34*flex);
    float arc=min(.78,.09+.51*wind);
    float height=max(.0,wp.y-base.y);
    vec2 away=base.xz-CAMERA_POSITION_WORLD.xz;
    float brush=1.-smoothstep(.18,.75,length(away));
    VERTEX+=height*bend*brush*vec3(away.x,-.49,away.y);
    VERTEX+=height*bend*vec3(arc,-.48*arc*arc,arc*(.16*ripple+.39*(wave.b-.5)));
    float snow=local_snow(base.xz);
    float pressed=smoothstep(.24,.94,snow+.24*(INSTANCE_CUSTOM.g-.5));
    float winter=max(season_tint,0.);
    VERTEX.y-=height*(pressed*.89+winter*.31*(1.-pressed));
    bool shrub=INSTANCE_CUSTOM.a<.5;
    if(sedge_range>0. && !shrub){
        // Keep the tip fixed. UV2 is the edge offset in blade space.
        float end=sedge_range*(.81+.19*fract(INSTANCE_CUSTOM.g*7.37));
        if(dist>=end){
            VERTEX=base;
        }else if(dist>26.){
            vec3 edge=mat3(MODEL_MATRIX)*vec3(UV2.x,0.,UV2.y);
            VERTEX-=edge*smoothstep(26.,end,dist);
        }
    }else{
        VERTEX=mix(VERTEX,base,shrub?smoothstep(38.,59.,dist):smoothstep(27.,44.,dist));
    }
    float gold=smoothstep(.30,.90,INSTANCE_CUSTOM.g+.21*(flex-.5)+.16*min(season_tint,0.));
    vec3 body=mix(vec3(.085,.142,.026),vec3(.412,.269,.055),gold);
    vec3 tips=mix(vec3(.31,.362,.097),vec3(.78,.528,.166),gold);
    col=mix(vec3(.029,.033,.01),body,smoothstep(.08,.72,blade));
    col=mix(col,tips,smoothstep(.48,1.,blade));
    col=mix(col,vec3(.86,.605,.23),seed*smoothstep(.67,1.,blade));
    float heath=(1.-smoothstep(66.,147.,abs(base.x-1606.)))*(1.-smoothstep(30.,71.,abs(base.z+1035.)));
    col*=mix(vec3(1.),vec3(1.14,.55,.49),heath*(.65+.29*season_tint));
    cover_normal=vec3(.05,1.,0.);
    float summer=clamp(-season_tint,0.,1.);
    col*=mix(vec3(1.),vec3(.68,.88,.81),summer);
    vec2 uv=(base.xz-station_bounds.xy)*station_bounds.zw;
    float border=min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y));
    float shade=1.;
    if(border>0.){
        float local=smoothstep(.0,.085,border);
        float shadow=textureLod(station_shade,uv,0.).r;
        vec3 radial=wp-base;
        vec3 stalk=normalize(vec3(radial.x,.36,radial.z));
        cover_normal=mix(cover_normal,stalk,local*.81);
        vec3 green=mix(vec3(.023,.045,.012),vec3(.182,.246,.076),blade);
        green*=.64+.64*wave.g+.24*flex;
        col=mix(col,green,local*(.3+.59*summer));
        shade=1.-shadow*(shrub?.28:.62)*local;
    }
    if(shrub){
        cover_normal=normalize(NORMAL+vec3(0.,.54,0.));
        if(winter>0. && UV2.y<0.)VERTEX=base;
        vec3 leaf=vec3(UV.x,UV2.x,abs(UV2.y));
        bool flower=leaf.r>.19;
        vec3 fall=flower?vec3(.08,.069,.025):leaf*vec3(1.85,.68,.64);
        col=mix(fall,leaf,summer)*(flower?1.23:1.39);
        col*=mix(vec3(.72,.87,.95),vec3(1.16,1.04,.79),wave.g);
    }
    // Wind-combed sedge varies by patch, with low dark crowns in the
    // gaps. Keep the paths open and let winter press the same stems down.
    float saddle=1.-smoothstep(.53,1.,length((base.xz-vec2(424.,-710.))/vec2(101.,128.)));
    if(saddle>0. && !shrub){
        float cluster=textureLod(field,base.xz*.046,0.).b;
        float mat=smoothstep(.29,.67,cluster+.13*(flex-.5));
        float short_grass=saddle*(1.-mat);
        VERTEX.y-=short_grass*.36*max(0.,VERTEX.y-base.y);
        vec3 radial=normalize(vec3(wp.x-base.x,.41,wp.z-base.z));
        cover_normal=mix(cover_normal,radial,.74*saddle);
        col*=mix(vec3(1.),mix(vec3(.52,.69,.44),vec3(1.18,1.09,.83),mat),saddle*summer);
        col*=1.-saddle*.22*(1.-blade);
    }
    if(winter>0.){
        float value=dot(col,vec3(.29,.58,.13));
        vec3 dry=value*(shrub?vec3(1.08,.91,.71):vec3(1.12,.91,.64));
        float frost=smoothstep(.02,.38,snow)*(.21+.62*blade);
        col=mix(dry,vec3(.5,.56,.61),frost);
    }
    col*=shade;
    col=mix(col,vec3(.57,.61,.68),min(.93,snow)*(.84-.24*blade));
    col*=INSTANCE_CUSTOM.r*(.72+.42*flex)*(.91+.26*gust);
    blade_side=step(0.,UV.x);
    face_tint=col;
    NORMAL=vec3(0.,1.,0.);
}
#include "res://mobile/Display.gdshaderinc"
void fragment(){
    // MSAA may shade a thin blade outside its covered edge. Bound the
    // cross-blade gradient and average both sides below pixel resolution.
    float resolved=1.-smoothstep(.42,1.,fwidth(blade_side));
    float side=mix(.5,clamp(blade_side,0.,1.),resolved);
    // An edge-on tip can also extrapolate the root-to-tip gradient.
    // Fall back to its own vertex colour only for unresolved triangles.
    float sliver=smoothstep(.25,.58,fwidth(col.g));
    vec3 tint=mix(col,face_tint,sliver)*mix(.73,1.07,side);
    float mist=ribbon_fog(wp,CAMERA_POSITION_WORLD);
    ALBEDO=tint*cloud_shade(wp)*(1.-.39*weather_state.y)*(1.-mist);
    NORMAL=normalize((VIEW_MATRIX*vec4(cover_normal,0.)).xyz);
    ALBEDO=highland_rgb(ALBEDO);
    EMISSION=display_rgb(tint*.064+vec3(.51,.57,.66)*mist);
}

