const float CLOUD_Y=415.;
uniform vec3 sun_dir=vec3(.570,.423,.704);
float coverage(vec2 at){
    vec4 f=textureLod(field,at*.00169+vec2(.29,.184),0.);
    return .77*f.a+.23*f.b;
}
