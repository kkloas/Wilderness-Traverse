const int BASE=0;
const int FLEECE=1;
const int DOWN=2;
const int SHELL=3;
const int FILM=4;
const int CAPE=5;
uniform int cut;
uniform float loft;
uniform vec4 dye : source_color;

// Rounded down chambers, pinched at their stitched edges.
float chamber(float row){
	return sqrt(max(0.0,1.0-pow(abs(fract(row)*2.0-1.0),2.0)));
}

float weave(vec2 p){
	vec2 wave=cos(p*1280.);
	return 1.0+.075*(wave.x+wave.y)*max(0.,1.-length(fwidth(p))*150.);
}

float finish(){
	if(cut==DOWN)return .48;
	if(cut==FLEECE)return .98;
	if(cut==FILM)return .24;
	if(cut==CAPE || cut==SHELL)return .61;
	return .85;
}
