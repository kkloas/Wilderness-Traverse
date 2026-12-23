shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D lichen : source_color, repeat_enable, filter_linear_mipmap;
uniform float season_tint = 0.;
varying vec3 local;
varying vec3 world_normal;

const int LEAF=1, FRUIT=2, CAP=3, GILL=4, ROCK=5, WATER=6;
const int CLOTH=7, TAPE=8, TIN=9, FILM=10;

void vertex(){
	local=VERTEX;
	world_normal=MODEL_NORMAL_MATRIX*NORMAL;
	COLOR.rgb=pow(COLOR.rgb,vec3(2.2));
}

float stripe(float d,float w){
	float blur=max(.0001,fwidth(d));
	return 1.-smoothstep(w-blur,w+blur,abs(d));
}

void fragment(){
	int slot=int(UV2.x+.5);
	vec3 base=COLOR.rgb;
	vec2 p=local.xz+local.y*vec2(.47,.78);
	vec3 grit=texture(grain,p*4.7).rgb;
	vec3 broad=texture(grain,p*.85).rgb;
	vec3 n=faceforward(NORMAL,-VIEW,NORMAL);
	float gloss=.28;
	float rough=.82;
	float metal=0.;
	float x=UV.x;
	float t=UV.y;
	float fleck=grit.g-.5;
	float v=clamp(.99+fleck*.43+.44*(broad.g-.5),.63,1.36);
	if(slot==LEAF){
		float vein=stripe(x,.042)+.38*stripe(fract(t*6.-abs(x)*.53)-.5,.036);
		base*=v*(.82+.25*t+.39*vein);
		base=mix(base,base*vec3(1.57,.79,.65),smoothstep(-1.,0.,season_tint)*.75);
		BACKLIGHT=base*.24;
	} else if(slot==FRUIT){
		vec2 lobes=vec2(x*10.-6.46*t,t*28.6);
		base*=.88+.19*cos(lobes.x+2.85)-.16*cos(lobes.y);
		rough=.49+.22*fleck;
	} else if(slot==CAP){
		base*=v*(1.+.09*sin(atan(t,x)*68.)*smoothstep(.77,1.,length(UV)));
		rough=.43+.23*fleck;
	} else if(slot==GILL){
		base*=v;
	} else if(slot==ROCK){
		// Project the lichen on three axes so it cannot streak down a cut face.
		vec3 weight=pow(abs(normalize(cross(dFdx(local),dFdy(local)))),vec3(3.));
		weight/=max(.001,weight.x+weight.y+weight.z);
		vec3 granite=texture(lichen,local.zy*1.23).rgb*weight.x
			+texture(lichen,local.xz*1.23).rgb*weight.y
			+texture(lichen,local.xy*1.23).rgb*weight.z;
		float moss=smoothstep(.535,.69,broad.g*.56+grit.g*.44+.07*world_normal.y);
		base=mix(base*(.23+granite*2.72),vec3(.086,.121,.038)*v,moss*.87);
		base*=.47+UV2.y*.6;
		n=normalize(n+.32*(grit-.5));
		rough=.33+UV2.y*.38;
	} else if(slot==WATER){
		// Ripple trains widen beyond the narrow wet lip and break over stones.
		float ripple=texture(grain,vec2(x*.23,t*2.2-TIME*.42)).g;
		float glint=sin(t*95.-TIME*11.+ripple*8.+x*2.+9.*fleck);
		float pool=smoothstep(.19,.35,t);
		float foam=exp(-abs(t-.215)*30.)+.32*(1.-pool);
		float bank=smoothstep(.53,1.,abs(x));
		base=mix(vec3(.034,.113,.112),vec3(.099,.115,.089)*v,bank);
		base+=vec3(.17,.30,.32)*(.53+.38*glint+.51*fleck)*(1.-pool*.55);
		base=mix(base,vec3(.68,.83,.81),clamp((foam+.42*bank)*smoothstep(.31,.76,ripple+glint*.21),0.,1.));
		base+=vec3(.46,.61,.66)*smoothstep(.89,1.,glint)*smoothstep(.46,.72,ripple);
		n=normalize(n+vec3(.05*glint,.16*(ripple-.5),.03*fleck));
		rough=.18;
		gloss=.55;
	} else if(slot==CLOTH || slot==TAPE){
		vec2 threads=p*97.;
		float fade=1.-smoothstep(.17,.48,length(fwidth(threads)));
		vec2 warp=abs(fract(threads)-.5);
		float weave=smoothstep(.40,.49,max(warp.x,warp.y));
		base*=v*(1.-weave*.16*fade);
		base=mix(base,vec3(.19,.132,.078),smoothstep(.61,.77,broad.g*.6+.4*grit.b)*.37);
		if(slot==TAPE)base*=.81+.23*smoothstep(.3,.48,abs(x-.5));
		n=normalize(n+.115*(grit-.5));
		rough=.72+.24*fleck;
	} else if(slot==TIN){
		if(UV2.y>.5){
			float band=t+.026*sin(2.*x);
			base=mix(base,vec3(.034,.12,.25),smoothstep(-.014,-.012,band));
			base=mix(base,vec3(.92,.79,.51),stripe(band,.006)+stripe(band-.012,.001));
			base=mix(base,vec3(.96,.25,.026),stripe(t+.046,.006));
			metal=.27;
		}else{
			metal=.67;
		}
		base*=v;
		rough=.27+.21*fleck;
	} else if(slot==FILM){
		float edge=min(t,1.-t);
		float print_line=t+x*.13;
		base=mix(base,vec3(.12,.033,.015),stripe(print_line-.56,.12));
		base=mix(base,vec3(.97,.81,.46),stripe(print_line-.56,.065)+stripe(print_line-.736,.013));
		base=mix(base,vec3(.97,.94,.83),stripe(t-.18,.007)+stripe(t-.203,.006));
		if(edge<.115){
			base=vec3(.63,.65,.62)*(.87+.13*cos(x*43.));
			metal=.49;
		}
		base*=v;
		n=normalize(n+.19*(grit-.5));
		rough=.39+.21*fleck;
	}
	if(season_tint>0. && (slot==ROCK || slot==LEAF || slot==CLOTH)){
		float frost=smoothstep(.62,.98,world_normal.y+.45*fleck+.32*(broad.g-.5));
		float cover=slot==CLOTH?.22:(slot==LEAF?.38:.73);
		if(slot==LEAF)base=mix(base,vec3(dot(base,vec3(.29,.58,.13))),.76);
		base=mix(base,vec3(.56,.61,.66)*v,cover*frost);
	}
	NORMAL=n;
	ALBEDO=base;
	METALLIC=metal;
	SPECULAR=gloss;
	ROUGHNESS=rough;
}
