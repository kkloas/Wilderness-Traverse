uniform sampler2D drift_field : repeat_disable,filter_linear;
uniform vec2 drift_origin;
uniform vec2 drift_extent=vec2(1.);
uniform float snow_depth=0.;
float local_snow(vec2 p){
    if(snow_depth<=0.)return 0.;
    return snow_depth*(.12+textureLod(drift_field,(p-drift_origin)/drift_extent,0.).r);
}
