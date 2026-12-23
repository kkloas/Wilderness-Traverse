// One sun, coverage field and wind displacement for all three chapters.
#include "res://surfaces/cloud_cover.gdshaderinc"
uniform vec3 cloud_eye;

// Project a fixed ridge height into EYEDIR.y. Even the highest distant
// silhouette sinks below the horizon when the player reaches the summit.
float ridge_elevation(float crest_y,float range_m){
    float rise=crest_y-cloud_eye.y;
    return rise*inversesqrt(range_m*range_m+rise*rise);
}
vec3 cloud_towers(vec3 result,vec3 r,float twilight){
    float overcast=weather_state.x;
    // Sunlit towers on the horizon. Each sample follows the same wind
    // as the low cloud bank. Leave the grey ceiling intact in overcast.
    float clear=(1.-smoothstep(.29,.72,overcast))*(1.-twilight);
    if(r.y>.0 && clear>.001){
        float blue=clear*smoothstep(.04,.49,r.y);
        result=mix(result,vec3(.035,.239,.63),blue*.48);
        float layer=smoothstep(.012,.145,r.y)*(1.-smoothstep(.27,.56,r.y));
        float transmission=1.;
        vec3 cumulus=vec3(0.);
        if(layer>.0){
            vec3 uv=(cloud_eye-vec3(weather_state.w,0.,0.))*.00146;
            for(int j=0;j<9;j++){
                vec3 at=uv+r*(.74+.034*float(j));
                float puff=textureLod(cloud_volume,at,0.).r;
                float fine=textureLod(cloud_volume,at*3.65,0.).r;
                float cloud=smoothstep(.48,.68,puff*.69+fine*.31)*layer;
                float sun=textureLod(cloud_volume,at+sun_dir*.046,0.).r;
                float light=clamp(.5+1.64*(puff-sun)+.94*(r.y-.22),0.,1.);
                vec3 color=mix(vec3(.36,.49,.67),vec3(1.14,1.18,1.23),light);
                cumulus+=transmission*cloud*color;
                transmission*=1.-cloud;
            }
            result=mix(result,cumulus+transmission*result,clear);
        }
    }
    return result;
}
vec3 ridge_sky(vec3 r){
    float h=max(0.,r.y);
    float cover=weather_state.x;
    float rain=clamp((cover-.851)*6.7,0.,1.)*(1.-bank);
    float sunward=max(dot(r,sun_dir),0.);
    vec3 horizon=mix(vec3(.71,.777,.848),vec3(.36,.415,.49),cover);
    vec3 sky=mix(vec3(.187,.38,.705),vec3(.032,.098,.31),smoothstep(.0,.58,h));
    sky=mix(sky,vec3(.24,.291,.365),smoothstep(.24,.93,cover));
    sky+=vec3(.69,.46,.23)*pow(sunward,7.)*(1.-cover);
    // Intersect the same reference plane as the light projected on the ground.
    float plane=max(42.,CLOUD_Y-cloud_eye.y);
    vec2 slope=r.xz/sqrt(h*h+.0225);
    vec2 mid=cloud_eye.xz+slope*plane-vec2(weather_state.w,0.);
    vec4 air=textureLod(field,mid*.00082+.16,0.);
    sky=mix(sky,vec3(.71,.78,.87),.21*smoothstep(.38,.79,air.a*.65+air.b*.35));
    float broad=coverage(mid);
    float clarity=smoothstep(.045,.37,h);
    float low=1.-clarity;
    float opacity=1.;
    vec3 sum=vec3(0.);
    vec3 ambient=mix(vec3(.289,.366,.475),vec3(.114,.142,.195),cover);
    vec3 white=mix(vec3(1.26,1.21,1.13),vec3(.59,.645,.73),cover);
    float start=(air.b-.5)*.55;
    // Bound the horizontal step near the horizon and attenuate unresolved detail.
    vec2 dxz=slope*(.092*mix(.21,1.,clarity));
    float offset=.23*(broad-.48)+.23*(cover-.21);
    vec3 lit_dir=sun_dir*.062;
    for(int j=0;j<12;j++){
        float layer=(float(j)+.5+start)/12.;
        vec3 uv=vec3(mid.x*.0032,.522+layer*.179,mid.y*.0032);
        uv.xz+=dxz*(layer-.5);
        float core=textureLod(cloud_volume,uv,0.).r;
        float detail=textureLod(cloud_volume,uv*3.07+vec3(.19,.43,.26),0.).r;
        float density=mix(core,detail,.18+.125*clarity)+offset;
        density-=.168*abs(layer-.46)+.13*abs(layer-.46)*abs(layer-.46);
        float rho=smoothstep(.487-.024*low,.629,density);
        float light=textureLod(cloud_volume,uv+lit_dir,0.).r;
        float diffuse=clamp(.71+2.15*(core-light)+.65*(layer-.52)-.28*rho,.03,1.);
        vec3 lit=mix(ambient,white,diffuse);
        lit+=vec3(.40,.31,.205)*sunward*sunward*(1.-rho)*(1.-cover);
        float a=rho*(.34+.07*low);
        sum+=opacity*a*lit;
        opacity*=1.-a;
    }
    vec3 result=sum+sky*opacity;
    result=mix(horizon,result,smoothstep(.018,.29,h));
    return mix(result,vec3(.16,.21,.29),rain*.52);
}
