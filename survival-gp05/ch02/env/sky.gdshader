shader_type sky;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec4 weather_state;
uniform float bank;
uniform sampler3D cloud_volume : repeat_enable,filter_linear;
#include "res://surfaces/ridge_sky.gdshaderinc"
void sky(){
    vec3 r=EYEDIR;
    float overcast=weather_state.x;
    vec3 result=cloud_towers(ridge_sky(r),r,0.);
    // High silhouettes are painted into the sky rather than playable terrain.
    // A circular angle domain prevents a horizon seam behind the player.
    if (r.y<.285) {
        vec2 az=r.xz/max(length(r.xz),.0001);
        for(int j=0;j<3;j++){
            float k=float(j);
            vec2 cell=az*(.52+.10*k)+vec2(.29,.51)*k;
            vec4 broad=textureLod(field,cell,0.);
            vec4 fine=textureLod(field,cell*2.23+.28,0.);
            float crest=.104-.088*k+(broad.a-.5)*.165+(broad.b-.5)*.078+(fine.b-.5)*.032+(fine.g-.5)*.009;
            vec3 color=mix(vec3(.31,.402,.527),vec3(.072,.113,.164),.47*k);
            vec4 ridge=textureLod(field,cell+vec2((crest-r.y)*.49,(crest-r.y)*.19),0.);
            color*=.69+.21*ridge.a+.23*ridge.b+.09*ridge.g;
            color=mix(color,vec3(.46,.54,.61),smoothstep(.02,.28,crest-r.y)*(.36-.08*k));
            float mask=smoothstep(-.0012,.0012,crest-r.y);
            color=mix(color,color*.46+.09,overcast*.74);
            result=mix(result,color,mask);
        }
    }
    COLOR=mix(result,vec3(.54,.62,.742),bank*.86);
}


