shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D granite : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D stone_norm : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 wp;
varying vec3 wn;
void vertex() {
    wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    mat3 a=mat3(MODEL_MATRIX);
    wn=normalize(a*(NORMAL/max(vec3(.00000001),vec3(dot(a[0],a[0]),dot(a[1],a[1]),dot(a[2],a[2])))));
}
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
        // World-space rock: rolled strata sample three planes so no side ever stretches.
        vec3 gn=normalize(cross(dFdx(wp),dFdy(wp)));
        if (dot(gn,n)<0.)gn=-gn;
        n=normalize(mix(n,gn,.60));
        vec3 w=pow(abs(gn),vec3(4.));w/=max(.00001,w.x+w.y+w.z);
        vec3 pp=wp*.368;
        vec3 rock=texture(granite,pp.yz).rgb*w.x+texture(granite,pp.zx).rgb*w.y+texture(granite,pp.xy).rgb*w.z;
        vec3 noise=texture(grain,pp.yz*3.1).rgb*w.x+texture(grain,pp.zx*3.1).rgb*w.y+texture(grain,pp.xy*3.1).rgb*w.z;
        vec3 broad_s=texture(grain,pp.yz*.84).rgb*w.x+texture(grain,pp.zx*.84).rgb*w.y+texture(grain,pp.xy*.84).rgb*w.z;
        vec3 nr=texture(stone_norm,pp.yz).xyz*w.x+texture(stone_norm,pp.zx).xyz*w.y+texture(stone_norm,pp.xy).xyz*w.z;
        n+=(nr.rgg-.5)*.53;
        broad=broad_s;fleck=noise;
        base*=clamp(rock*3.6+.19,.19,1.9);
        float seam=smoothstep(.94,.997,sin(wp.y*11.7+wp.x*4.43+wp.z*1.98+noise.g*.92+broad.r*2.));
        base*=1.-seam*.45*smoothstep(.25,.66,broad.g);
        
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
        float ridge=1.-smoothstep(4.4,8.,length(wp.xz-vec2(272.,-300.)));
        float white=1.-smoothstep(3.5,6.,length(wp.xz-vec2(312.,-418.)));
        float shoulder=1.-smoothstep(21.,36.,length(wp.xz-vec2(330.,-429.)));
        white=max(white,.89*shoulder);
        float grain_tone=dot(base,vec3(.29,.61,.10));
        vec3 split=vec3(.98,.97,1.03)*(.101+1.42*grain_tone+.19*fleck.g);
        float chips=texture(grain,uv*2.33).g;
        split*=.68+.64*smoothstep(.27,.71,chips);
        base=mix(base,split,max(ridge,white)*.93);
    }
    ALBEDO=base*UV2.y;
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ROUGHNESS=rough;
    SPECULAR=.24;
}

