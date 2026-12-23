shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D granite : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable,filter_linear_mipmap;
uniform sampler2D grain : repeat_enable,filter_linear_mipmap;
uniform vec4 weather_state=vec4(.15,.13,0.,0.);
uniform float season_tint=0.;
uniform float snow_depth=0.;
// Set only on the two landmark meshes. All cairns keep the default finish.
instance uniform float relic=0.;
varying vec3 wp;
varying vec3 wn;
varying vec3 site;

void vertex(){
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
    site=VERTEX;
}

#include "res://mobile/Display.gdshaderinc"
void fragment(){
    vec3 n=normalize(wn);
    if(dot(n,CAMERA_POSITION_WORLD-wp)<0.) n=-n;
    vec3 k=pow(abs(n),vec3(5.));
    k/=max(.001,k.x+k.y+k.z);
    // The joint faces are independent cuts. Offset the mineral pattern for each stone.
    vec3 a=wp*.41+vec3(.81,.26,.57)*UV2.y;
    vec3 base=texture(granite,a.zy).rgb*k.x+texture(granite,a.xz).rgb*k.y+texture(granite,a.xy).rgb*k.z;
    vec2 dx=texture(relief,a.zy).rg*2.-1.;
    vec2 dy=texture(relief,a.xz).rg*2.-1.;
    vec2 dz=texture(relief,a.xy).rg*2.-1.;
    vec3 bump=vec3(0.,-dx.y,dx.x)*k.x+vec3(dy.x,0.,-dy.y)*k.y+vec3(dz.x,-dz.y,0.)*k.z;
    vec2 p=vec2(wp.x+.63*wp.z,.81*wp.y+.33*wp.z-.18*wp.x);
    vec3 f=texture(grain,p*.84).rgb;
    vec3 grit=texture(grain,p*6.2).rgb;
    float lum=dot(base,vec3(.26,.62,.12));
    float lichen=smoothstep(.5,.68,f.r*.53+f.g*.24+grit.g*.23+.14*n.y);
    vec3 band=texture(grain,p*.225+.17*UV2.y).rgb;
    // Broad veins run through the core. Tiny feldspar flecks break up cut faces.
    vec3 rock=mix(vec3(lum),base,.42)*.84+vec3(.085,.081,.076);
    rock*=mix(vec3(.78,.79,.81),vec3(1.44,1.36,1.25),smoothstep(.24,.77,band.r));
    rock*=.93+.22*smoothstep(.44,.8,grit.r);
    rock*=mix(vec3(1.,1.01,1.04),vec3(.92,.96,.75),lichen);
    rock*=clamp(.99+1.52*(grit.b-.5)+.41*(f.g-.5),.54,1.47);
    float tag=UV2.x;
    if(relic>.5 && tag<.5){
        // Mineral grain crosses the faces at two different angles. The
        // timber grain alone leaves long vertical streaks in the granite.
        vec2 chips=vec2(dot(a,vec3(.86,.33,-.47)),dot(a,vec3(.15,.96,.61)));
        vec3 small=texture(granite,chips*3.6).rgb;
        float salt=dot(small,vec3(.28,.59,.13));
        float pits=clamp(.64*lum+.36*salt,.015,.64);
        vec3 pale=mix(vec3(1.12,1.,.83),vec3(.99,1.01,1.05),step(1.5,relic));
        rock=(vec3(.047)+1.09*pits+base*.17)*pale;
        rock*=clamp(.96+.66*(grit.b-.5)+.46*(f.g-.5),.56,1.38);
        float bloom=smoothstep(.13,.23,salt*.41+lum*.51+.049*n.y+.079*(f.r-.5));
        rock*=mix(vec3(1.),vec3(.77,.87,.53),bloom*(1.-smoothstep(.21,.28,lum)));
        // Dirt in the joints, damp feet and lighter exposed upper edges.
        rock*=mix(.52,1.10,smoothstep(.29,.97,UV.x+.14*(f.b-.5)));
        rock*=mix(.55,1.,smoothstep(-.09,.33,site.y+.17*(f.r-.5)));
        if(relic>1.5){
            // The large exposed plates are fresher than the dark rubble
            // joints. Keep the aperture shadow separate from the rock tint.
            rock*=vec3(1.55,1.45,1.29)*(.85+.24*smoothstep(.18,.97,UV.x));
            // A single diagonal split across the left buttress, then the
            // deep, sheltered joint behind the dressed lintel.
            float line=site.y-.31*site.x-2.41+.027*(f.g-.5)+.017*(grit.g-.5);
            float aa=max(.004,fwidth(line));
            float face=smoothstep(1.63,1.86,site.z)*smoothstep(.48,.82,-site.x)*(1.-smoothstep(2.82,3.52,-site.x));
            rock*=1.-face*(.67*(1.-smoothstep(.008,.023+aa,abs(line)))+.19*(1.-smoothstep(.02,.065+aa,abs(line))));
            float recess=(1.-smoothstep(.56,1.04,abs(site.x-.12)))*(1.-smoothstep(.51,.96,abs(site.y-1.91)));
            rock*=1.-recess*.79*(1.-smoothstep(.44,1.89,site.z));
        }
    }
    if(tag>.5){
        // Frayed cloth, oxidised wire and split timber have their own albedo.
        float fibers=texture(grain,vec2(wp.x+wp.z,wp.y*.14)*4.5).g;
        rock=vec3(.65+.45*grit.b+(tag>2.5 ? .68*(fibers-.5) : .0));
        bump*=.12;
    }
    float wet=weather_state.y;
    rock*=(tag>.5 ? 1. : 2.63)*COLOR.rgb*(1.-.25*wet);
    float cap=smoothstep(.37,.74,n.y+.57*(f.g-.5)+.42*(grit.r-.5)+min(.15,snow_depth*.22));
    cap*=smoothstep(.012,.28,snow_depth)*UV.y;
    vec3 snow=vec3(.61,.69,.79)*(.83+.35*grit.g);
    // Wind scours the exposed pass. Keep mineral flecks visible through
    // the thin cap even on the upward faces in direct winter sunlight.
    float ridge=1.-smoothstep(8.,26.,distance(wp.xz,vec2(424.,-708.)));
    cap*=1.-ridge*(.09+.46*smoothstep(.38,.77,grit.b+.28*(f.r-.5)));
    snow*=mix(vec3(1.),vec3(.48,.52,.59)*(.65+.67*band.g),ridge);
    ALBEDO=highland_rgb(mix(rock,snow,cap)*UV.x);
    NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+bump*mix(.76,.12,cap)),0.)).xyz);
    ROUGHNESS=.95-.35*wet;
    EMISSION=ALBEDO*(.068+.026*weather_state.x);
}
