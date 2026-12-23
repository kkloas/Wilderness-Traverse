shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float season_tint=0.;
uniform bool bank_roots=false;
varying vec3 wp;
varying vec3 wn;
void vertex() {
    // Tag 5 is the packed tuft and litter layer between the grass batches.
    if(season_tint>0. && abs(UV2.x-5.)<.5)VERTEX.y*=.56;
    // Retract the flared foot into steep banks. Preserve the upper trunk.
    if(bank_roots && INSTANCE_CUSTOM.z>.5 && VERTEX.y<1.){
        float steep=smoothstep(.28,.88,INSTANCE_CUSTOM.x);
        float root=steep*(1.-smoothstep(.23,1.,VERTEX.y));
        VERTEX.xz*=1.-.81*root*smoothstep(.23,.68,length(VERTEX.xz));
        VERTEX.y-=.44*root;
    }
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    mat3 a=mat3(MODEL_MATRIX);
    wn=normalize(a*(NORMAL/max(vec3(.00000001),vec3(dot(a[0],a[0]),dot(a[1],a[1]),dot(a[2],a[2])))));
}
#include "res://mobile/Display.gdshaderinc"
void fragment() {
    vec3 n=normalize(wn);
    if(dot(n,CAMERA_POSITION_WORLD-wp)<0.)n=-n;
    int tag=int(UV2.x+.5);
    vec2 uv=wp.xz*.57+vec2(wp.y*.33,wp.y*.85);
    vec3 broad=texture(grain,uv*.31).rgb;
    vec3 fleck=texture(grain,uv*2.74).rgb;
    vec3 base=COLOR.rgb;
    float rough=.86;
    if(tag==0||tag==1||tag==4) {
        vec2 t=UV*vec2(1.23,.75);
        t.x+=.038*texture(grain,t*.16).g;
        vec3 f=texture(grain,t).rgb;
        float knot=smoothstep(.63,.78,f.g*.65+broad.g*.35);
        float ridges=f.r*.36+texture(grain,t*3.4).r*.30+f.g*.2+fleck.b*.14;
        float split=smoothstep(.32,.48,ridges);
        float value=.34+.88*split+.42*(f.b-.5)+1.55*(ridges-.5);
        if(tag==1) value=.41+1.16*f.r+.22*fleck.b;
        if(tag==4) {
            float stripe=texture(grain,t.yx*vec2(1.65,.67)).r;
            base=mix(base,vec3(.46,.313,.22),smoothstep(.55,.74,f.g)*.71);
            value*=.44+.67*smoothstep(.22,.42,stripe);
        }
        base*=max(.26,value)*(1.-.43*knot);
        n+=vec3(f.r-.48,f.g-.5,f.b-.5)*.38;
    } else if(tag==2) {
        // Fractured granite with a lichen crust.
        float crust=smoothstep(.52,.65,.52*broad.g+.42*fleck.g+fleck.b*.06+n.y*.058);
        base=mix(base,vec3(.141,.164,.066),crust*.85);
        base*=max(.25,.81+1.12*(broad.g-.5)+1.38*(fleck.b-.47)+.84*(fleck.g-.5));
        n+=(fleck-.5)*.81;
        rough=.74;
    } else if(tag==3) {
        float chip=smoothstep(.66,.82,.44*fleck.b+.56*texture(grain,uv*14.).g);
        base=mix(base,vec3(.082,.041,.025),chip);
        METALLIC=.21;
        rough=.34+.18*fleck.b;
        base*=.8+.32*fleck.g;
    } else if(tag==7) {
        base*=.83+fleck.g*.5;n+=.14*(fleck-.5);rough=.18;
    }
    if(tag<=2||tag==4) {
        float moss=smoothstep(.58,.73,broad.g*.66+fleck.g*.34+n.y*.09);
        base=mix(base,vec3(.104,.126,.056)*(.47+fleck.b),moss*.91);
    }
    if(tag==2){
        // Fissures are coherent across adjoining faces of the same slab.
        float strata=wp.y*1.75+wp.x*.36-wp.z*.51+.53*broad.g+.14*fleck.b;
        float crack=1.-smoothstep(.01,.058,abs(fract(strata)-.5));
        float resolve=1.-smoothstep(.045,.22,fwidth(strata));
        base*=mix(vec3(.69,.75,.78),vec3(1.09,1.03,.91),smoothstep(.28,.73,broad.r));
        base*=1.-.48*crack*resolve*(1.-abs(n.y));
        base*=.66+.39*smoothstep(.15,.91,UV2.y);
    }
    if(season_tint>0. && (tag<=2||tag==4||tag==5)){
        float cap=smoothstep(.46,.91,normalize(wn).y+.29*(broad.g-.5)+.14*(fleck.r-.5));
        float mossy=smoothstep(-.02,.04,base.g-base.r);
        base=mix(base,vec3(1.04,.94,.82)*dot(base,vec3(.29,.58,.13)),tag==5?.93:mossy*.82);
        base=mix(base,vec3(.54,.61,.67)*(.86+.24*fleck.g),cap*(tag==2?.78:.47));
    }
    ALBEDO=base*UV2.y;
    if(handheld_output && OUTPUT_IS_SRGB){
        vec3 lit=base*(.09+.91*UV2.y)*(tag==2?.76:1.);
        ALBEDO=display_rgb(lit);
        EMISSION=display_rgb(lit*(tag==5?.072:.037));
    }
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ROUGHNESS=rough;
    SPECULAR=.24;
}
