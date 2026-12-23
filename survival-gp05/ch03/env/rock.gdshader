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
varying flat vec2 strike;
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
    // Frost-heaved blocks turn independently of the strata they broke
    // from. Use the same orientation for albedo, roughness and normal.
    vec2 tangent=normalize(axes[0].xz+vec2(.00001,0.));
    strike=tangent;
    snow_load=local_snow(p.xz);
}
vec3 tri_sample(sampler2D tex,vec3 t,vec3 k){
    return texture(tex,t.zy).rgb*k.x+texture(tex,t.xz).rgb*k.y+texture(tex,t.xy).rgb*k.z;
}
#include "res://mobile/Display.gdshaderinc"
void fragment(){
    vec3 n=normalize(wn);
    mat2 turn=mat2(vec2(strike.x,-strike.y),vec2(strike.y,strike.x));
    vec3 rock_n=n;
    rock_n.xz=turn*n.xz;
    vec3 k=pow(abs(rock_n),vec3(5.));
    k/=max(.001,k.x+k.y+k.z);
    vec3 uv=p*.44+vec3(tint.b,tint.r,tint.g)*2.1;
    uv.xz=turn*uv.xz;
    vec3 base=tri_sample(granite,uv,k);
    vec3 orm=texture(arm,uv.zy).rgb*k.x+texture(arm,uv.xz).rgb*k.y+texture(arm,uv.xy).rgb*k.z;
    vec2 nx=texture(relief,uv.zy).rg*2.-1.;
    vec2 ny=texture(relief,uv.xz).rg*2.-1.;
    vec2 nz=texture(relief,uv.xy).rg*2.-1.;
    vec3 bump=vec3(0.,-nx.y,nx.x)*k.x+vec3(ny.x,0.,-ny.y)*k.y+vec3(nz.x,-nz.y,0.)*k.z;
    bump.xz=transpose(turn)*bump.xz;
    bump-=n*dot(n,bump);
    vec4 f=texture(field,p.xz*.119+p.y*.07);
    float wet=weather_state.y*smoothstep(-.7,.42,n.y+f.b*.35);
    float lightness=dot(base,vec3(.28,.58,.14));
    vec3 rock=mix(vec3(lightness)*vec3(.98,.995,1.045),base,.58)+vec3(.028,.032,.037)*(.42+f.b);
    float foot=1.-smoothstep(-.42,.61,UV.x+.32*(f.b-.5));
    float patch=smoothstep(.52,.68,.37*f.a+.32*f.b+.19*f.g+.12*f.r+.055*n.y+.085*foot);
    vec3 moss=mix(vec3(.164,.202,.071),vec3(.38,.37,.165),f.g);
    float pale=smoothstep(.98,1.53,tint.b);
    rock=mix(rock,moss*(.34+lightness),patch*(.69-.55*pale));
    rock=mix(rock,vec3(lightness+.067)*vec3(1.,1.02,1.08),.52*pale);
    // Break up the bedding planes with the same field and stone grain.
    float plane=1.21*p.y+.29*p.z-.21*p.x+.28*f.b+.056*f.g+.046*lightness;
    float joint=abs(fract(plane)-.5);
    float seam=(1.-abs(n.y))*smoothstep(.26,.62,f.a);
    seam*=1.-smoothstep(.031,.15,fwidth(plane))*smoothstep(750.,803.,p.x);
    rock*=1.-seam*(.52*(1.-smoothstep(.003,.029,joint))+.13*(1.-smoothstep(.024,.086,joint)));
    float contact=(1.075-.79*foot)*UV.y;
    float mist=ribbon_fog(p,CAMERA_POSITION_WORLD);
    float cap=smoothstep(.026,.41,snow_load*(.53+.8*f.a))*smoothstep(.45,.91,n.y+.2*(f.b-.5));
    rock=mix(rock,vec3(dot(rock,vec3(.29,.58,.13))),patch*.82*smoothstep(0.,.11,snow_load));
    vec3 mineral=rock*contact*mix(tint,vec3(1.),.10)*(.31+.69*orm.r)*mix(1.06,.58,wet);
    // Cool grey fresh fractures against the warmer lichen of older faces.
    // Fresh feldspar reflects more light on open faces. Shaded undersides
    // and a warmer neutral midtone separate the plates on clouded slopes.
    float face=smoothstep(-.51,.72,n.y+.32*(f.b-.5));
    float lum=dot(mineral,vec3(.28,.58,.14));
    vec3 fracture=mix(mineral,vec3(lum)*vec3(1.09,1.,.96),.62);
    float chips=texture(field,uv.xz*1.28+uv.y*.86).g;
    fracture*=mix(.66,1.51,face)*(.86+.29*chips);
    fracture*=vec3(1.09,1.10,1.13);
    float d=distance(p,CAMERA_POSITION_WORLD);
    float fleck=texture(field,p.xz*.81+p.y*.72).r;
    fracture*=1.+.47*(fleck-.5)*(1.-smoothstep(2.,13.,d));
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
    float divide=1.-smoothstep(.74,1.,length((p.xz-vec2(423.,-712.))/vec2(111.,126.)));
    float fissure=.66*p.x-.44*p.z+.26*p.y+.24*f.a+.052*chips+.46*tint.g;
    float joint_fade=1.-smoothstep(.01,.067,fwidth(fissure));
    // Secondary joints pinch out before they become a regular grid.
    float dark_line=(1.-smoothstep(.002,.017,abs(fract(fissure)-.5)))*joint_fade;
    float split_zone=smoothstep(.41,.71,.46*f.g+.31*f.r+.23*chips);
    mineral*=1.-.56*dark_line*split_zone*(1.-divide);
    if(divide>.0){
        vec3 grey=vec3(dot(mineral,vec3(.26,.56,.18)));
        vec3 edge=mix(mineral,grey*vec3(.97,1.,1.08),.79);
        // A broken second joint cuts the slanted bed on the large tors.
        // World position keeps both lips aligned across adjoining slabs.
        float gap=abs(fract(fissure)-.5);
        float split=(1.-smoothstep(.001,.014,gap))*smoothstep(.43,.71,f.b);
        float bedding=(1.-smoothstep(.001,.019,joint))*smoothstep(.34,.62,f.g);
        float cut=max(split,bedding)*joint_fade;
        float rind=smoothstep(.46,.84,chips*.43+f.r*.33+f.a*.24);
        edge*=mix(vec3(.88,.91,.98),vec3(1.09,1.04,.91),rind);
        edge*=.72+.38*chips+.29*face;
        edge*=1.-.64*cut;
        mineral=mix(mineral,edge,divide);
    }
    // Soft mineral bands at different heights, with deeper crevices
    // and a restrained sunlit face on the fresh scree.
    float bed=smoothstep(.24,.76,.48*f.r+.52*f.a);
    mineral*=mix(vec3(.71,.78,.85),vec3(1.04,.98,.89),bed);
    mineral*=1.-.39*foot*(1.-face);
    float crust=smoothstep(.37,.72,.57*chips+.32*f.g+.11*f.a);
    mineral*=mix(vec3(.75,.79,.86),vec3(1.16,1.12,1.03),crust);
    mineral*=1.-.30*slab*foot;
    // Fine talus catches light grey on the windward side. Let tawny
    // staining return on the older, partly buried stone.
    float fresh=slab*(1.-foot)*smoothstep(.13,.65,face);
    mineral=mix(mineral,vec3(dot(mineral,vec3(.27,.57,.16)))*vec3(.99,1.,1.05),.58*fresh);
    mineral/=1.+max(0.,dot(mineral,vec3(.3,.58,.12))-.19)*(.61+.52*slab);
    mist*=1.-max(.52*pale*(1.-smoothstep(79.,177.,d)),.78*slab);
    bump*=1.-.68*slab*smoothstep(22.,128.,d);
    vec3 powder=vec3(.61,.71,.84)*(.82+.32*f.g);
    powder*=mix(vec3(1.),vec3(.51,.56,.62)*(.62+.69*chips),divide);
    cap*=1.-divide*(.13+.51*smoothstep(.35,.7,.5*chips+.5*f.b));
    ALBEDO=mix(mineral,powder,cap)*cloud_shade(p)*(1.-mist);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*(.86-.24*wet)),0.)).xyz);
    ROUGHNESS=mix(clamp(orm.g*.77+.24,.64,.97),.235+.14*orm.g,wet);
    SPECULAR=.18+.26*wet;
    ALBEDO=highland_rgb(ALBEDO);
    EMISSION=display_rgb(vec3(.51,.57,.66)*mist);
}
