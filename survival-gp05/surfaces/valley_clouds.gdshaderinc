uniform vec3 deck; // cover, daylight strength, dusk
void valley_clouds(vec3 eye,vec3 dir,float metric,float noise_offset,vec3 drift,
                   vec2 altitude,inout vec3 radiance,inout float trans){
    // A valley inversion under the divide on clear days. In broken
    // weather the top reaches the saddle. Integrate to the first opaque
    // surface so trees, stones and the summit cut into the same layer.
    float cover=smoothstep(.26,.82,deck.x);
    float height=mix(altitude.x,altitude.y,cover);
    float end_ray=min(metric,521.);
    float base=height-59.;
    float top=height+54.;
    float slope=abs(dir.y)>.0001 ? dir.y : .0001;
    vec2 bounds=(vec2(base,top)-eye.y)/slope;
    float near_ray=max(14.,min(bounds.x,bounds.y));
    float far_ray=min(end_ray,max(bounds.x,bounds.y));
    if(deck.y>.001 && far_ray>near_ray){
        float step_size=(far_ray-near_ray)/20.;
        for(int j=0;j<20;j++){
            float d=near_ray+(float(j)+.31+.38*noise_offset)*step_size;
            vec3 p=eye+dir*d;
            vec3 uv=(p-drift)*vec3(.0033,.0058,.0033);
            float puff=textureLod(cloud,uv,0.).r;
            float body=puff*.73+.27*textureLod(cloud,uv*3.27,0.).r;
            // Shear lifts the leading wisps over the saddle. The air near
            // the ground travels more slowly than the diffuse upper layer.
            float roll=(puff-.5)*.32+(body-.5)*.19;
            float lift=(p.y-height)*.0108-roll*(.46+.54*cover);
            float rho=smoothstep(.475,.703,body-abs(lift)*.61+.046*cover);
            // A second wisp catches the high shoulder above the inversion.
            float rim=1.-smoothstep(.37,1.17,length((p.xz-vec2(1013.,-912.))/vec2(89.,54.)));
            float crest=rim*cover*smoothstep(77.,121.,d)*(1.-smoothstep(.13,.29,abs(lift-.25)));
            if(rho+crest<.005){continue;}
            float detail=textureLod(cloud,uv*8.1,0.).r;
            rho*=smoothstep(.21,.67,body+.51*(detail-.5));
            float stream=smoothstep(.52,.73,body+.25*(detail-.5))*(1.-smoothstep(.04,.18,abs(lift-.23)));
            rho+=.34*stream*cover;
            rho*=(1.-smoothstep(.26,.54,abs(lift)))*smoothstep(23.,83.,d)*(1.-smoothstep(380.,518.,d))*deck.y;
            // On the open stone ramp, keep the cloud at the outer rim.
            // Its wisps enter from the side, leaving breaks over the foreground.
            vec2 slope_pos=(p.xz-vec2(1048.,-865.))/vec2(99.,106.);
            float gap=1.-smoothstep(.46,1.19,length(slope_pos)+.40*(detail-.5));
            rho*=1.-.91*gap*(1.-smoothstep(78.,151.,d));
            rho+=crest*deck.y*(.38+.82*smoothstep(.27,.69,body+.58*(detail-.5)));
            float lit=textureLod(cloud,uv+vec3(.031,.066,.042),0.).r;
            float sun=clamp(.35+1.84*(puff-lit)+lift+.18*detail,0.,1.);
            vec3 light=mix(vec3(.24,.33,.46),vec3(.875,.905,.965),sun);
            light=mix(light,vec3(.59,.68,.79),cover*.48);
            light*=mix(vec3(1.),vec3(1.02,.74,.61),deck.z*sun);
            float opacity=1.-exp(-.043*rho*step_size);
            radiance+=trans*opacity*light;
            trans*=1.-opacity;
            if(trans<.01){break;}
        }
    }
}
