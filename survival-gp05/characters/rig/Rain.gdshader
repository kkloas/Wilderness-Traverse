shader_type spatial;
render_mode cull_disabled,depth_draw_always;
uniform bool thin;
uniform bool hood;
uniform float swing;
varying vec3 panel;

void vertex(){
	panel=VERTEX;
	if(!hood){
		float hem=pow(1.-UV.y,2.);
		VERTEX.z+=hem*swing*VERTEX.x*.18;
		VERTEX.y+=hem*abs(swing)*.014;
	}
}

void fragment(){
	vec3 p=panel;
	float x=abs(p.x);
	float seam=min(UV.x,1.-UV.x);
	float rim=hood?1.-smoothstep(.008,.014,seam):1.-smoothstep(.013,.016,UV.y);
	float creases=sin(125.*p.x+5.*sin(21.*p.y)+p.z*11.)*.032+sin(278.*p.x+p.y*41.)*.013;
	vec3 col=thin?vec3(.32,.60,.73):vec3(.072,.146,.099);
	float alpha=thin?.52:1.;
	if(!FRONT_FACING)col*=.61;
	if(thin){
		float glint=pow(1.-abs(dot(NORMAL,VIEW)),2.);
		col+=vec3(.26,.31,.34)*glint;
		alpha+=glint*.31+creases;
		if(!hood && p.z>.15){
			if(x<.017)alpha+=.19;
			if(length(vec2(p.x,mod(p.y,.1)-.05))<.005)col=vec3(.94);
		}
		col*=1.+rim*.45+creases*1.7;
	}else{
		vec3 trim=vec3(.022,.041,.04);
		float yoke=smoothstep(1.314,1.323,p.y+.32*x);
		if(!hood){
			col=mix(col,vec3(.039,.082,.067),yoke);
			if(abs(p.y+.32*x-1.317)<.004)col=vec3(.32,.44,.41);
			if(p.z>.21){
				// Storm flap, topstitched pouch, snaps and visibility tape.
				float flap=max(x-.131,abs(p.y-1.125)-.083);
				if(flap<.003)col=trim;
				if(flap<0.)col=vec3(.052,.11,.086);
				if(x<.136 && abs(p.y-1.186)<.026)col=vec3(.094,.183,.128);
				if(x<.134 && abs(p.y-1.16)<.004)col=trim;
				if(length(vec2(x-.106,p.y-1.182))<.006)col=vec3(.36,.4,.34);
				if(x<.022 && p.y>1.332)col=trim;
				if(x<.007 && p.y>1.34 && p.y<1.38)col=vec3(.91,.31,.047);
			}
			if(abs(UV.y-.062)<.005)col=vec3(.28,.41,.37);
			if(abs(UV.y-.038)<.003)col=trim;
		}
		col=mix(col,trim,rim);
		col*=1.+creases;
	}
	ALBEDO=col;
	ROUGHNESS=(thin?.27:.58)+creases;
	ALPHA=clamp(alpha,0.,1.);
}
