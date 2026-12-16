shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform sampler2D granite : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable,filter_linear_mipmap;
uniform sampler2D arm : repeat_enable,filter_linear_mipmap;
#include "res://ch03/env/weather.gdshaderinc"
#include "res://ch03/env/snow.gdshaderinc"
varying vec3 p;
varying vec3 wn;
varying vec3 tint;
varying float snow_load;
void vertex(){
    // Only the two loose debris batches carry an LOD tag in custom alpha.
    // Settle each chip into its bed before its band is culled. Tall blocks,
    // cairns and survey markers keep their exact silhouette at any distance.
    if(INSTANCE_CUSTOM.a>.1 && INSTANCE_CUSTOM.a<.7){
        float range_end=INSTANCE_CUSTOM.a<.4 ? 112. : 235.;
        float distance_to_eye=distance(MODEL_MATRIX[3].xyz,CAMERA_POSITION_WORLD);
        float sink=smoothstep(.61*range_end,range_end,distance_to_eye);
        VERTEX*=1.-sink;
        VERTEX.y-=.53*sink;
    }
    p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    // MultiMesh transforms can have strong, non-uniform scaling on the flat slabs.
    mat3 axes=mat3(MODEL_MATRIX);
    vec3 squared=vec3(dot(axes[0],axes[0]),dot(axes[1],axes[1]),dot(axes[2],axes[2]));
    wn=normalize(axes*(NORMAL/max(squared,vec3(.0000001))));
    tint=INSTANCE_CUSTOM.rgb;
    snow_load=local_snow(p.xz);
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
    vec3 rock=mix(vec3(lightness)*vec3(.98,.995,1.045),base,.58)+vec3(.042,.045,.052)*(.42+f.b);
    float foot=1.-smoothstep(-.42,.61,UV.x+.32*(f.b-.5));
    float patch=smoothstep(.52,.68,.37*f.a+.32*f.b+.19*f.g+.12*f.r+.055*n.y+.085*foot);
    vec3 moss=mix(vec3(.164,.202,.071),vec3(.38,.37,.165),f.g);
    float pale=smoothstep(.98,1.53,tint.b);
    rock=mix(rock,moss*(.34+lightness),patch*(.69-.55*pale));
    rock=mix(rock,vec3(lightness+.069)*vec3(1.,1.02,1.08),.44*pale);
    // Break up the bedding planes with the same field and stone grain.
    float plane=1.21*p.y+.29*p.z-.21*p.x+.28*f.b+.056*f.g+.046*lightness;
    float joint=abs(fract(plane)-.5);
    float seam=(1.-abs(n.y))*smoothstep(.26,.62,f.a);
    seam*=1.-smoothstep(.031,.15,fwidth(plane))*smoothstep(750.,803.,p.x);
    rock*=1.-seam*(.52*(1.-smoothstep(.003,.029,joint))+.13*(1.-smoothstep(.024,.086,joint)));
    float contact=(1.09-.74*foot)*UV.y;
    float mist=ribbon_fog(p,CAMERA_POSITION_WORLD);
    float cap=smoothstep(.074,.46,snow_load*(.53+.8*f.a))*smoothstep(.45,.91,n.y+.2*(f.b-.5));
    vec3 mineral=rock*contact*mix(tint,vec3(1.),.10)*(.31+.69*orm.r)*mix(1.06,.58,wet);
    // Cool grey fresh fractures against the warmer lichen of older faces.
    // Fresh feldspar reflects more light on open faces. Shaded undersides
    // and a warmer neutral midtone separate the plates on clouded slopes.
    float face=smoothstep(-.51,.72,n.y+.32*(f.b-.5));
    float lum=dot(mineral,vec3(.28,.58,.14));
    vec3 fracture=mix(mineral,vec3(lum)*vec3(1.09,1.,.96),.62);
    float chips=texture(field,uv.xz*1.28+uv.y*.86).g;
    fracture*=mix(.66,1.51,face)*(.86+.29*chips);
    fracture*=vec3(1.15,1.10,1.07);
    float d=distance(p,CAMERA_POSITION_WORLD);
    float field_weight=smoothstep(766.,810.,p.x)*(1.-smoothstep(1658.,1730.,p.x));
    float slab=pale*field_weight*(1.-smoothstep(170.,310.,d));
    // The chipped rim and the shaded foot are modelled in the mesh UV.
    // Preserve contrast when mipmapping loses the lichen and fine grain.
    float sunward=smoothstep(.06,.78,UV.x+.16*n.y-.09);
    float separation=mix(.49,1.39,sunward)*mix(.88,1.03,face);
    float peak=max(fracture.r,max(fracture.g,fracture.b));
    // Retain fine lichen detail on the sunlit lip of the saddle.
    separation/=1.+.55*max(peak-.56,0.);
    fracture*=mix(vec3(1.),vec3(1.01,1.03,1.045)*separation,slab);
    mineral=mix(mineral,fracture,pale);
    mist*=1.-max(.52*pale*(1.-smoothstep(79.,177.,d)),.78*slab);
    bump*=1.-.68*slab*smoothstep(22.,128.,d);
    ALBEDO=mix(mineral,vec3(.61,.71,.84)*(.82+.32*f.g),cap)*cloud_shade(p)*(1.-mist);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*(.86-.24*wet)),0.)).xyz);
    ROUGHNESS=mix(clamp(orm.g*.77+.24,.64,.97),.235+.14*orm.g,wet);
    SPECULAR=.26+.20*wet;
    EMISSION=vec3(.51,.57,.66)*mist;
}
