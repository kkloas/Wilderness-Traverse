// The mobile GLES path receives linear colours from our procedural terrain.
// Desktop, Vulkan and source_color texture samples already have their own transfer.
global uniform bool handheld_output;

vec3 display_rgb(vec3 value) {
    if(!handheld_output || !OUTPUT_IS_SRGB)return value;
    vec3 rgb=max(value,vec3(0.));
    vec3 root=sqrt(rgb);
    return min(12.92*rgb,root*(1.12-.12*root));
}

vec3 highland_rgb(vec3 rgb) {
    if(!handheld_output || !OUTPUT_IS_SRGB)return rgb;
    return display_rgb(rgb)*mix(.81,.72,smoothstep(.08,.58,max(rgb.r,max(rgb.g,rgb.b))));
}
