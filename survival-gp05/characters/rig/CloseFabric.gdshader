shader_type spatial;
#include "Fabric.gdshaderinc"
uniform bool sleeve;
varying vec3 local;
varying float row;

void vertex(){
	local=VERTEX;
	float y=VERTEX.y;
	float shift=sleeve?max(0.,y-.08)*.22:.06;
	vec2 radial=VERTEX.xz-vec2(0.,shift);
	row=sleeve?(y-.042)/.065:(y-.865)/.081;
	float width=loft;
	if(cut==DOWN)width+=.021*chamber(row)-.012;
	if(sleeve){
		// The glove socket stays fixed. The sleeve opens above the wrist.
		width*=.62*smoothstep(.035,.092,y);
		if(cut==FILM || cut==CAPE)width+=.01*smoothstep(.04,.08,y);
		VERTEX.xz+=radial*width/.073;
	}else{
		float hem=1.-smoothstep(.855,1.09,y);
		if(cut==FILM || cut==CAPE){
			width+=hem*(cut==FILM?.09:.124);
			VERTEX.z+=hem*.018;
			VERTEX.y-=hem*(cut==FILM?.115:.19);
		}
		VERTEX.xz+=radial*width/.215;
	}
}

void fragment(){
	float grain=sin(local.y*1520.)*sin((local.x+local.z)*1240.);
	float shade=COLOR.r*(.91+.047*grain);
	if(cut==FLEECE)shade*=weave(local.xy+local.z*.6);
	if(cut==DOWN){
		shade*=(.62+.50*chamber(row)+.21*sin(TAU*row))*smoothstep(-.2,.45,chamber(row));
	}
	if(sleeve){
		if(cut==BASE || cut==FLEECE){
			shade*=mix(.46+.1*sin(local.x*1280.),1.,smoothstep(.068,.071,local.y));
		}else if(cut==SHELL || cut==CAPE){
			shade*=mix(.43,1.,smoothstep(.053,.056,local.y));
		}
	}else if(cut==SHELL || cut==DOWN){
		shade*=mix(.12,1.,smoothstep(.004,.006,abs(local.x)));
	}else if(cut==CAPE){
		shade*=mix(1.8,1.,smoothstep(.003,.005,abs(local.y-.898)));
		shade*=mix(.48,1.,smoothstep(.002,.004,abs(local.y-.883)));
	}else if(cut==FILM){
		shade*=mix(1.25,1.,smoothstep(.009,.012,abs(local.x)));
		shade+=.13*sin(local.x*130.+local.y*58.);
	}
	ALBEDO=dye.rgb*shade;
	ROUGHNESS=finish();
}
