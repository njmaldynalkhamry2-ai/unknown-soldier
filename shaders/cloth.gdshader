shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float roughness : hint_range(0,1) = .78;
uniform float metallic : hint_range(0,1) = .0;
uniform float detail_strength : hint_range(0,1) = .12;
uniform bool camouflage = false;
uniform bool scarf = false;
varying vec3 local_pos;
float hash(vec3 p){p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}
float noise3(vec3 p){
 vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(hash(i),hash(i+vec3(1,0,0)),f.x),mix(hash(i+vec3(0,1,0)),hash(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(hash(i+vec3(0,0,1)),hash(i+vec3(1,0,1)),f.x),mix(hash(i+vec3(0,1,1)),hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex(){local_pos=VERTEX;}
void fragment(){
 float weave=sin(local_pos.x*660.)*sin(local_pos.y*660.)*sin(local_pos.z*660.);
 float speck=hash(floor(local_pos*280.));
 vec3 color=COLOR.rgb;
 if(camouflage){
   float f=noise3(local_pos*vec3(11.,9.,12.))*.76+noise3(local_pos*27.+vec3(13.,7.,9.))*.24;
   vec3 pattern=scarf?vec3(.095,.065,.036):vec3(.052,.078,.040);
   pattern=mix(pattern,scarf?vec3(.22,.15,.075):vec3(.154,.132,.079),smoothstep(.35,.38,f));
   pattern=mix(pattern,scarf?vec3(.39,.29,.16):vec3(.255,.22,.13),smoothstep(.49,.52,f));
   pattern=mix(pattern,vec3(.39,.33,.19),smoothstep(.61,.64,f));
   color=mix(color,pattern,.80);
 }
 ALBEDO=color*(1.+detail_strength*(weave*.5+(speck-.5)*.5));
 ROUGHNESS=clamp(roughness+(speck-.5)*.09,.09,1.);
 METALLIC=metallic;
 SPECULAR=.36;
}
