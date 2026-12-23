const float CLOUD_Y=415.;
uniform vec3 sun_dir=vec3(.570,.423,.704);
float coverage(vec2 at){
    vec4 f=textureLod(field,at*.00169+vec2(.29,.184),0.);
    // Broad cells carry a finer broken rim through both the sky and sunlight.
    return .67*f.a+.23*f.b+.10*textureLod(field,at*.0057+vec2(.036,.38),0.).a;
}
float cloud_shade(vec3 p){
    vec2 at=p.xz+(CLOUD_Y-p.y)*sun_dir.xz/max(.25,sun_dir.y)-vec2(weather_state.w,0.);
    float cover=weather_state.x;
    float shadow=smoothstep(.372,.627,coverage(at)+.19*(cover-.32));
    float gaps=smoothstep(.17,.53,cover)*(1.-smoothstep(.53,.87,cover));
    return 1.-(.35-.25*cover+.19*gaps)*shadow;
}
