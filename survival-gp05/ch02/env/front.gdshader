shader_type spatial;
render_mode unshaded,fog_disabled,depth_draw_never,depth_test_disabled,cull_disabled;
uniform sampler2D scene_depth : hint_depth_texture,repeat_disable,filter_nearest;
uniform sampler3D cloud : repeat_enable,filter_linear;
// front edge X, bank strength, horizontal 5% contrast distance, wind displacement
uniform vec4 front;
uniform float squall;
#include "res://surfaces/valley_clouds.gdshaderinc"
void vertex(){
    POSITION=vec4(VERTEX.xy,1.,1.);
}
#include "res://mobile/Display.gdshaderinc"
void fragment(){
    float z=textureLod(scene_depth,SCREEN_UV,0.).r;
    vec4 view=INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,z,1.);
    vec3 dir=normalize(mat3(INV_VIEW_MATRIX)*view.xyz);
    vec3 eye=CAMERA_POSITION_WORLD;
    float metric=length(view.xyz)/max(view.w,1.e-7);
    float limit=min(metric,265.);
    float trans=1.;
    vec3 radiance=vec3(0.);
    float noise_offset=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.005837))));
    float last=0.;
    vec3 drift=vec3(front.w*.66,0.,-front.w*.08);
    // World space sloping bank. More integration samples close to the walker.
    for(int i=0;i<18 && front.y>.001;i++){
        float s=float(i+1)/18.;
        float edge=limit*s*s;
        float step_length=edge-last;
        vec3 p=eye+dir*(last+(.41+.18*noise_offset)*step_length);
        last=edge;
        vec2 rel=p.xz-vec2(442.,-343.); float side=80.-length(rel*vec2(.65,.98));
        float rel_height=p.y-129.-front.x*25.+rel.x*.018;
        if(side < -22. || rel_height>53.){continue;}
        vec3 uv=(p-drift)*vec3(.008,.012,.008);
        float billow=textureLod(cloud,uv,0.).r;
        float fine=textureLod(cloud,uv*3.4+vec3(.2,.3,.17),0.).r;
        float cloudlet=.72*billow+.28*fine;
        float mask=smoothstep(-7.,7.,side+30.*(cloudlet-.5));
        float top=1.-smoothstep(7.,28.,rel_height-(billow-.5)*34.);
        float density=smoothstep(25.,41.,edge)*mask*top*front.y*(.005+.119*smoothstep(.22,.74,cloudlet));
        float opacity=1.-exp(-density*step_length);
        float light=textureLod(cloud,uv+vec3(-.052,.051,.04),0.).r;
        vec3 tint=mix(vec3(.739,.793,.867),vec3(.212,.271,.354),smoothstep(.18,.90,light*.76+.24*cloudlet));
        radiance+=trans*opacity*tint;
        trans*=1.-opacity;
        if(trans<.008){break;}
    }
    vec2 ridge=vec2(167.,233.)+smoothstep(490.,700.,eye.x)*16.;
    vec2 alt=mix(vec2(127.,145.),ridge,smoothstep(350.,448.,eye.x));
    valley_clouds(eye,dir,metric,noise_offset,drift,alt,radiance,trans);
    // B/C targets include every surface, the flags and the sky. Keep feet visible looking down.
    float near_clear=min(1.20,front.z*.52)+.89*smoothstep(.48,.97,-dir.y);
    float travel=max(0.,metric-near_clear)/max(.48,front.z-near_clear);
    float tau=2.995732*travel*travel;
    float dense=1.-exp(-tau*squall);
    vec3 here=(eye-drift+dir*min(metric,3.5))*.035;
    float eddy=textureLod(cloud,here,0.).r;
    vec3 wash=mix(vec3(.363,.439,.536),vec3(.677,.72,.769),eddy);
    radiance=mix(radiance,wash,dense);
    float opacity=1.-trans*(1.-dense);
    ALBEDO=display_rgb(radiance/max(.00001,opacity));
    ALPHA=opacity;
}

