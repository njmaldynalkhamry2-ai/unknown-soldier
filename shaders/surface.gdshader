shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 base_color : source_color = vec4(.5,.4,.3,1.);
uniform vec4 accent_color : source_color = vec4(.34,.28,.21,1.);
uniform int pattern = 0; // 0 plaster, 1 ashlar, 2 asphalt, 3 metal, 4 pavers, 5 glass
uniform float grain = .30;
uniform float roughness = .86;
uniform float metallic = 0.0;
uniform float wetness : hint_range(0.,1.) = 0.;
// Static light field calculated from the actual lamp heads. Local spots are additive.
uniform sampler2D street_lightmap : filter_linear, repeat_disable;
uniform float street_night = 0.;
uniform float street_ground_gain = 0.;
varying vec3 wp;
varying vec3 wn;
float hash(vec3 p) {
 p = fract(p * .1031); p += dot(p, p.yzx + 33.33); return fract((p.x + p.y) * p.z);
}
float n3(vec3 p) {
 vec3 i=floor(p), f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() { wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; wn=normalize(MODEL_NORMAL_MATRIX*NORMAL); }
void fragment() {
 float v=n3(wp*4.0)*.65 + n3(wp*24.0)*.35;
 float micro=n3(wp*86.0);
 vec3 col=mix(base_color.rgb,accent_color.rgb,clamp(v*grain,0.,1.));
 float seams=0.;
 if(pattern==1 || pattern==4) {
   vec2 uv = pattern==4 ? wp.xz : vec2(abs(wn.x)>.5?wp.z:wp.x, wp.y);
   vec2 cell_size = pattern==1? vec2(.59,.29):vec2(.85,.65);
   vec2 coord=uv/cell_size; coord.x+=mod(floor(coord.y),2.)*.5;
   vec2 jitter=(vec2(n3(wp*12.),n3(wp*9.+7.))-.5)*.052;
   vec2 fr=fract(coord+jitter);
   float edge=min(min(fr.x,1.-fr.x),min(fr.y,1.-fr.y));
   seams=1.-smoothstep(.022,.058,edge);
   float tile=hash(vec3(floor(coord),float(pattern)));
   col=mix(base_color.rgb,accent_color.rgb,tile*.53+v*.10);
   col=mix(col,accent_color.rgb*.60,seams*.75);
 } else if(pattern==2) {
   float aggregate=hash(floor(wp*185.));
   float patch=smoothstep(.57,.77,n3(wp*.65));
   col=mix(col,accent_color.rgb,patch*.25+micro*.18);
   col=col*(.88+aggregate*.20);
   float fissure=abs(n3(wp*2.1)-.5);
   float crack=(1.-smoothstep(.009,.026,fissure))*smoothstep(.63,.86,n3(wp*.35+4.));
   col=mix(col,accent_color.rgb*.55,crack*.45); 
 } else if(pattern==3) {
   col=mix(col, accent_color.rgb, smoothstep(.54,.81,n3(wp*2.0))*.45);
 } else if(pattern==5) {
   float bands=n3(vec3(wp.x*.24,wp.y*.07,wp.z*.24));
   col=mix(base_color.rgb,accent_color.rgb,bands*.5);
 }
 ALBEDO=col*(.93+micro*.13)*(1.-wetness*.18);
 ROUGHNESS=mix(clamp(roughness+seams*.12+(micro-.5)*.11,.04,1.),.22,wetness);
 METALLIC=metallic;
 SPECULAR=.45;
 if (street_night > .5 && street_ground_gain > 0.) {
   vec2 luv = (wp.xz + vec2(64.0)) / 128.0;
   float ground = (1.0-smoothstep(.15,.65,wp.y)) * max(0., wn.y);
   float lit = texture(street_lightmap, clamp(luv,vec2(0.),vec2(1.))).r * ground;
   // Warm reflected light preserves asphalt/stone texture and road markings.
   EMISSION = ALBEDO * vec3(1.0,.78,.52) * lit * street_ground_gain;
 }
}
