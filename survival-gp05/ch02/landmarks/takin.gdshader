shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 pose; // neck pitch, stride phase, pace, neck turn
uniform vec2 feet; // front and rear ankle height corrections
uniform float yearling=0.;
uniform sampler2D fibre : repeat_enable,filter_linear_mipmap;
varying vec3 fur;
varying vec3 coat;
void vertex(){
    vec3 p=VERTEX;
    coat=p;
    float part=UV.x;
    float weight=UV.y;
    if(part<-.5){
        vec3 v=p-vec3(0.,1.09,-.49);
        float a=pose.x*weight;
        float b=pose.w*weight;
        mat2 nod=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
        mat2 turn=mat2(vec2(cos(b),sin(b)),vec2(-sin(b),cos(b)));
        v.yz=nod*v.yz;
        v.xz=turn*v.xz;
        NORMAL.yz=nod*NORMAL.yz;
        NORMAL.xz=turn*NORMAL.xz;
        p=v+vec3(0.,1.09,-.49);
        p.y+=min(pose.x,0.)*.156*weight;
    }else if(part>.5){
        float cycle=pose.y+(part>2.5?2.48:0.)+mod(part,2.)*3.14159;
        float swing=cos(cycle)*pose.z;
        p.z+=.29*swing*weight;
        p.y+=(max(0.,sin(cycle))*.135*pose.z+mix(feet.x,feet.y,step(2.5,part)))*weight;
        p.z-=.075*max(0.,sin(cycle))*pose.z*sin(3.14159*weight);
    }
    p.y+=.015*cos(2.*pose.y)*pose.z*smoothstep(.08,.84,p.y);
    VERTEX=p;
    fur=COLOR.rgb*mix(vec3(1.),vec3(.92,.76,.63),yearling);
}
void fragment(){
    // Hair runs back along the ribs, down the shoulder and under the jaw.
    float sweep=.16+.44*smoothstep(-.63,.19,coat.z);
    vec2 uv=vec2(coat.z+abs(coat.x)*.64+coat.y*sweep,coat.y);
    vec4 wool=texture(fibre,uv*vec2(2.05,.64));
    vec4 lock=texture(fibre,uv*vec2(5.6,.91)+wool.ba*.043);
    float hair=clamp(.55+.38*wool.b+.37*lock.g+.17*lock.r,.55,1.4);
    float light=smoothstep(.18,1.2,coat.y+.17*(wool.b-.5));
    ALBEDO=fur*hair*mix(vec3(.66,.53,.44),vec3(1.15,1.08,.94),light);
    ROUGHNESS=.94;
}
