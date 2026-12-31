extends Node3D
const City=preload("res://scripts/city.gd")
const Hero=preload("res://scripts/player.gd")
const Guard=preload("res://scripts/guard.gd")
const Interface=preload("res://scripts/interface.gd")
const Weather=preload("res://scripts/weather.gd")
const ROUND_COUNTS=[15,25,35,45,55]
var city:Node3D
var weather:Node3D
var weather_index:=0
var grenades:=3
var hero:CharacterBody3D
var ui:CanvasLayer
var menu_camera:Camera3D
var arena:Node3D
var fx:Node3D
var sun:DirectionalLight3D
var menu_light:OmniLight3D
var night_fill:OmniLight3D
var world_environment:WorldEnvironment
var guard_list:Array[Node]=[]
var incoming:Array[Dictionary]=[]
var mode:="menu"
var round_num:=1
var total:=15
var remaining:=15
var elapsed:=0.
var last_won:=false
var round_ending:=false
var effect_material:StandardMaterial3D
var guard_material:StandardMaterial3D
var orb_mesh:SphereMesh
var last_guard_pulse:=0.
var headless_test:=false
var sound:AudioStreamPlayer
var sfx:Dictionary={}

func _ready()->void:
	headless_test=OS.get_cmdline_user_args().has("--test")
	configure_inputs()
	setup_lighting()
	city=City.new();city.name="HarborCity";add_child(city)
	arena=Node3D.new();arena.name="RoundActors";add_child(arena)
	fx=Node3D.new();fx.name="ArcadeEffects";add_child(fx)
	hero=Hero.new();hero.name="Player";hero.game=self;add_child(hero);hero.global_position=Vector3(3.0,.04,35.)
	hero.fired.connect(hero_pulse);hero.defeated.connect(lose_round)
	menu_camera=Camera3D.new();menu_camera.name="MenuCamera";add_child(menu_camera)
	menu_camera.position=Vector3(3.8,2.28,39.3)
	menu_camera.look_at(Vector3(-1.3,2.25,18.))
	menu_camera.fov=66.;menu_camera.far=300.;menu_camera.current=true
	weather=Weather.new();weather.name="WeatherSystem";add_child(weather);weather.setup(world_environment.environment,sun,city,hero.camera)
	hero.active=false;hero.visual.rotation.y=.20
	menu_light=OmniLight3D.new();menu_light.position=Vector3(3.6,2.4,37.8);menu_light.omni_range=5.;menu_light.light_color=Color("#e7edf0");menu_light.light_energy=1.2;add_child(menu_light)
	night_fill=OmniLight3D.new();night_fill.name="NightCameraFill";night_fill.omni_range=6.;night_fill.light_color=Color("#93b2cd");night_fill.light_energy=.52
	hero.camera.add_child(night_fill);night_fill.position=Vector3(0,.5,-.7);night_fill.hide()
	effect_material=energy_material(Color("#64eceb"),1.9)
	guard_material=energy_material(Color("#ff9c65"),1.3)
	orb_mesh=SphereMesh.new();orb_mesh.radius=.12;orb_mesh.height=.24;orb_mesh.radial_segments=10;orb_mesh.rings=5
	setup_sounds()
	ui=Interface.new();ui.game=self;add_child(ui)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if headless_test:call_deferred("run_self_test")
	if OS.get_cmdline_user_args().has("--preview"):call_deferred("render_previews")
	if OS.get_cmdline_user_args().has("--account-test"):call_deferred("run_account_test")

func configure_inputs()->void:
	for pair in [["forward",KEY_W,KEY_UP],["back",KEY_S,KEY_DOWN],["left",KEY_A,KEY_LEFT],["right",KEY_D,KEY_RIGHT],["sprint",KEY_SHIFT],["crouch",KEY_C],["jump",KEY_SPACE],["pause",KEY_ESCAPE],["fire",KEY_F],["weapon_next",KEY_Q],["grenade",KEY_G]]:
		var action:String=pair[0]
		if not InputMap.has_action(action):InputMap.add_action(action)
		for i in range(1,pair.size()):
			var e:=InputEventKey.new();e.physical_keycode=pair[i];InputMap.action_add_event(action,e)
	for i in range(4):
		var action:="weapon_%d"%(i+1)
		if not InputMap.has_action(action):InputMap.add_action(action)
		var key:=InputEventKey.new();key.physical_keycode=KEY_1+i;InputMap.action_add_event(action,key)
	if not InputMap.has_action("aim"):InputMap.add_action("aim")
	for pair in [["fire",MOUSE_BUTTON_LEFT],["aim",MOUSE_BUTTON_RIGHT]]:
		var e:=InputEventMouseButton.new();e.button_index=pair[1];InputMap.action_add_event(pair[0],e)

func setup_lighting()->void:
	world_environment=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	var sky:=Sky.new();var sm:=ProceduralSkyMaterial.new()
	sm.sky_top_color=Color("#3b6c93");sm.sky_horizon_color=Color("#b3c1c9")
	sm.ground_horizon_color=Color("#b8b3a1");sm.ground_bottom_color=Color("#8a7962")
	sm.sun_angle_max=13.;sm.sun_curve=.12;sky.sky_material=sm
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("#c3d3de");env.ambient_light_energy=.30
	env.ambient_light_sky_contribution=.32
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_exposure=.93
	env.fog_enabled=true;env.fog_light_color=Color("#c4d0d1");env.fog_density=.0027
	env.fog_sky_affect=.12
	# Forward+ users receive additional ambient occlusion/glow; Compatibility ignores these safely.
	env.ssao_enabled=true;env.ssao_radius=1.3;env.ssao_intensity=1.25
	env.glow_enabled=true;env.glow_intensity=.32;env.glow_bloom=.06
	world_environment.environment=env;add_child(world_environment)
	sun=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-36,-44,0)
	sun.light_color=Color("#ffe4bb");sun.light_energy=.94
	sun.shadow_enabled=true;sun.directional_shadow_max_distance=95.;sun.shadow_bias=.035;sun.shadow_normal_bias=1.1;sun.directional_shadow_blend_splits=true
	add_child(sun)

func energy_material(col:Color,energy_:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=col;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled=true;m.emission=col;m.emission_energy_multiplier=energy_
	return m

func setup_sounds()->void:
	# Small original synthesized arcade sound effects, no music.
	sound=AudioStreamPlayer.new();sound.volume_db=-15;add_child(sound)
	for cfg in [["pulse",.14,480.,170.],["confirm",.095,700.,390.],["damage",.17,170.,65.]]:
		var stream:=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=22050
		var arr:=PackedByteArray();var n:=int(22050.*float(cfg[1]));arr.resize(n*2)
		var phase:=0.
		for i in range(n):
			var t:=float(i)/float(n);phase+=lerpf(float(cfg[2]),float(cfg[3]),t)*TAU/22050.
			var sample:=int(sin(phase)*sin(t*PI)*exp(-t*3.)*17000.)
			arr.encode_s16(i*2,sample)
		stream.data=arr;sfx[cfg[0]]=stream

func play_sound(key:String)->void:
	if headless_test:return
	if sfx.has(key):sound.stream=sfx[key];sound.play()

func _unhandled_input(event:InputEvent)->void:
	if event is InputEventMouseMotion and mode=="play":hero.look(event.relative)
	if event.is_action_pressed("pause") and not event.is_echo():
		if mode=="play":pause_game()
		elif mode=="pause":resume_game()
		elif ui.account.visible:ui.account.hide()
		elif ui.mode=="controls":ui.overlay.hide();ui.mode="menu"

func clear_round()->void:
	for g in arena.get_children():
		g.free()
	guard_list.clear()
	for o in fx.get_children():o.free()
	incoming.clear()

func start_round(n:int,ignore_unlock:bool=false)->void:
	if n<1 or n>5:return
	if not ignore_unlock and n>int(Accounts.progress["unlocked"]):return
	clear_round()
	round_num=n;total=ROUND_COUNTS[n-1];remaining=total;elapsed=0.;last_won=false;round_ending=false;grenades=3
	hero.begin(city.spawn)
	menu_light.hide()
	var positions:Array[Vector3]=city.spawn_positions(total,n)
	if positions.size()!=total:
		push_error("Could not create exact number of guards: "+str(positions.size()))
		back_menu()
		return
	for i in range(total):
		var g:=Guard.new();g.name="Guard_%02d"%i;g.index=i;g.hero=hero;g.city=city;g.main=self;g.hp=2
		g.pace=2.12+.09*n
		arena.add_child(g);g.global_position=positions[i];g.removed.connect(guard_removed);g.pulse.connect(guard_pulse)
		guard_list.append(g)
	mode="play";last_guard_pulse=0.
	ui.show_game()
	weather.apply(weather_index)
	if not headless_test:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	update_hud()

func back_menu()->void:
	hero.active=false;hero.velocity=Vector3.ZERO
	clear_round()
	mode="menu";round_ending=false
	hero.global_position=Vector3(3.0,.04,35.);hero.visual.rotation.y=.20
	menu_camera.current=true
	menu_light.show()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	weather.apply(weather_index)
	ui.show_menu()

func set_weather(index:int)->void:
	weather_index=clampi(index,0,3)
	if weather:weather.apply(weather_index)
	if night_fill:night_fill.visible=weather_index==3

func set_round_active(v:bool)->void:
	hero.active=v
	for g in guard_list:
		if is_instance_valid(g) and g.alive:g.active=v

func pause_game()->void:
	if mode!="play":return
	mode="pause";set_round_active(false);Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;ui.show_pause()

func resume_game()->void:
	if mode!="pause":return
	mode="play";set_round_active(true);ui.show_game()
	if not headless_test:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func overlay_primary()->void:
	if ui.mode=="controls":ui.overlay.hide();ui.mode="menu";return
	if mode=="pause":resume_game()
	elif mode=="result":
		if last_won and round_num==5:back_menu()
		elif last_won:start_round(round_num+1)
		else:start_round(round_num)

func overlay_secondary()->void:
	if mode in ["pause","result"]:start_round(round_num)

func guard_removed(_g:Node)->void:
	if mode!="play" or round_ending:return
	remaining=maxi(0,remaining-1)
	ui.impact(true);play_sound("confirm")
	update_hud()
	if remaining==0:win_round()

func win_round()->void:
	if round_ending:return
	round_ending=true;mode="result";last_won=true;set_round_active(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if not headless_test:Accounts.complete_round(round_num,elapsed)
	ui.show_result(true,round_num,total,elapsed)

func lose_round()->void:
	if mode!="play" or round_ending:return
	round_ending=true;mode="result";last_won=false;set_round_active(false)
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	ui.show_result(false,round_num,total,elapsed)

func update_hud()->void:
	ui.update_hud(round_num,total,remaining,elapsed,hero.hp,hero.energy,hero.sprinting,hero.crouching)

func hero_pulse(camera_origin:Vector3,direction:Vector3)->void:
	use_weapon(camera_origin,direction,0)

func use_weapon(camera_origin:Vector3,direction:Vector3,weapon:int)->void:
	if mode!="play":return
	# Abstract glowing pulse; all targeting is game-engine collision in the fictional level.
	var state:=get_world_3d().direct_space_state
	if weapon==3:
		camera_origin=hero.global_position+Vector3.UP*1.15
		direction=(-hero.camera.global_transform.basis.z*Vector3(1,0,1)).normalized()
	var ranges:=[35.,55.,120.,2.2]
	var damages:=[1,1,2,2]
	var colors:=[Color("#eacb9b"),Color("#ffb45e"),Color("#b7eaff"),Color("#dddddd")]
	var range_:float=ranges[weapon]
	var q:=PhysicsRayQueryParameters3D.create(camera_origin,camera_origin+direction*range_,1|4,[hero.get_rid()])
	var hit:=state.intersect_ray(q)
	var end:Vector3=hit.get("position",camera_origin+direction*range_)
	var origin:Vector3=hero.global_position+Vector3(0,1.20,0)+direction*.5
	if weapon==3:origin=camera_origin
	var q2:=PhysicsRayQueryParameters3D.create(origin,end+(end-origin).normalized()*.12,1|4,[hero.get_rid()])
	var h2:=state.intersect_ray(q2)
	if not h2.is_empty():
		end=h2["position"]
		var target:Node=h2["collider"]
		if target.has_method("hit"):target.hit(damages[weapon]);ui.impact(true)
	if weapon!=3:trace(origin,end,energy_material(colors[weapon],1.3))
	play_sound("pulse")

func throw_grenade()->void:
	if mode!="play" or grenades<=0:return
	grenades-=1
	var ball:=MeshInstance3D.new();var mesh:=SphereMesh.new();mesh.radius=.12;mesh.height=.24
	ball.mesh=mesh;ball.material_override=energy_material(Color("#d6c48c"),.2)
	fx.add_child(ball)
	var start:Vector3=hero.global_position+Vector3.UP*1.35
	ball.global_position=start
	var direction:Vector3=-hero.camera.global_transform.basis.z
	var elapsed_:float=0.
	var velocity_:Vector3=direction*10.+Vector3.UP*4.
	while elapsed_<1.4 and is_instance_valid(ball) and mode=="play":
		var dt:=get_physics_process_delta_time()
		velocity_+=Vector3.DOWN*12.*dt
		var next:Vector3=ball.global_position+velocity_*dt
		var q:=PhysicsRayQueryParameters3D.create(ball.global_position,next,1,[hero.get_rid()])
		var hit:=get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():ball.global_position=hit["position"]+Vector3.UP*.13;break
		ball.global_position=next;elapsed_+=dt
		await get_tree().physics_frame
	if not is_instance_valid(ball):return
	await get_tree().create_timer(.45).timeout
	if not is_instance_valid(ball) or mode!="play":return
	var center:Vector3=ball.global_position
	ball.queue_free()
	var blast:=MeshInstance3D.new();var sphere:=SphereMesh.new();sphere.radius=2.8;sphere.height=5.6
	blast.mesh=sphere;blast.material_override=energy_material(Color("#ffb85c"),1.5);blast.scale=Vector3.ONE*.15
	fx.add_child(blast);blast.global_position=center
	create_tween().tween_property(blast,"scale",Vector3.ONE,.2)
	create_tween().tween_interval(.35).tween_callback(blast.queue_free)
	for guard in guard_list:
		if is_instance_valid(guard) and guard.alive and guard.global_position.distance_to(center)<3.:
			guard.hit(2)

func trace(a:Vector3,b:Vector3,mat:Material)->void:
	if a.distance_to(b)<.02:return
	var line:=MeshInstance3D.new();var m:=CylinderMesh.new()
	m.top_radius=.025;m.bottom_radius=.025;m.height=a.distance_to(b);m.radial_segments=6;m.rings=0
	line.mesh=m;line.material_override=mat;line.position=(a+b)*.5;line.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	fx.add_child(line)
	var tween:=line.create_tween();tween.tween_interval(.075);tween.tween_callback(line.queue_free)

func can_guard_pulse()->bool:
	return mode=="play" and incoming.size()<7 and last_guard_pulse<=0.

func guard_pulse(origin:Vector3,direction:Vector3)->void:
	if not can_guard_pulse():return
	last_guard_pulse=.24
	var o:=MeshInstance3D.new();o.mesh=orb_mesh;o.material_override=guard_material;o.position=origin;fx.add_child(o)
	incoming.append({"node":o,"direction":direction,"life":2.8})

func _physics_process(delta:float)->void:
	if mode!="play":return
	elapsed+=delta;last_guard_pulse=maxf(0.,last_guard_pulse-delta)
	for i in range(incoming.size()-1,-1,-1):
		var p:Dictionary=incoming[i];var o:MeshInstance3D=p["node"]
		var start:Vector3=o.global_position;var end:Vector3=start+p["direction"]*10.5*delta
		var ray:=PhysicsRayQueryParameters3D.create(start,end,1|2)
		var h:=get_world_3d().direct_space_state.intersect_ray(ray)
		p["life"]-=delta
		if not h.is_empty() or p["life"]<=0.:
			if not h.is_empty() and h["collider"]==hero:hero.damage(8.+round_num*.5);ui.impact(false);play_sound("damage")
			o.queue_free();incoming.remove_at(i)
		else:o.global_position=end
	update_hud()

func run_self_test()->void:
	await get_tree().physics_frame
	var failures:=0
	print("WORLD: ",city.mesh_count," objects, ",city.houses.size()," enterable houses, ",city.obstacle_rects.size()," nav obstacles")
	if city.houses.size()!=6:failures+=1
	# The street lighting must follow the weather state, including automatic night activation.
	if city.street_lamps.size()<24 or city.street_lightmap==null:
		failures+=1;print("FAIL street lamp count or map")
	for preset in range(4):
		set_weather(preset)
		if city.night_lights.visible!=(preset==3):
			failures+=1;print("FAIL lamp visibility")
		var mat:ShaderMaterial=city.materials["asphalt"]
		if mat.get_shader_parameter("street_night")!=(1.0 if preset==3 else 0.0):
			failures+=1;print("FAIL ground light switch")
	set_weather(0)
	print("LIGHT_TEST: ",city.street_lamps.size()," lamps; 4 weather switches checked")
	for p in city.houses:
		var from:Vector3=p+Vector3(0,1.,7.)
		var to:Vector3=p+Vector3(0,1.,1.5)
		var q:=PhysicsRayQueryParameters3D.create(from,to,1)
		var h:=get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty():print("HOUSE ENTRY BLOCKED: ",p," ",h["position"]);failures+=1
		var route=city.route(from,to)
		if route.is_empty():print("HOUSE PATH FAILED: ",p);failures+=1
	for n in range(1,6):
		start_round(n,true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if guard_list.size()!=ROUND_COUNTS[n-1] or remaining!=ROUND_COUNTS[n-1] or mode!="play":
			failures+=1;print("FAIL count ",n," ",guard_list.size()," ",remaining)
		if not hero.visual.skeleton or hero.visual.skeleton.get_bone_count()!=15:
			failures+=1;print("FAIL hero skeleton")
		if guard_list.size()>0 and (not guard_list[0].visual.skeleton or guard_list[0].visual.skeleton.get_bone_count()!=15):
			failures+=1;print("FAIL guard skeleton")
		pause_game()
		if mode!="pause" or hero.active:failures+=1
		resume_game()
		if mode!="play" or not hero.active:failures+=1
		# Exercise real actor hit/death signal and exact round completion.
		for g in guard_list:
			g.hit(1);g.hit(1)
		if remaining!=0 or mode!="result" or not last_won:
			failures+=1;print("FAIL completion ",n," remaining ",remaining)
		print("ROUND ",n," OK: ",ROUND_COUNTS[n-1]," guards, remaining ",remaining)
		back_menu()
		await get_tree().physics_frame
	start_round(1,true)
	for i in range(12):await get_tree().physics_frame
	var before:Vector3=hero.global_position
	Input.action_press("forward")
	for i in range(25):await get_tree().physics_frame
	Input.action_release("forward")
	if hero.global_position.distance_to(before)<.75:failures+=1;print("FAIL player movement")
	hero.toggle_crouch()
	await get_tree().physics_frame
	if not hero.crouching:failures+=1;print("FAIL crouch")
	hero.toggle_crouch()
	if hero.crouching:failures+=1;print("FAIL stand")
	var first_guard:Node=guard_list[0]
	first_guard.active=false
	first_guard.global_position=hero.global_position+Vector3(0,0,-6.)
	await get_tree().physics_frame
	var from:Vector3=hero.global_position+Vector3.UP*1.2
	var direction:Vector3=(first_guard.global_position+Vector3.UP*1.17-from).normalized()
	hero_pulse(from,direction)
	if first_guard.hp!=1:failures+=1;print("FAIL pulse ray: ",first_guard.hp)
	hero_pulse(from,direction)
	if first_guard.alive or remaining!=14:failures+=1;print("FAIL actual guard removal")
	# Walk through a real stone-house entrance using the player capsule.
	for g in guard_list:
		if is_instance_valid(g):g.active=false
	var house:Vector3=city.houses[0]
	hero.global_position=house+Vector3(0,.12,7.)
	hero.velocity=Vector3.ZERO;hero.yaw=0.
	for i in range(10):await get_tree().physics_frame
	Input.action_press("forward")
	for i in range(95):await get_tree().physics_frame
	Input.action_release("forward")
	if hero.global_position.z>house.z+2.2:failures+=1;print("FAIL physical house entry: ",hero.global_position)
	hero.damage(200.)
	if mode!="result" or last_won:failures+=1;print("FAIL defeat")
	back_menu()
	print("SELF_TEST ", "PASS" if failures==0 else "FAIL", " failures=",failures)
	get_tree().quit(failures)

func capture_preview(path:String)->void:
	for i in range(5):await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im:=get_viewport().get_texture().get_image()
	print("PREVIEW ",path," ",im.get_size()," ",im.save_png(path))

func render_previews()->void:
	# Actual rendered game screenshots, not concept images.
	headless_test=true
	start_round(1,true)
	set_round_active(false)
	await get_tree().physics_frame
	var output:=OS.get_environment("UNKNOWN_SOLDIER_PREVIEW_DIR")
	if output.is_empty():output=OS.get_user_data_dir()
	set_weather(3)
	await capture_preview(output.path_join("unknown_soldier_v09_night.png"))
	# Wider view of the new lamps and cross avenue.
	ui.hud.hide()
	menu_camera.global_position=Vector3(1.0,6.8,44.0)
	menu_camera.look_at(Vector3(0,1.4,-4.0))
	menu_camera.fov=67.
	menu_camera.current=true
	await capture_preview(output.path_join("unknown_soldier_v09_street_lights.png"))
	get_tree().quit()

func run_account_test()->void:
	var failures:=0
	var addr:="godot-test-%d@example.invalid"%Time.get_unix_time_from_system()
	var pw:="Local-test-password-86-not-real"
	await Accounts.authenticate(addr,pw,true)
	if Accounts.token.is_empty() or Accounts.progress["unlocked"]!=1:
		failures+=1;print("FAIL account registration: ",Accounts.last_message)
	Accounts.complete_round(1,23.5)
	for i in range(140):
		if not Accounts.busy and not Accounts.pending:break
		await get_tree().create_timer(.05).timeout
	if Accounts.pending or Accounts.progress["unlocked"]!=2:
		failures+=1;print("FAIL account save: ",Accounts.last_message)
	await Accounts.sign_out()
	if not Accounts.token.is_empty():failures+=1;print("FAIL signout")
	await Accounts.authenticate(addr,pw,false)
	if Accounts.token.is_empty() or Accounts.progress["unlocked"]!=2 or not Accounts.progress["completed"].has(1):
		failures+=1;print("FAIL persisted login")
	print("GODOT_ACCOUNT_TEST ", "PASS" if failures==0 else "FAIL", " failures=",failures)
	await Accounts.sign_out()
	get_tree().quit(failures)
