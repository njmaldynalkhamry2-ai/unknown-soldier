shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(.18,.32,.40,1.);
uniform vec4 sky_top : source_color = vec4(.35,.57,.78,1.);
uniform vec4 sky_horizon : source_color = vec4(.7,.78,.82,1.);
uniform float night = 0.;
uniform float rain = 0.;
uniform float offset = 0.;
varying vec3 wp;
varying vec3 wn;
float hash(vec2 p){return fract(sin(dot(p,vec2(124.7,317.9)))*43758.5453);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
  vec3 n=normalize(wn);
  vec2 uv=vec2(abs(n.x)>.55?wp.z:wp.x,wp.y-3.8);
  vec2 cell=uv/vec2(2.1,3.1);
  vec2 id=floor(cell);
  vec2 f=fract(cell);
  float r=hash(id+vec2(offset+floor(wp.x*.083)+floor(wp.z*.087),0.));
  float mullion=1.-smoothstep(.015,.035,min(f.x,1.-f.x));
  float transom=1.-smoothstep(.015,.045,min(f.y,1.-f.y));
  float column=1.-smoothstep(.025,.048,abs(f.x-.5));
  float slab=smoothstep(.72,.76,f.y);
  float blind=step(.72,r)*smoothstep(.42,.45,f.y);
  vec3 view_world=normalize(CAMERA_POSITION_WORLD-wp);
  vec3 reflected=reflect(-view_world,n);
  float elevation=clamp(reflected.y*.85+.28,0.,1.);
  vec3 reflection=mix(sky_horizon.rgb,sky_top.rgb,elevation);
  // Stylized reflected distant skyline; physical environment specular also remains active.
  float az=atan(reflected.z,reflected.x);
  float b=floor(az*16.);
  float skyline=.02+hash(vec2(b,17.))*.25;
  float silhouette=1.-smoothstep(skyline-.012,skyline+.012,reflected.y);
  float facade_gap=step(.14,fract(az*16.));
  reflection=mix(reflection,reflection*.37+tint.rgb*.23,silhouette*facade_gap*.63);
  float fres=pow(1.-max(dot(n,view_world),0.),3.);
  vec3 glass=mix(tint.rgb*(.68+r*.40),reflection,.23+fres*.34);
  glass=mix(glass,glass*.38+vec3(.045),blind*.42);
  vec3 frame=vec3(.044,.057,.065);
  vec3 panel=mix(glass,frame,max(max(mullion,transom),max(column*.65,slab*.62)));
  float pane=(1.-max(max(mullion,transom),max(column,slab)))*smoothstep(.06,.11,f.y);
  float occupied=step(.68,r);
  vec3 warm=mix(vec3(1.,.69,.38),vec3(.73,.85,1.),step(.88,r));
  // A dim inset beneath the upper slab gives the illuminated interior depth.
  float room=smoothstep(.05,.14,f.x)*(1.-smoothstep(.9,.98,f.x))*(.42+.58*smoothstep(.1,.6,f.y));
  ALBEDO=mix(panel,panel*.4+warm*.15,night*occupied*pane);
  METALLIC=.20;
  ROUGHNESS=mix(.16+.12*r,.11,rain);
  SPECULAR=.58;
  EMISSION=night*occupied*pane*warm*room*(.65+r*.9);
}
