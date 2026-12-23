shader_type sky;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec4 weather_state;
uniform float bank;
uniform float dusk;
uniform sampler3D cloud_volume : repeat_enable,filter_linear;
#include "res://surfaces/ridge_sky.gdshaderinc"
void sky(){
    vec3 r=EYEDIR;
    float overcast=weather_state.x;
    vec3 result=ridge_sky(r);
    result=cloud_towers(result,r,dusk);
    // Two distant divides beyond the geometric ranges. Broad shoulders
    // run below the cloud tops and dissolve toward the brighter horizon.
    if (r.y<.19) {
        vec2 az=r.xz/max(length(r.xz),.0001);
        for(int j=0;j<2;j++){
            float k=float(j);
            vec2 cell=az*(.41+.12*k)+vec2(.29,.51)*k;
            vec4 broad=textureLod(field,cell,0.);
            vec4 fine=textureLod(field,cell*1.93+.28,.58);
            float slant=dot(az,mix(vec2(-.89,.46),vec2(.63,-.78),k));
            float crest=.031*slant+(broad.a-.5)*.109+(broad.b-.5)*.043
                        -.018*abs(fine.b-.5)+.009*(fine.g-.5);
            // A few offset shelves break the distant divide where the
            // layered rock intersects the skyline.
            crest+=.009*smoothstep(.37,.54,fine.a+.43*(broad.a-.5))-.004;
            // Keep the fine edge even on the sunlit side of the divide.
            crest=ridge_elevation(170.-4.*k+850.*crest+12.*(fine.a-.5),2170.-530.*k);
            float flank=crest-r.y;
            vec4 spur=textureLod(field,cell+vec2(.37*flank,-.22*flank),0.);
            vec3 color=mix(vec3(.477,.599,.723),vec3(.303,.426,.566),k);
            color*=.84+.17*spur.a+.12*spur.b+.04*spur.g;
            color=mix(color,vec3(.53,.63,.74),smoothstep(.0,.09,flank)*.43);
            float mask=smoothstep(-.0018,.0018,flank);
            color=mix(color,vec3(.471,.54,.62),.68*smoothstep(.28,.86,overcast));
            float veil=smoothstep(.31,.82,overcast)*smoothstep(.38,.71,spur.a+.36*(broad.b-.5));
            result=mix(result,color,mask*(1.-veil*.79));
        }
    }
    float horizon=1.-smoothstep(.0,.37,abs(r.y-.09));
    float glow=pow(max(dot(sun_dir,r),0.),4.);
    vec3 evening=mix(vec3(.78,.56,.48),vec3(1.6,.91,.43),glow);
    float lightness=dot(result,vec3(.24,.63,.13));
    vec3 warm=mix(result*vec3(.83,.68,.71),evening*(.58+lightness),horizon*.72);
    result=mix(result,warm,dusk*smoothstep(-.08,.14,r.y+.06));
    COLOR=mix(result,vec3(.54,.62,.742),bank*.86);
}

