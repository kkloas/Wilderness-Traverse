shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform float season_tint=0.;
varying vec3 p;
varying vec3 up;

void vertex(){
    p=VERTEX;
    up=NORMAL;
    // Forest canopy breaks up the 6 m contour above the valley. Keep all
    // vertices along the playable boundary on the exact terrain elevation.
    vec2 outside=max(abs(p.xz-vec2(131.25,-32.5))-vec2(221.25,196.5),vec2(0.));
    float tree=smoothstep(0.,21.,length(outside))*smoothstep(.60,.97,NORMAL.y);
    float crown=textureLod(field,p.xz*.062,0.).a;
    VERTEX.y+=tree*(3.8+6.4*crown);
}

void fragment(){
    vec3 n=normalize(up);
    vec2 st=p.xz+.36*p.y*vec2(.7,-.45);
    vec4 broad=texture(field,st*.0031);
    vec4 stands=texture(field,st*.024+broad.rg*.13);
    vec4 leaves=texture(field,st*.156+.032*stands.bg);
    float light=smoothstep(.21,.83,.54*stands.g+.46*leaves.b+.26*n.x);
    float folds=smoothstep(.21,.79,.48*broad.g+.52*stands.r-.19*n.z);
    float dry=smoothstep(.19,.86,.34*broad.b+.55*stands.b+.26*leaves.r);
    vec3 green=mix(vec3(.013,.041,.029),vec3(.131,.199,.055),light);
    vec3 ochre=mix(vec3(.027,.044,.027),vec3(.237,.122,.032),dry);
    vec3 cover=mix(green,ochre,.85*smoothstep(-1.,0.,season_tint));
    float exposed=smoothstep(.21,.51,1.-n.y+.20*(leaves.r-.5)+.19*(stands.b-.5));
    cover=mix(cover,vec3(.121,.124,.111)*(.42+.89*leaves.a),exposed);
    cover*=mix(.49,1.27,folds)*(.52+.78*leaves.g);
    if(season_tint>0.){
        float snow=smoothstep(.51,.91,n.y)*smoothstep(.22,.84,stands.r*.6+leaves.g*.55);
        cover=mix(cover*vec3(.85,.89,1.02),vec3(.48,.56,.62),snow*.78);
    }
    ALBEDO=cover;
    ROUGHNESS=1.;
}
