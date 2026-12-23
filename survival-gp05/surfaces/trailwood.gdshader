shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool upright=false;
uniform float seed=0.;
uniform vec3 half_size=vec3(0.);
uniform vec4 paint : source_color = vec4(0.);
uniform bool waymark=false;
uniform bool panel=false;
uniform bool sapwood=false;
uniform bool carved=false;
uniform sampler2D inscription : hint_default_black, repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 local;
varying vec3 face;
void vertex(){
    if(upright && half_size.y>0. && VERTEX.y>half_size.y*.99){
        vec2 tip=VERTEX.xz/half_size.xz;
        float check=1.-smoothstep(.0,.18,abs(tip.x-.25+.041*tip.y));
        VERTEX.y-=half_size.x*(.061*(1.+tip.x)+.029*sin(13.*tip.x+3.*tip.y)+.32*check);
    }
    if(carved){
        // Round off the corners and break the end grain along the split.
        vec2 edge=VERTEX.xz/half_size.xz;
        float tip=smoothstep(.24,.90,VERTEX.y);
        if(abs(edge.x)>.99 && abs(edge.y)>.99){
            VERTEX.xz-=sign(edge)*(.006+.003*sin(16.*VERTEX.y+edge.x));
        }
        VERTEX.x+=.004*sin(12.*VERTEX.y+edge.x*2.)+.006*tip;
        if(VERTEX.y>.84){
            VERTEX.y-=.047*smoothstep(.28,1.,edge.x)+.013*sin(5.*edge.x+edge.y);
            VERTEX.y-=.068*(1.-smoothstep(.01,.135,abs(edge.x+.34)));
        }
    }
    local=VERTEX;
    face=NORMAL;
}
void fragment(){
    vec2 xy=local.xy;
    vec3 dust=texture(grain,xy*3.68+seed).rgb;
    vec3 coarse=texture(grain,xy*.81+seed).rgb;
    vec3 base;
    float ridge;
    if(paint.a>.5){
        // Enamel goes chalky before flaking away. Water trails under the bolts.
        vec2 edge=half_size.xy-abs(xy);
        float exposed=1.-smoothstep(.001,.022,min(edge.x,edge.y));
        vec3 grit=texture(grain,xy*13.4).rgb;
        float wear=.31*dust.r+.53*grit.g+.16*coarse.b+.137*exposed;
        float run=0.;
        if(half_size.x>.7){
            vec2 d=vec2(abs(xy.x)-.57,xy.y-.31);
            float drip=abs(d.x+.006*(dust.r-.5));
            run=(1.-smoothstep(.002,.022,drip))*smoothstep(-.19,-.03,d.y)*(1.-smoothstep(.0,.017,d.y));
            run=max(run,1.-smoothstep(.015,.036,length(d)));
        }
        float bare=smoothstep(.665,.752,wear+.13*run);
        base=paint.rgb*(.51+.57*coarse.g+.32*dust.r+.12*grit.r);
        base=mix(base,vec3(.31,.28,.20),smoothstep(.52,.82,wear)*.37);
        base=mix(base,vec3(.091,.033,.013)*(.4+grit.r),max(.74*run,bare));
        ridge=.23*(grit.b-.5)-bare*.27;
    }else{
        // Follow the long fibres around a small pin knot, then break the
        // weathered surface into pale sapwood and narrow dark checks.
        vec2 wood=upright?vec2(local.y,local.x+local.z*.91):local.xy;
        vec2 k=(wood-vec2(.174,.023))*vec2(15.,38.);
        float ring=length(k);
        if(carved)ring=length(k+vec2(.24*k.y,.15*sin(3.*k.x)+.13*(dust.g-.5)));
        float twist=(1.-smoothstep(.35,2.68,ring))*k.y*.013;
        float t=wood.y+twist+.0028*sin(23.*wood.x)+.009*(coarse.g-.5)+.002*(dust.g-.5);
        vec3 grain1=texture(grain,vec2(wood.x*.25,t*9.3)+seed).rgb;
        vec3 grain2=texture(grain,vec2(wood.x*.89,t*27.)-seed).rgb;
        float bands=.48*grain1.r+.38*grain2.g+.14*dust.g;
        float checks=1.-smoothstep(.283,.40,bands);
        float knot=(1.-smoothstep(.22,1.,ring))*(.66+.28*sin(ring*26.));
        float cut=upright?abs(wood.y-.024-.004*grain1.b):abs(wood.y+.043+.003*grain1.b);
        float split=(1.-smoothstep(.0003,.002+fwidth(cut),cut))*smoothstep(upright?.56:.22,upright?.93:.38,abs(wood.x));
        float bleach=smoothstep(.3,.67,.36*coarse.b+.64*grain1.g);
        base=mix(vec3(.078,.037,.018),vec3(.315,.239,.163),smoothstep(.24,.69,bands));
        base=mix(base,vec3(.325,.285,.217)*(.58+.73*grain2.b),.62*bleach);
        base*=1.-max(max(.68*checks,knot),.87*split);
        if(upright){
            if(panel){
                // Rain bleaches the raised grain; long dark streaks gather below.
                float run=texture(grain,vec2(xy.x*9.6+seed,xy.y*.56)).b;
                float seam=abs(fract((xy.x+.026)*5.4+.005*dust.r)-.5);
                base=mix(base*.48,vec3(.237,.166,.11),.32*run);
                base*=.72+.48*run;
                base*=.98-.52*(1.-smoothstep(.002,.018,seam));
                base*=mix(.67,1.,smoothstep(-.35,.27,xy.y+.19*(coarse.r-.5)));
                base+=vec3(.113,.092,.059)*smoothstep(.687,.84,run+.19*(dust.g-.5));
            }
            if(sapwood){
                float sun=smoothstep(-.29,.058,local.y+.11*(coarse.b-.5));
                base=mix(base,vec3(.63,.499,.343)*(.64+.66*bands),sun*(.68+.19*bleach-.48*checks));
            }
            base*=.38+.62*smoothstep(-.54,.17,local.y);
            if(abs(face.y)>.6){
                float arc=length(local.xz+vec2(.11,-.03))+.006*dust.g;
                base*=.62+.22*sin(arc*511.);
            }
        }else if(waymark){
            float wear=smoothstep(.062,.086,abs(local.y)+.016*(dust.g-.5));
            base=mix(base*vec3(.48,.44,.41),vec3(.31,.238,.16),wear*grain1.r);
            float tip=abs(local.x)+.99*abs(local.y)+.024*(dust.b-.5);
            float stripe=smoothstep(.602,.612,tip)*(1.-smoothstep(.639,.644,tip));
            base=mix(base,vec3(.88,.439,.119),stripe*(.53+.44*smoothstep(.27,.51,bands)));
            if(abs(local.x)>.51)base=mix(base,vec3(.68,.414,.16),.63*smoothstep(.618,.665,tip));
        }
        ridge=(grain2.r-.5)*.61+(bands-.5)*.68-.31*checks;
        if(carved){
            base*=1.+.52*knot;
            float luma=dot(base,vec3(.3,.55,.15));
            float rain=smoothstep(.22,.72,grain1.r*.68+grain2.g*.32);
            base=mix(base,vec3(.89,.92,.91)*luma,.42+.37*rain)*(.52+.42*rain);
            base*=.24+.76*smoothstep(-.3,.081,local.y+.075*coarse.g);
            float fissure=abs(local.x+.044+.012*(local.y-.8)+.004*(grain1.b-.5));
            float opening=.005*smoothstep(.43,.86,local.y);
            base*=1.-.91*(1.-smoothstep(.0,opening+fwidth(fissure),fissure))*smoothstep(.26,.82,local.y);
            if(abs(face.z)>.95){
                // The same local mask reads left to right on both sides. Worn
                // pigment and the lip of the cut follow the post through light.
                vec2 uv=vec2(.5+local.x*face.z/.244,(.762-local.y)/.529);
                uv+=vec2(.008,.004)*(dust.rg-.5);
                float brush=texture(inscription,uv).r;
                float scuff=smoothstep(.26,.52,grain2.r*.55+dust.g*.45);
                float pigment=brush*(.38+.61*scuff)*(1.-.59*checks);
                vec3 oxide=vec3(.224,.026,.009)*(.39+.72*bands+.23*dust.b);
                base=mix(base,oxide,pigment);
                vec2 slope=vec2(dFdx(brush),dFdy(brush));
                base*=1.-.29*length(slope);
                NORMAL=normalize(NORMAL+vec3(slope*.36,0.));
            }
        }
    }
    vec3 across=upright?vec3(1.,0.,.91):vec3(0.,1.,0.);
    vec3 tangent=across-face*dot(face,across);
    NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*tangent*ridge);
    ALBEDO=base;
    ROUGHNESS=clamp(.93+.18*ridge,.79,1.);
    SPECULAR=.115;
}
