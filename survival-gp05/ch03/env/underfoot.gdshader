shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform sampler2D granite : source_color, repeat_enable,filter_linear_mipmap;
uniform sampler2D elevation : repeat_disable,filter_nearest;
uniform sampler2D masks : repeat_disable,filter_linear;
uniform vec2 origin;
uniform int side;
uniform int field_side;
uniform float season_tint=0.;
#include "res://ch03/env/weather.gdshaderinc"
#include "res://ch03/env/snow.gdshaderinc"
#include "res://mobile/Display.gdshaderinc"
varying vec3 tone;
varying flat float mineral;
varying flat float frost;
varying vec3 normal_world;
varying vec3 pos;

void vertex(){
    // Fixed world cells, not camera-facing cards. UV.y selects the light
    // mesh; its first and second halves cover the meadow at two spacings.
    bool field_grass=UV.y<-.5;
    bool wide=field_grass && INSTANCE_ID>=field_side*field_side;
    int width=field_grass ? field_side : side;
    float step_m=field_grass ? (wide ? .735 : .306) : .205;
    int id=wide ? INSTANCE_ID-width*width : INSTANCE_ID;
    ivec2 index=ivec2(id%width,id/width);
    ivec2 corner=ivec2(floor(CAMERA_POSITION_WORLD.xz/step_m))-ivec2(width/2);
    ivec2 cell=corner+index;
    ivec2 seed=ivec2(cell.x*53+cell.y*73,cell.y*37-cell.x*43)&ivec2(511);
    vec4 random=texelFetch(field,seed,0);
    vec2 root=(vec2(cell)+clamp(.5+1.73*(random.ba-.5),.025,.975))*step_m;
    ivec2 extent=textureSize(elevation,0);
    vec2 grid=clamp(root-origin,vec2(0.),vec2(extent)-1.001);
    ivec2 i=ivec2(grid);
    vec2 t=fract(grid);
    // Match the two collision triangles in Ridge.ground_y.
    float a=texelFetch(elevation,i,0).r;
    float b=texelFetch(elevation,i+ivec2(1,0),0).r;
    float c=texelFetch(elevation,i+ivec2(0,1),0).r;
    float d=texelFetch(elevation,i+ivec2(1,1),0).r;
    vec2 slope=vec2(b-a,c-a);
    float y=a+dot(slope,t);
    if(t.x+t.y>1.){
        slope=vec2(d-c,d-b);
        y=d-dot(slope,1.-t);
    }
    vec3 base=vec3(root.x,y,root.y);
    // Each cell shares a root. Reject the whole clump before sampling
    // wear, snow and cover. The margin includes the longest tilted tip.
    float dist=distance(base,CAMERA_POSITION_WORLD);
    vec4 clip=PROJECTION_MATRIX*(VIEW_MATRIX*vec4(base,1.));
    vec2 margin=.42*(vec2(PROJECTION_MATRIX[0].x,abs(PROJECTION_MATRIX[1].y))+1.);
    // Stay inside the last complete row even when the origin crosses a
    // cell boundary. No still-visible root is recycled to the other side.
    float reach=field_grass ? (float(width/2)-1.)*step_m : 7.6;
    float end=reach*(.78+.22*random.a);
    bool stone_cell=UV.y>.5;
    frost=0.;
    if(dist>(stone_cell ? reach : end) || any(notEqual(root-origin,grid)) || any(greaterThan(abs(clip.xy),clip.ww+margin))){
        VERTEX=base;
        pos=base;
        tone=vec3(0.);
        mineral=0.;
        normal_world=vec3(0.,1.,0.);
    }else{
        vec2 uv=(grid+.5)/(vec2(extent)*vec2(1.,3.));
        float trail=textureLod(masks,uv,0.).r*8.;
        float stone=textureLod(masks,uv+vec2(0.,1./3.),0.).r;
        float bank_mask=textureLod(masks,uv+vec2(0.,2./3.),0.).r;
        vec4 patch=textureLod(field,root*.204,0.);
        float size=smoothstep(182.,214.,y);
        size*=1.-smoothstep(.48,1.21,length(slope));
        size*=1.-smoothstep(.1,.43,bank_mask);
        // The forest uses its own ground cover up to the first pass.
        size*=smoothstep(18.,38.,distance(root,vec2(490.,-510.)));
        size*=smoothstep(9.,14.,distance(root,vec2(1954.,-1007.)));
        float snow=local_snow(root);
        size*=1.-smoothstep(.036,.43,snow);
        float wear=1.-smoothstep(.2,1.17,trail+.45*(patch.a-.5));
        float exposed=smoothstep(.31,.83,stone+.57*(patch.b-.5)+.29*(random.g-.5));
        float chip=float(stone_cell);
        mineral=chip;
        float spin=6.283*random.x;
        mat2 tilt=mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)));
        vec3 offset=VERTEX;
        float up=UV.x;
        if(chip>.5){
            size*=1.-smoothstep(5.2,7.6,dist);
            float rubble=clamp(.27+.31*exposed+.22*wear+.99*(patch.g-.5),0.,1.);
            size*=smoothstep(.39,.69,rubble+.73*(random.g-.5))*(.29+1.18*random.b*random.b);
            offset.z*=.62+.83*random.a;
            offset.y+=.17*offset.x*(random.r-.5)-.005;
            offset.xz=tilt*offset.xz;
            offset.y+=.86*dot(offset.xz,slope);
            normal_world=vec3(0.,NORMAL.y,0.);
            normal_world.xz=tilt*NORMAL.xz;
            tone=mix(vec3(.066,.056,.048),vec3(.178,.163,.145),random.a);
            tone*=mix(.33,1.,up)*(.47+.52*exposed+.28*patch.b);
            tone=mix(tone,vec3(.41,.49,.55),smoothstep(.012,.21,snow)*up);
        }else{
            // The width dies away at a different range for each root.
            // Its blade centreline stays at full height until it vanishes.
            float fill=1.-smoothstep(.48*end,end,dist);
            float tuft=smoothstep(.14,.51,.52*patch.r+.48*random.g+.28*patch.b-.4*exposed-.37*wear);
            float gold=smoothstep(.23,.84,.57*random.b+.43*patch.g);
            if(field_grass){
                vec4 sod=textureLod(field,root*vec2(.032,.058),0.);
                float crowns=smoothstep(.27,.69,.54*sod.b+.29*patch.g+.17*random.a);
                float open=smoothstep(.32,1.04,trail+.24*(patch.b-.5));
                tuft*=open*(.48+.68*crowns)*(1.-smoothstep(.52,.82,stone));
                gold=mix(gold,smoothstep(.27,.76,sod.g+.26*(patch.r-.5)),.53);
                offset*=wide ? vec3(1.42,1.23,1.42) : vec3(1.,.87,1.);
                // Widen unresolved stems into fans as the camera recedes.
                fill*=wide ? mix(.58,1.88,smoothstep(4.,26.,dist)) : mix(.52,1.19,smoothstep(2.,11.,dist));
            }
            size*=tuft*(.68+.76*random.r)*(1.-.43*wear);
            offset.xz+=UV2*(fill-1.)*(wide ? 1.42 : 1.);
            offset.xz=tilt*offset.xz;
            offset.y+=dot(offset.xz,slope)-.012;
            offset.x+=up*weather_state.z*(.019+.012*sin(TIME*2.4+root.x*3.+root.y));
            normal_world=normalize(vec3(offset.x*.47,.155,offset.z*.47));
            vec3 green=mix(vec3(.055,.099,.018),vec3(.218,.256,.078),gold);
            vec3 dry=mix(vec3(.087,.051,.021),vec3(.316,.186,.059),gold);
            tone=mix(dry,green,max(0.,-season_tint));
            frost=smoothstep(.012,.21,snow);
        }
        pos=base+offset*size;
        VERTEX=pos;
    }
}
void fragment(){
    NORMAL=normalize((VIEW_MATRIX*vec4(normal_world,0.)).xyz);
    vec3 grain=texture(granite,pos.xz*1.71+pos.y*.41).rgb;
    float speckle=clamp(.38+5.7*grain.g,.42,1.6);
    // MSAA can sample beyond the tip of a subpixel triangle. Interpolate
    // the bounded height, keeping both the blade colour and frost in range.
    float height=clamp(UV.x,0.,1.);
    vec3 tint=tone*mix(.43+1.05*height,1.,mineral);
    tint=mix(tint,vec3(.41,.49,.55),frost*height);
    ALBEDO=highland_rgb(tint*mix(1.,speckle,mineral)*cloud_shade(pos)*(1.-.47*weather_state.y));
    EMISSION=display_rgb(tint*.112*(1.-mineral));
    ROUGHNESS=.91;
}
