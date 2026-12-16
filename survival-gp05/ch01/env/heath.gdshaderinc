// Negative UV.y is reserved for wind-pruned shrub tips (-1) and flowers (-2).
uniform sampler2D sprays : repeat_disable, filter_linear_mipmap_anisotropic;
vec3 heath_tint(vec3 color,vec3 wp,vec2 uv){
    if(uv.y>=-.5)return color;
    // Sample three axes to keep short foliage specks round on steep faces.
    vec2 p=wp.xz+wp.y*vec2(.31,.73);
    float fleck=texture(field,p*.36).a*.38+texture(field,p*.116).g*.62;
    vec3 blade=vec3(texture(grain,wp.xz*.77).g,texture(grain,wp.xy*.63).b,texture(grain,wp.zy*.84).r);
    float stipple=smoothstep(.385,.614,dot(blade,vec3(.45,.33,.22)));
    vec3 leaf=color*clamp(.13+.74*smoothstep(.29,.72,fleck)+1.17*stipple,.12,1.99);
    // Under the raised shoots, use the existing leaf atlas in two directions
    // to keep individual overlapping leaves readable at hand height.
    vec2 low=p*2.43;
    vec2 high=vec2(wp.z-.81*wp.y,wp.x+.65*wp.y)*2.82+vec2(.18,.46);
    vec4 a=textureGrad(sprays,.506+fract(low)*.488,.488*dFdx(low),.488*dFdy(low));
    vec4 b=textureGrad(sprays,.006+fract(high)*.488,.488*dFdx(high),.488*dFdy(high));
    vec4 foliage=mix(a,b,b.a);
    float front=clamp(foliage.r+.5*(foliage.b-foliage.g),0.,1.);
    leaf*=mix(.46,.59+1.08*front,max(a.a,b.a));
    leaf*=mix(vec3(1.03,.73,.89),vec3(1.45,.69,.87),smoothstep(-.91,0.,season_tint));
    if(uv.y< -1.5)leaf=mix(vec3(.84,.81,.76),vec3(.125,.081,.026),smoothstep(-.83,-.12,season_tint));
    return mix(leaf,vec3(.56,.64,.69),max(season_tint,0.)*uv.x*2.6);
}
