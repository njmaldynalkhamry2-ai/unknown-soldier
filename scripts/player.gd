extends CharacterBody3D
signal fired(origin:Vector3,direction:Vector3)
signal defeated
const Visual=preload("res://scripts/character_visual.gd")
var visual:Node3D
var pivot:Node3D
var boom:SpringArm3D
var camera:Camera3D
var capsule:CapsuleShape3D
var collider:CollisionShape3D
var yaw:=0.
var pitch:=-.10
var hp:=100.
var energy:=100.
var crouching:=false
var sprinting:=false
var aiming:=false
var active:=false
var cooldown:=0.
var damage_delay:=0.
var sensitivity:=.0024
var recoil:=0.
var weapon_index:=0
const WEAPON_NAMES: Array[String] = ["مسدس","رشاش","قناص","سكين"]
const WEAPON_COOLDOWNS: Array[float] = [.30,.11,.95,.48]
var game:Node

func _ready()->void:
	collision_layer=2;collision_mask=1|4
	floor_snap_length=.45
	capsule=CapsuleShape3D.new();capsule.radius=.32;capsule.height=1.82
	collider=CollisionShape3D.new();collider.shape=capsule;collider.position.y=.91;add_child(collider)
	visual=Visual.new();visual.name="HeroVisual";add_child(visual);visual.configure(false);visual.rotation.y=PI
	pivot=Node3D.new();pivot.name="CameraOrbit";pivot.position.y=1.55;add_child(pivot)
	boom=SpringArm3D.new();boom.name="CameraArm";boom.spring_length=4.1;boom.margin=.17;boom.collision_mask=1
	var arm_shape:=SphereShape3D.new();arm_shape.radius=.16;boom.shape=arm_shape
	pivot.add_child(boom);boom.add_excluded_object(get_rid())
	camera=Camera3D.new();camera.fov=68.;camera.near=.06;camera.far=280.;boom.add_child(camera)
	camera.current=false

func begin(spawn:Vector3)->void:
	global_position=spawn+Vector3(0,.12,0)
	velocity=Vector3.ZERO;hp=100.;energy=100.;cooldown=0.;damage_delay=0.;crouching=false;sprinting=false;aiming=false
	yaw=0.;pitch=-.10;visual.rotation.y=PI;active=true;visible=true;camera.current=true;weapon_index=0
	capsule.height=1.82;collider.position.y=.91
	update_camera(1.)

func look(relative:Vector2)->void:
	if not active:return
	yaw-=relative.x*sensitivity
	pitch=clampf(pitch-relative.y*sensitivity,-.68,.43)

func update_camera(delta:float)->void:
	var weight:=minf(1.,delta*12.)
	var side:=Basis(Vector3.UP,yaw)*Vector3(.82 if not aiming else .64,0,0)
	pivot.position.x=lerpf(pivot.position.x,side.x,weight)
	pivot.position.z=lerpf(pivot.position.z,side.z,weight)
	pivot.position.y=lerpf(pivot.position.y,1.12 if crouching else 1.56,weight)
	pivot.rotation.y=yaw
	boom.rotation.x=pitch
	var target_len:=2.45 if aiming else 3.25
	boom.spring_length=lerpf(boom.spring_length,target_len,weight)
	camera.fov=lerpf(camera.fov,53. if aiming else 63.,weight)

func toggle_crouch()->void:
	if not active:return
	if crouching:
		# Make sure standing fits in actual collision space.
		var stand:=CapsuleShape3D.new();stand.radius=.32;stand.height=1.82
		var query:=PhysicsShapeQueryParameters3D.new();query.shape=stand
		query.transform=Transform3D(Basis.IDENTITY,global_position+Vector3(0,.98,0))
		query.collision_mask=1;query.exclude=[get_rid()]
		if not get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():return
	crouching=not crouching
	capsule.height=1.30 if crouching else 1.82
	collider.position.y=capsule.height*.5

func _physics_process(delta:float)->void:
	if not active:return
	if Input.is_action_just_pressed("weapon_next"):select_weapon((weapon_index+1)%4)
	for i in range(4):
		if Input.is_action_just_pressed("weapon_%d"%(i+1)):select_weapon(i)
	if Input.is_action_just_pressed("grenade"):game.throw_grenade()
	var dir:=Input.get_vector("left","right","forward","back")
	var world_dir:=Basis(Vector3.UP,yaw)*Vector3(dir.x,0,dir.y)
	aiming=Input.is_action_pressed("aim")
	sprinting=Input.is_action_pressed("sprint") and dir.length()>.2 and not crouching and energy>2. and not aiming
	var speed:=6.2 if sprinting else (2.15 if crouching else (2.8 if aiming else 4.05))
	velocity.x=move_toward(velocity.x,world_dir.x*speed,delta*26.)
	velocity.z=move_toward(velocity.z,world_dir.z*speed,delta*26.)
	if not is_on_floor():velocity.y-=19.6*delta
	elif Input.is_action_just_pressed("jump") and not crouching:velocity.y=5.65
	else:velocity.y=-.15
	move_and_slide()
	if aiming or Input.is_action_pressed("fire"):
		visual.rotation.y=lerp_angle(visual.rotation.y,yaw+PI,minf(1.,delta*15.))
	elif world_dir.length()>.08:
		visual.rotation.y=lerp_angle(visual.rotation.y,atan2(world_dir.x,world_dir.z),minf(1.,delta*11.))
	visual.motion(delta,Vector2(velocity.x,velocity.z).length(),sprinting,crouching,aiming,is_on_floor())
	energy=clampf(energy+(-15. if sprinting else 24.)*delta,0.,100.)
	cooldown=maxf(0.,cooldown-delta);damage_delay=maxf(0.,damage_delay-delta)
	if damage_delay<=0.:hp=minf(100.,hp+delta*7.)
	if Input.is_action_just_pressed("crouch"):toggle_crouch()
	update_camera(delta)
	if Input.is_action_pressed("fire") and cooldown<=0.:
		cooldown=WEAPON_COOLDOWNS[weapon_index]
		game.use_weapon(camera.global_position,-camera.global_transform.basis.z,weapon_index)
	if global_position.y< -8.:global_position=Vector3(0,.1,35)

func select_weapon(index:int)->void:
	weapon_index=clampi(index,0,3)
	if game and game.ui:game.ui.update_loadout(weapon_index,game.grenades)

func damage(amount:float)->void:
	if not active:return
	hp=maxf(0.,hp-amount);damage_delay=4.
	if hp<=0.:
		active=false
		defeated.emit()
