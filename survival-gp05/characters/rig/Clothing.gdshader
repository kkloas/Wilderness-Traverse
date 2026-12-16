shader_type spatial;
#include "Fabric.gdshaderinc"
uniform sampler2D base : source_color,filter_linear_mipmap_anisotropic;
uniform sampler2D detail : hint_normal,filter_linear_mipmap;
uniform sampler2D pattern : filter_nearest,repeat_disable;
uniform bool full_body;
uniform float load_size;
uniform bool holding;
varying vec3 bind_pos;
varying float sleeve;
varying float row;

void vertex(){
	bind_pos=vec3(0.);
	sleeve=0.;
	row=0.;
	if(full_body){
		vec3 p=texelFetch(pattern,ivec2(VERTEX_ID%256,VERTEX_ID/256),0).xyz;
		bind_pos=p;
		float x=abs(p.x);
		float armpit=.085*(1.-smoothstep(1.06,1.3,p.y));
		sleeve=smoothstep(.18+armpit,.242+armpit,x);
		float torso=(1.-sleeve)*smoothstep(-.085,.024,p.z);
		float fit=(sleeve+torso)*smoothstep(.745,.862,p.y)*(1.-smoothstep(1.36,1.50,p.y))*(1.-COLOR.g);
		// Measure along the sleeve rather than across the forearm.
		row=mix((p.y-.863-.014*cos(15.*p.x))/.081,(p.y*.83-x*.56-.487)/.073,sleeve);
		float thickness=loft*(1.-.28*smoothstep(1.24,1.43,p.y));
		if(cut==DOWN) thickness+=.021*chamber(row)-.012;
		vec2 trunk=vec2(p.x/.186,(p.z-.056)/.176);
		vec2 arm=vec2(sign(p.x)*(x-.252+.67*(min(p.y,1.355)-1.32)),p.z-.035+.088*(p.y-1.32))/.098;
		arm/=max(1.,length(arm));
		// The skinned vertices use the Trek skeleton's centimetre units.
		VERTEX.xz+=100.*fit*thickness*mix(trunk,arm,sleeve);
		VERTEX.y+=100.*fit*thickness*(smoothstep(1.32,1.45,p.y)-.85*(1.-smoothstep(.9,1.07,p.y)));
		// Collapse the unused shell hood into the neckline of the pullover.
		if(cut==BASE || cut==FLEECE){
			float hood=smoothstep(1.41,1.56,p.y)*(1.-smoothstep(1.56,1.61,p.y))*(1.-smoothstep(.135,.19,x));
			hood*=smoothstep(-.061,.012,p.z);
			VERTEX.y-=8.*hood;
			VERTEX.xz-=vec2(p.x,p.z-.066)*20.*hood;
		}
	}
	VERTEX.z-=COLOR.b*0.027*(load_size-0.7);
}
void fragment(){
	if(holding && COLOR.g>.48)discard;
	vec3 raw=texture(base,UV).rgb;
	float shell=COLOR.r*smoothstep(.014,.08,raw.r-raw.g*1.55);
	vec3 cloth=dye.rgb*(.042+raw.r*1.82);
	float x=abs(bind_pos.x);
	float y=bind_pos.y;
	float front=smoothstep(.126,.17,bind_pos.z);
	float puff=chamber(row);
	if(cut==DOWN){
		float light=.68+.44*puff+.19*sin(6.283185*row);
		light*=.49+.51*smoothstep(.0,.4,puff);
		cloth=mix(cloth,dye.rgb,.24)*light;
		cloth*=1.-.38*(1.-smoothstep(.006,.011,abs(y-.898)));
	}else if(cut==FLEECE || cut==BASE){
		// Matte knit and a short placket in place of the shell's full zip.
		float knit=weave(bind_pos.xy+bind_pos.z*.4);
		float panel=smoothstep(1.295,1.3,y+.15*x);
		if(cut==BASE)panel=smoothstep(.15,.156,x+.45*(y-1.23));
		cloth=mix(cloth,dye.rgb,.49)*knit*(1.-panel*.5);
		float hem=1.-smoothstep(.902,.908,y);
		cloth*=1.-.40*hem;
		float placket=(1.-smoothstep(.011,.018,x))*front;
		float pocket=smoothstep(.076,.1,x)*(1.-smoothstep(.145,.166,x))*front;
		float knit_front=max(placket*(1.-smoothstep(1.21,1.26,y)),pocket*(1.-smoothstep(1.14,1.2,y)))*smoothstep(.878,.902,y);
		shell=max(shell,knit_front);
		cloth=mix(cloth,dye.rgb*.88*knit,knit_front);
		if(cut==FLEECE){
			vec2 q=abs(bind_pos.xy-vec2(.078,1.242));
			float patch=max(q.x-.044,q.y-.055);
			cloth*=1.-front*.55*(1.-smoothstep(0.,.002,patch));
			cloth+=vec3(.42,.19,.043)*front*(1.-smoothstep(.003,.005,q.x))*(1.-smoothstep(.004,.008,abs(y-1.277)));
		}
	}else if(cut==SHELL){
		cloth*=1.-.28*sleeve*smoothstep(1.296,1.302,y);
	}
	vec3 col=mix(raw,cloth,shell);
	col=mix(col,vec3(.015,.022,.024)*(.38+raw.r*1.5),smoothstep(.12,.65,COLOR.g));
	col=mix(col,col*vec3(1.65,1.82,1.4)+vec3(.012,.016,.009),COLOR.b);
	// The fitted skin reserves inverse vertex alpha for the exposed face.
	float face=1.0-COLOR.a;
	col=mix(col,vec3(.034,.019,.014)+col*vec3(.82,1.02,1.18),face);
	ALBEDO=col;
	NORMAL_MAP=texture(detail,UV).rgb;
	NORMAL_MAP_DEPTH=mix(.93,.36,face);
	ROUGHNESS=mix(.82,finish(),shell*(1.-smoothstep(.12,.65,COLOR.g)));
	if(cut==DOWN){
		NORMAL=normalize(NORMAL+VIEW_MATRIX[1].xyz*(fract(row)-.5)*.65*shell);
		NORMAL_MAP_DEPTH*=1.-.58*shell;
	}
	if(cut==BASE || cut==FLEECE)NORMAL_MAP_DEPTH*=1.-.47*shell;
}
