extends Node3D
## Uses the project's original exported GLB skin and blends procedural poses.
const HeroModel=preload("res://assets/hero.glb")
const GuardModel=preload("res://assets/guard.glb")
const Cloth=preload("res://shaders/cloth.gdshader")
static var skin_materials:Dictionary={}
var skeleton:Skeleton3D
var model:Node3D
var phase:=0.0
var blend:=0.0
var crouch_blend:=0.0
var aim_blend:=0.0
var air_blend:=0.0
var last_vertical:=0.0
var hurt:=0.0
var bone_ids:Dictionary={}
var initial_rot:Dictionary={}
var initial_pos:Dictionary={}
var dead:=false
var height_factor:=1.0

func configure(enemy:bool)->void:
	model=(GuardModel if enemy else HeroModel).instantiate()
	add_child(model)
	skeleton=find_skeleton(model)
	if skeleton:
		for i in range(skeleton.get_bone_count()):
			var n:=skeleton.get_bone_name(i)
			bone_ids[n]=i
			initial_rot[n]=skeleton.get_bone_pose_rotation(i)
			initial_pos[n]=skeleton.get_bone_pose_position(i)
	apply_materials(model,enemy)

func find_skeleton(n:Node)->Skeleton3D:
	if n is Skeleton3D:return n
	for child in n.get_children():
		var s:=find_skeleton(child)
		if s:return s
	return null

func apply_materials(node:Node,enemy:bool)->void:
	if node is MeshInstance3D:
		var mi:=node as MeshInstance3D
		if mi.mesh:
			for i in range(mi.mesh.get_surface_count()):
				var old:=mi.mesh.surface_get_material(i)
				var name_:String=old.resource_name if old else "fabric"
				var key:=str(enemy)+name_
				if not skin_materials.has(key):
					var m:=ShaderMaterial.new();m.shader=Cloth
					m.set_shader_parameter("roughness",.30 if "lens" in name_ else (.51 if "helmet" in name_ else (.48 if "boot" in name_ else .84)))
					m.set_shader_parameter("metallic",.18 if "lens" in name_ or "metal" in name_ else .0)
					m.set_shader_parameter("detail_strength",.025 if "skin" in name_ or "lens" in name_ or "eye" in name_ else .11)
					m.set_shader_parameter("camouflage",not enemy and ("camo" in name_ or "wrap" in name_))
					m.set_shader_parameter("scarf","wrap" in name_)
					skin_materials[key]=m
				mi.set_surface_override_material(i,skin_materials[key])
	for c in node.get_children():apply_materials(c,enemy)

func rot(name_:String,angle:float,axis:Vector3=Vector3.RIGHT)->void:
	if not skeleton or not bone_ids.has(name_):return
	var i:int=bone_ids[name_]
	# Rotate around model-space X via inverse rest basis, preserving the GLB rest orientation.
	var basis:=skeleton.get_bone_global_rest(i).basis
	var local_axis:Vector3=(basis.inverse()*axis).normalized()
	skeleton.set_bone_pose_rotation(i,initial_rot[name_]*Quaternion(local_axis,angle))

func motion(delta:float,speed:float,running:bool,crouching:bool,aim:bool,grounded:bool=true)->void:
	if dead:return
	var target:=clampf(speed/(5.2 if running else 3.2),0.,1.)
	blend=lerpf(blend,target,minf(1.,delta*9.))
	crouch_blend=lerpf(crouch_blend,1. if crouching else 0.,minf(1.,delta*9.))
	aim_blend=lerpf(aim_blend,1. if aim else 0.,minf(1.,delta*12.))
	phase+=delta*(10.8 if running else 7.6)*maxf(.16,blend)
	air_blend=lerpf(air_blend,0. if grounded else 1.,minf(1.,delta*10.))
	var c:=crouch_blend
	var movement:=blend*(.64 if running else .43)*(1.-c*.40)
	var wave:=sin(phase)
	var bounce:=absf(cos(phase))*.025*blend
	if not grounded:bounce=.01
	model.position.y=lerpf(model.position.y,-.23*c+bounce,delta*12.)
	rot("body",-.075*blend-.17*c+.10*air_blend)
	rot("pelvis",sin(phase)*.035*blend,Vector3.UP)
	rot("head",.09*blend+.12*c)
	for side in ["L","R"]:
		var s:float=1. if side=="L" else -1.
		var w:=wave*s
		rot("thigh"+side,w*movement-.46*c+(.20 if side=="L" else -.32)*air_blend)
		rot("shin"+side,maxf(0.,-w)*movement*.8+.77*c+(.30 if side=="R" else .10)*air_blend)
		rot("foot"+side,-w*.12-.23*c)
		rot("upper"+side,-w*movement*.7-.32*aim_blend-.45*air_blend)
		rot("fore"+side,-.10-aim_blend*.72-maxf(0.,w)*.23*blend-.28*air_blend)
		rot("hand"+side,.10*aim_blend)
	# Very subtle breathing and impact response.
	model.scale.y=height_factor*(1.+sin(phase*.26)*.002*(1.-blend))
	hurt=maxf(0.,hurt-delta*4.)

func fall()->void:
	dead=true
	var tween:=create_tween()
	tween.set_parallel(true)
	tween.tween_property(model,"rotation:x",-PI*.46,.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(model,"position:y",.23,.42)
