extends CharacterBody3D
signal removed(guard:Node)
signal pulse(origin:Vector3,direction:Vector3)
const Visual=preload("res://scripts/character_visual.gd")
var visual:Node3D
var hero:CharacterBody3D
var city:Node3D
var main:Node
var hp:=2
var alive:=true
var active:=true
var pace:=2.4
var path:=PackedVector2Array()
var path_index:=0
var path_timer:=.2
var pulse_timer:=1.5
var index:=0
var tick:=0
var rng:=RandomNumberGenerator.new()

func _ready()->void:
	collision_layer=4;collision_mask=1
	var c:=CollisionShape3D.new();var cap:=CapsuleShape3D.new();cap.radius=.33;cap.height=1.88;c.shape=cap;c.position.y=.94;add_child(c)
	visual=Visual.new();add_child(visual);visual.configure(true)
	visual.height_factor=0.965+float(index%7)*.011
	visual.model.scale.y=visual.height_factor
	rng.seed=9101+index*191
	path_timer=rng.randf_range(.05,1.2);pulse_timer=rng.randf_range(1.2,3.4)

func _physics_process(delta:float)->void:
	if not active or not alive or not is_instance_valid(hero) or not hero.active:return
	var dist:=global_position.distance_to(hero.global_position)
	var to_hero:=hero.global_position-global_position;to_hero.y=0.
	path_timer-=delta
	pulse_timer-=delta
	var move_dir:=Vector3.ZERO
	if path_timer<=0.:
		path_timer=1.05+rng.randf()*.55
		path=city.route(global_position,hero.global_position);path_index=mini(1,path.size())
	if path_index<path.size():
		var dest:=Vector3(path[path_index].x,global_position.y,path[path_index].y)
		if global_position.distance_to(dest)<.55:path_index+=1
		else:move_dir=(dest-global_position).normalized()
	if dist<9.5:
		var q:=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*1.1,hero.global_position+Vector3.UP*1.1,1,[get_rid()])
		var wall:=get_world_3d().direct_space_state.intersect_ray(q)
		if wall.is_empty():
			move_dir=Vector3.ZERO if dist<7.5 else to_hero.normalized()
			if pulse_timer<=0. and main.can_guard_pulse():
				pulse_timer=rng.randf_range(1.6,2.8)
				var origin:=global_position+Vector3(0,1.27,0)
				pulse.emit(origin,(hero.global_position+Vector3.UP*.9-origin).normalized())
	if dist<2.:move_dir=-to_hero.normalized()
	velocity.x=move_toward(velocity.x,move_dir.x*pace,delta*14.)
	velocity.z=move_toward(velocity.z,move_dir.z*pace,delta*14.)
	if not is_on_floor():velocity.y-=19.6*delta
	else:velocity.y=-.15
	move_and_slide()
	if move_dir.length()>.1:visual.rotation.y=lerp_angle(visual.rotation.y,atan2(move_dir.x,move_dir.z),minf(1.,delta*7.5))
	elif dist<12.:visual.rotation.y=lerp_angle(visual.rotation.y,atan2(to_hero.x,to_hero.z),minf(1.,delta*7.5))
	# Distant NPCs update skeleton animation less often, preserving performance.
	tick+=1
	if dist<24. or tick%3==0:visual.motion(delta*(1. if dist<24. else 3.),Vector2(velocity.x,velocity.z).length(),false,false,dist<9.)

func hit(amount:int=1)->void:
	if not alive:return
	hp-=amount
	if hp<=0:
		alive=false;active=false
		collision_layer=0;collision_mask=0
		visual.fall()
		removed.emit(self)
		var tween:=create_tween()
		tween.tween_interval(2.5)
		tween.tween_callback(queue_free)
