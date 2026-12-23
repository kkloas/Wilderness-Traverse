shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform sampler2D granite : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable,filter_linear_mipmap;
uniform sampler2D arm : repeat_enable,filter_linear_mipmap;
#include "res://ch02/env/weather.gdshaderinc"
uniform float season_tint=0.;
varying vec3 p;
varying vec3 wn;
varying vec3 tint;
void vertex(){
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    // MultiMesh transforms can have strong, non-uniform scaling on the flat slabs.
    mat3 axes=mat3(MODEL_MATRIX);
    vec3 squared=vec3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
    wn=normalize(axes*(NORMAL/max(squared,vec3(.0000001))));
    tint=INSTANCE_CUSTOM.rgb;
}
vec3 tri_sample(sampler2D tex,vec3 t,vec3 k){
    return texture(tex,t.zy).rgb*k.x+texture(tex,t.xz).rgb*k.y+texture(tex,t.xy).rgb*k.z;
}
void fragment(){
    vec3 n=normalize(wn);
    vec3 k=pow(abs(n),vec3(5.));
    k/=max(.001,k.x+k.y+k.z);
    vec3 uv=p*.44+vec3(tint.b,tint.r,tint.g)*2.1;
    vec3 base=tri_sample(granite,uv,k);
    vec3 orm=texture(arm,uv.zy).rgb*k.x+texture(arm,uv.xz).rgb*k.y+texture(arm,uv.xy).rgb*k.z;
    vec2 nx=texture(relief,uv.zy).rg*2.-1.;
    vec2 ny=texture(relief,uv.xz).rg*2.-1.;
    vec2 nz=texture(relief,uv.xy).rg*2.-1.;
    vec3 bump=vec3(0.,-nx.y,nx.x)*k.x+vec3(ny.x,0.,-ny.y)*k.y+vec3(nz.x,-nz.y,0.)*k.z;
    vec4 f=texture(field,p.xz*.119+p.y*.07);
    float wet=weather_state.y*smoothstep(-.7,.42,n.y+f.b*.35);
    float lightness=dot(base,vec3(.28,.58,.14));
    vec3 rock=mix(vec3(lightness)*vec3(.93,.98,1.06),base,.34)*.86+vec3(.065,.067,.073)*(.64+f.b*.64);
    float patch=smoothstep(.59,.662,.39*f.a+.34*f.b+.17*f.g+.10*f.r);
    rock=mix(rock,vec3(.33,.332,.171)*(.50+lightness),patch*.72);
    float contact=mix(.26,1.,smoothstep(-.54,.59,UV.x));
    rock*=mix(vec3(.68,.74,.78),vec3(1.03,.98,.87),smoothstep(.24,.79,f.r));
    rock*=.77+.26*smoothstep(-.47,.73,n.y+.25*(f.b-.5));
    if(season_tint>0.){
        float cap=smoothstep(.49,.93,n.y+.35*(f.g-.5));
        rock=mix(rock,vec3(dot(rock,vec3(.29,.58,.13))),patch*.8);
        rock=mix(rock,vec3(.55,.63,.69)*(.88+.24*f.a),.76*cap);
    }
    float mist=ribbon_fog(p,CAMERA_POSITION_WORLD);
    ALBEDO=rock*contact*mix(tint,vec3(1.),.10)*(.31+.69*orm.r)*cloud_shade(p)*mix(1.06,.58,wet)*(1.-mist);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*(.77-.21*wet)),0.)).xyz);
    ROUGHNESS=mix(clamp(orm.g*.77+.24,.64,.97),.235+.14*orm.g,wet);
    SPECULAR=.26+.20*wet;
    EMISSION=vec3(.51,.57,.66)*mist;
}
