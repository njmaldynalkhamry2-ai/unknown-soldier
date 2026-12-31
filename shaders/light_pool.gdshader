shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 glow_color : source_color=vec4(1.,.62,.26,1.);
void fragment(){
 vec2 q=UV*2.-1.;float r=length(q);
 float falloff=pow(max(0.,1.-r*r),2.8);
 ALBEDO=glow_color.rgb*.27;
 ALPHA=falloff*.64;
}
