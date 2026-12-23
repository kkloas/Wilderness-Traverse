shader_type sky;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform vec4 weather_state;
uniform float bank;
uniform sampler3D cloud_volume : repeat_enable,filter_linear;
#include "res://surfaces/ridge_sky.gdshaderinc"
void sky(){
    vec3 r=EYEDIR;
    float overcast=weather_state.x;
    vec3 result=ridge_sky(r);
    // From the valley floor the cloud base is seen at a grazing angle.
    // Soften the distant ceiling, fading out well below the camp handoff.
    float layer=(1.-smoothstep(21.,78.,cloud_eye.y))*(1.-smoothstep(.16,.65,r.y));
    vec3 air=mix(vec3(.64,.77,.91),vec3(.45,.53,.63),overcast);
    result=mix(result,air,layer*(.19+.53*overcast));
    // High silhouettes are painted into the sky rather than playable terrain.
    // A circular angle domain prevents a horizon seam behind the player.
    if (r.y<.285) {
        vec2 az=r.xz/max(length(r.xz),.0001);
        for(int j=0;j<3;j++){
            float k=float(j);
            vec2 cell=az*(.52+.10*k)+vec2(.29,.51)*k;
            vec4 broad=textureLod(field,cell,0.);
            vec4 fine=textureLod(field,cell*2.23+.28,0.);
            // An offset valley and a low, wooded spur overlap the far divide.
            float lean=dot(az,vec2(.87,.49))*(k-1.);
            float pass=1.-smoothstep(.06,.49,length(az-vec2(.44,-.898)));
            float crest=.039*lean-.062*pass*(.21+.39*k)
                       +(broad.a-.5)*.16+(broad.b-.5)*.071+(fine.b-.5)*(.016+.01*k)+(fine.g-.5)*.009;
            crest=ridge_elevation(215.-66.*k+61.*tanh(15.*crest),1460.-315.*k);
            vec3 color=mix(vec3(.359,.469,.591),vec3(.056,.104,.126),.46*k);
            vec4 ridge=textureLod(field,cell+vec2((crest-r.y)*.49,(crest-r.y)*.19),0.);
            color*=.69+.21*ridge.a+.23*ridge.b+.09*ridge.g;
            color=mix(color,vec3(.46,.54,.61),smoothstep(.02,.28,crest-r.y)*(.36-.08*k));
            float mask=smoothstep(-.0012,.0012,crest-r.y);
            color=mix(color,color*.46+.09,overcast*.74);
            float vapor=smoothstep(.37,.73,ridge.a+.34*(broad.a-.5))*smoothstep(.22,.73,overcast);
            result=mix(result,color,mask*(1.-vapor*(.69-.21*k)));
        }
    }
    COLOR=mix(result,vec3(.54,.62,.742),bank*.86);
}

