extends Node3D
## Fictional city with walkable stone-house ground floors and a modern skyline.
const Surface = preload("res://shaders/surface.gdshader")
const TowerGlass = preload("res://shaders/tower_glass.gdshader")
const LightPool = preload("res://shaders/light_pool.gdshader")
var materials: Dictionary = {}
var batches: Dictionary = {}
var obstacle_rects: Array[Rect2] = []
var grid := AStarGrid2D.new()
var solid: StaticBody3D
var rng := RandomNumberGenerator.new()
var houses: Array[Vector3] = []
var spawn := Vector3(0,0,35)
var blocked := {}
var mesh_count := 0
var nav_valid := false
var neon_group:Node3D
var night_lights:Node3D
var street_lamps:Array[SpotLight3D]=[]
var lamp_pools:Array[Vector4]=[]
var street_lightmap:ImageTexture
var lamp_halo:ImageTexture
const STREET_LIGHTMAP_SIZE:=192
const STREET_LIGHTMAP_EXTENT:=64.0
var wreck_count:=0
var tower_count:=0

func _ready() -> void:
	rng.seed=71026
	solid=StaticBody3D.new()
	solid.name="CityCollision"
	solid.collision_layer=1
	solid.collision_mask=0
	add_child(solid)
	make_materials()
	neon_group=Node3D.new();neon_group.name="NightNeon";add_child(neon_group)
	night_lights=Node3D.new();night_lights.name="NightStreetLights";add_child(night_lights)
	build_world()
	build_street_lightmap()
	create_batches()
	build_grid()

func material_surface(key:String,base:Color,accent:Color,pattern:int=0,rough:float=.85,metal:float=0.0,grain:float=.4) -> void:
	var m:=ShaderMaterial.new()
	m.shader=Surface
	m.set_shader_parameter("base_color",base)
	m.set_shader_parameter("accent_color",accent)
	m.set_shader_parameter("pattern",pattern)
	m.set_shader_parameter("roughness",rough)
	m.set_shader_parameter("metallic",metal)
	m.set_shader_parameter("grain",grain)
	materials[key]=m

func simple(key:String,color:Color,rough:float=.85,metal:float=0.,emit:float=0.) -> void:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metal
	if emit>0.:
		m.emission_enabled=true
		m.emission=color
		m.emission_energy_multiplier=emit
	materials[key]=m

func glass_material(key:String,color:Color,offset:float)->void:
	var m:=ShaderMaterial.new()
	m.shader=TowerGlass
	m.set_shader_parameter("tint",color)
	m.set_shader_parameter("offset",offset)
	materials[key]=m

func make_materials() -> void:
	material_surface("sand",Color("#927c60"),Color("#735b41"),0,.95,0,.75)
	material_surface("asphalt",Color("#353c40"),Color("#1d2326"),2,.96,0,.65)
	material_surface("stone",Color("#9e7d5e"),Color("#634b37"),1,.95,0,.8)
	material_surface("stone2",Color("#907458"),Color("#5e4b3c"),1,.94)
	material_surface("paver",Color("#8a8c80"),Color("#535d5a"),4,.92)
	material_surface("plaster",Color("#af9c80"),Color("#8f7d66"),0,.89)
	material_surface("concrete",Color("#8a9696"),Color("#4d595a"),0,.9)
	material_surface("frame",Color("#42555d"),Color("#242b30"),3,.39,.68)
	glass_material("glass",Color("#38576a"),19.)
	glass_material("glass2",Color("#66858f"),87.)
	glass_material("glass3",Color("#31404c"),131.)
	material_surface("container_rust",Color("#88492d"),Color("#55321f"),3,.73,.28)
	material_surface("container_blue",Color("#265768"),Color("#15323c"),3,.70,.3)
	material_surface("container_olive",Color("#737950"),Color("#4d5540"),3,.75,.22)
	material_surface("container_sand",Color("#a68c64"),Color("#82795e"),3,.76,.22)
	material_surface("wood",Color("#725039"),Color("#3f3025"),0,.91)
	material_surface("door",Color("#42615f"),Color("#2b4140"),3,.63,.12)
	simple("black",Color("#222a2a"),.95)
	simple("rubber",Color("#242626"),.95)
	simple("chrome",Color("#979f9b"),.4,.77)
	material_surface("white",Color("#e7e2d1"),Color("#a4a49b"),0,.82,0.,.12)
	material_surface("roadstripe",Color("#d9b66d"),Color("#a68851"),0,.89,0.,.12)
	simple("awning",Color("#526b62"),.9)
	simple("warm",Color("#f3cc81"),.4,0.,.8)
	simple("warmwindow",Color("#b6a07b"),.40,0.,.09)
	simple("leaf",Color("#526b43"),.93)
	simple("leaf2",Color("#7c8a4e"),.94)
	simple("bark",Color("#6b5642"),.95)
	simple("rug",Color("#854a3d"),.94)
	simple("solar",Color("#374e5c"),.35,.45)
	simple("red",Color("#b35e46"),.75)
	simple("blue",Color("#618390"),.75)
	material_surface("wreck",Color("#4c504d"),Color("#73513e"),3,.85,.38,.67)
	material_surface("car_body",Color("#626762"),Color("#78523d"),3,.76,.37,.72)
	material_surface("car_body2",Color("#7c786d"),Color("#5e3e2b"),3,.79,.31,.70)
	material_surface("car_body3",Color("#536457"),Color("#6d5140"),3,.82,.30,.72)
	simple("rust",Color("#713d2a"),.92,.26)
	simple("broken_glass",Color("#202d35"),.25,.42)
	simple("neon_cyan",Color("#35d5ef"),.32,0.,2.4)
	simple("neon_magenta",Color("#db659c"),.32,0.,1.6)
	simple("neon_warm",Color("#ffd29b"),.32,0.,1.6)
	simple("neon_ice",Color("#aad9ff"),.32,0.,1.4)
	simple("lamp_day",Color("#a5a8a2"),.34,.18)
	simple("lamp_night",Color("#ffdf9c"),.3,0.,2.2)
	simple("darkglass",Color("#25343c"),.18,.40)
	material_surface("stone_trim",Color("#b7a99b"),Color("#8f8477"),0,.74)
	simple("tower_aluminum",Color("#566770"),.42,.44)
	simple("tower_shadow",Color("#27353c"),.51,.2)
	material_surface("drain",Color("#394044"),Color("#242c30"),3,.81,.2)

func box(pos:Vector3,size:Vector3,mat:String,collide:bool=false,rotation_y:float=0.0,nav_block:bool=true) -> void:
	var b:=Basis(Vector3.UP,rotation_y).scaled(size)
	# Scaling after rotation on non-uniform dimensions would distort the box; use local scale.
	b=Basis(Vector3.UP,rotation_y)*Basis.from_scale(size)
	var t:=Transform3D(b,pos)
	if not batches.has(mat): batches[mat]=[]
	batches[mat].append(t)
	mesh_count+=1
	if collide:
		var collision:=CollisionShape3D.new()
		var shape:=BoxShape3D.new()
		shape.size=size
		collision.shape=shape
		collision.position=pos
		collision.rotation.y=rotation_y
		solid.add_child(collision)
		if nav_block and pos.y-size.y*.5<1.6 and pos.y+size.y*.5>.32:
			var hx=(absf(cos(rotation_y))*size.x+absf(sin(rotation_y))*size.z)*.5
			var hz=(absf(sin(rotation_y))*size.x+absf(cos(rotation_y))*size.z)*.5
			obstacle_rects.append(Rect2(Vector2(pos.x-hx,pos.z-hz),Vector2(hx*2,hz*2)).grow(.42))

func cylinder(pos:Vector3,r:float,h:float,mat:String,rotation:=Vector3.ZERO,top:float=-1.0,segments:int=12) -> void:
	var mi:=MeshInstance3D.new()
	var m:=CylinderMesh.new()
	m.top_radius=r if top<0. else top
	m.bottom_radius=r
	m.height=h
	m.radial_segments=segments
	m.rings=1
	mi.mesh=m
	mi.material_override=materials[mat]
	mi.position=pos
	mi.rotation=rotation
	add_child(mi)
	mesh_count+=1

func beam(a:Vector3,b:Vector3,r:float,mat:String) -> void:
	var mi:=MeshInstance3D.new()
	var m:=CylinderMesh.new()
	m.top_radius=r*.62
	m.bottom_radius=r
	m.height=a.distance_to(b)
	m.radial_segments=7
	m.rings=0
	mi.mesh=m
	mi.material_override=materials[mat]
	mi.position=(a+b)*.5
	var direction=(b-a).normalized()
	mi.quaternion=Quaternion(Vector3.UP,direction)
	add_child(mi)

func build_world() -> void:
	# Broad ground, roads, sidewalks and a fictional coastal city beyond the playable district.
	box(Vector3(0,-.28,0),Vector3(240,.5,240),"sand",true,0.,false)
	box(Vector3(0,-.045,0),Vector3(14,.09,114),"asphalt",false)
	box(Vector3(0,-.04,-2),Vector3(108,.10,13),"asphalt",false)
	for x in [-8.65,8.65]:
		box(Vector3(x,.035,0),Vector3(2.8,.12,108),"paver",false)
		box(Vector3(x-signf(x)*1.35,.10,0),Vector3(.16,.20,108),"concrete",false)
	for z in [-9.5,5.5]:
		box(Vector3(0,.031,z),Vector3(104,.11,1.8),"paver",false)
	for z in range(-51,52,6):
		if abs(z+2)>8:
			box(Vector3(0,.014,z),Vector3(.13,.025,2.6),"roadstripe")
			for x in [-5.9,5.9]: box(Vector3(x,.01,z),Vector3(.10,.02,3.5),"white")
	for x in range(-51,52,6):
		if abs(x)>8: box(Vector3(x,.015,-2),Vector3(2.5,.025,.13),"roadstripe")
	for a in [-1,1]:
		for k in range(8):
			box(Vector3(k*1.34-4.7,.014,a*7.8-2),Vector3(.64,.024,2.1),"white")
	# Curb joints, drains, repair patches and road reflectors at actual scale.
	for z in range(-50,51,4):
		for side in [-1,1]:
			box(Vector3(side*7.14,.105,z),Vector3(.17,.012,.68),"stone_trim")
			if z%8==0:
				box(Vector3(side*6.73,.013,z),Vector3(.55,.020,.42),"drain")
				for n in range(5):box(Vector3(side*6.73,.025,z-.16+n*.08),Vector3(.5,.008,.015),"chrome")
	for z in range(-49,52,12):
		box(Vector3(.28,.017,z),Vector3(.09,.025,.13),"warmwindow")
	# Real collisions at map edges; low perimeter walls and decorative city outside.
	for p in [Vector3(-55,1,0),Vector3(55,1,0)]:
		box(p,Vector3(.8,2.0,110),"concrete",true)
	for p in [Vector3(0,1,-55),Vector3(0,1,55)]:
		box(p,Vector3(110,2,.8),"concrete",true)
	# Contemporary towers: varied façades, podiums, fins, glass bands, roof details.
	tower(Vector3(20,0,-25),12,13,37,0)
	tower(Vector3(39,0,-31),13,12,51,1)
	tower(Vector3(38,0,-12),12,11,29,2)
	tower(Vector3(20,0,-43),11,12,42,2)
	tower(Vector3(-20,0,-38),12,12,33,2)
	tower(Vector3(-40,0,-40),13,13,44,0)
	# Outer skyline, decorative non-playable architecture.
	for i in range(11):
		var x:float=-94.+i*18.5
		var z:float=-76.-(i%3)*9
		if i==5:landmark(Vector3(x,0,z),81.)
		elif i==8:landmark(Vector3(x,0,z),65.)
		else:tower(Vector3(x,0,z),rng.randf_range(10,16),rng.randf_range(10,15),rng.randf_range(38,86),i%3,false)
	for i in range(5):
		tower(Vector3(-76,0,-42+i*20),11,12,rng.randf_range(30,61),i%3,false)
		tower(Vector3(76,0,-44+i*20),12,12,rng.randf_range(30,65),(i+1)%3,false)
	# Open ground-floor stone houses with real wall/door collision.
	stone_house(Vector3(-20,0,15),10.,10.,0)
	stone_house(Vector3(-40,0,13),12.,11.,1)
	stone_house(Vector3(-20,0,36),10.,11.,1)
	stone_house(Vector3(-40,0,36),12.,12.,0)
	stone_house(Vector3(-35,0,-13),12.,10.,0)
	stone_house(Vector3(-18,0,-16),9.,10.,1)
	# Cargo yard, trailers and open spaces.
	box(Vector3(30,.015,30),Vector3(47,.08,42),"paver",false)
	for v in [Vector3(17,0,18),Vector3(33,0,16),Vector3(44,0,28),Vector3(21,0,42)]:
		container(v,12.,2.6,["container_blue","container_rust","container_olive","container_sand"][int(v.x)%4],PI*.5)
	container(Vector3(32,0,41),12.,2.6,"container_blue",0)
	container(Vector3(32,2.65,41),12.,2.6,"container_rust",0)
	container(Vector3(42,0,45),6.,2.6,"container_olive",PI*.5)
	trailer(Vector3(23,0,28),"container_sand",0.)
	trailer(Vector3(42,0,12),"container_blue",PI*.5)
	trailer(Vector3(15,0,50),"container_olive",PI*.5)
	for p in [Vector3(12,0,14),Vector3(37,0,23),Vector3(27,0,48),Vector3(-28,0,27),Vector3(-13,0,22),Vector3(34,0,-18),Vector3(-30,0,-25)]:
		crate_stack(p)
	# Static, damaged vehicles provide cover; they cannot be driven.
	for spec in [[Vector3(6,0,20),0.,false],[Vector3(-7,0,31),.2,false],[Vector3(11,0,-25),-.3,true],[Vector3(-12,0,-37),.5,true],[Vector3(8,0,44),-.5,false],[Vector3(-9,0,2),.3,false]]:
		wreck(spec[0],spec[1],spec[2])
	# Palm-lined boulevard; two regular rows of warm LED street lights.
	for z in [-48,-34,-21,11,23,35,47]:
		for x in [-10.9,10.9]:
			palm(Vector3(x,0,z))
	for z in [-47,-35,-23,-11,9,21,33,45]:
		for side in [-1,1]:
			lamp(Vector3(side*8.85,.10,z),Vector3(-side,0,0))
	# Cross avenue and intersection: lights on both sidewalks, clear of buildings.
	for x in [-47,-35,-23,-12,12,23,35,47]:
		for side in [-1,1]:
			var pos:=Vector3(x,.10,-2.+side*7.60)
			if not lamp_site_clear(pos):
				for offset in [-2.5,2.5,-4.,4.]:
					var alt:=pos+Vector3(offset,0,0)
					if lamp_site_clear(alt):pos=alt;break
			if lamp_site_clear(pos):lamp(pos,Vector3(0,0,-side))
	for p in [Vector3(-30,0,5),Vector3(-30,0,48),Vector3(28,0,-10),Vector3(45,0,-48)]:
		planter(p)
	for p in [Vector3(-13,0,7),Vector3(12,0,-9),Vector3(10,0,49),Vector3(-12,0,-49)]:
		for i in range(3):
			box(p+Vector3(0,.28,i*.85),Vector3(.45,.56,.42),"concrete",true)
	# Skyline silhouettes/hills, constructed as distant faceted land masses.
	for i in range(12):
		var m:=MeshInstance3D.new()
		var mesh:=CylinderMesh.new();mesh.top_radius=3.;mesh.bottom_radius=14.+rng.randf()*12.;mesh.height=7.+rng.randf()*16.;mesh.radial_segments=5
		m.mesh=mesh;m.material_override=materials["sand"];m.position=Vector3(-135+i*24.,mesh.height*.25,-122-rng.randf()*13)
		add_child(m)

func set_weather(preset:int)->void:
	var night:=preset==3
	if neon_group:neon_group.visible=night
	if night_lights:night_lights.visible=night
	for key in ["asphalt","paver","white","roadstripe","concrete","stone_trim","drain"]:
		var ground:ShaderMaterial=materials.get(key) as ShaderMaterial
		if ground:ground.set_shader_parameter("street_night",1.0 if night else 0.0)
	for key in ["asphalt","paver"]:
		var mat:ShaderMaterial=materials.get(key)
		mat.set_shader_parameter("wetness",.88 if preset==2 else 0.)
	var sky_top:Color=[Color("#5686b3"),Color("#655783"),Color("#596b81"),Color("#142641")][preset]
	var sky_horizon:Color=[Color("#c8dce7"),Color("#e7a785"),Color("#8e9da9"),Color("#334a69")][preset]
	for key in ["glass","glass2","glass3"]:
		var mat:ShaderMaterial=materials.get(key)
		mat.set_shader_parameter("night",1. if night else 0.)
		mat.set_shader_parameter("rain",1. if preset==2 else 0.)
		mat.set_shader_parameter("sky_top",sky_top)
		mat.set_shader_parameter("sky_horizon",sky_horizon)
	var windows:StandardMaterial3D=materials.get("warmwindow")
	windows.emission_energy_multiplier=1.4 if night else .09
	var bulbs:StandardMaterial3D=materials.get("lamp_day")
	bulbs.emission_enabled=night
	bulbs.emission=Color("#ffe0af")
	bulbs.emission_energy_multiplier=4.0 if night else 0.

func shell_mesh(p:Vector3,a:float,rings:Array,mat:String)->void:
	# Cross sections in meters along the vehicle length.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(materials[mat])
	var rows:Array=[]
	for ring in rings:
		var pp:Array=[]
		var x:float=ring[0];var y:float=ring[1];var w:float=ring[2];var h:float=ring[3]
		for k in range(16):
			var t:=TAU*float(k)/16.
			var z_:float=signf(cos(t))*pow(absf(cos(t)),.57)*w
			var y_:float=signf(sin(t))*pow(absf(sin(t)),.61)*h
			pp.append(Vector3(x,y+y_,z_))
		rows.append(pp)
	for j in range(rows.size()-1):
		for k in range(16):
			var next:=(k+1)%16
			for v in [rows[j][k],rows[j+1][k],rows[j+1][next],rows[j][k],rows[j+1][next],rows[j][next]]:
				st.add_vertex(v)
	for j in [0,rows.size()-1]:
		var center:=Vector3(rings[j][0],rings[j][1],0)
		for k in range(16):
			var next:=(k+1)%16
			for v in ([center,rows[j][k],rows[j][next]] if j==0 else [center,rows[j][next],rows[j][k]]):st.add_vertex(v)
	st.index();st.generate_normals()
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();mi.position=p;mi.rotation.y=a
	add_child(mi);mesh_count+=1

func wreck(p:Vector3,a:float,military:bool)->void:
	wreck_count+=1
	var length:=5.5 if military else 4.3
	var width:=2.3 if military else 1.8
	var paint:String=["car_body","car_body2","car_body3"][wreck_count%3]
	box(local_pos(p,Vector3(0,.40,0),a),Vector3(length*.91,.38,width*.70),"wreck",true,a)
	shell_mesh(p,a,[
		[-length*.50,.68,width*.36,.17],[-length*.46,.72,width*.47,.26],[-length*.31,.77,width*.49,.28],
		[0.,.78,width*.50,.29],[length*.31,.76,width*.49,.25],[length*.46,.65,width*.47,.21],[length*.50,.64,width*.37,.14]],paint)
	var roof_height:=1.72 if military else 1.42
	shell_mesh(p,a,[
		[-length*.30,.99,width*.38,.05],[-length*.19,1.12,width*.42,.13],[-length*.11,roof_height-.18,width*.36,.17],
		[length*.10,roof_height-.16,width*.35,.18],[length*.20,1.10,width*.41,.16],[length*.30,1.0,width*.37,.06]],"broken_glass")
	shell_mesh(p,a,[
		[-length*.18,roof_height-.095,width*.30,.05],[-length*.10,roof_height,width*.35,.06],
		[length*.12,roof_height-.02,width*.35,.06],[length*.19,roof_height-.10,width*.30,.04]],paint)
	for side in [-1,1]:
		for x in [-length*.31,length*.31]:
			var wheel:=local_pos(p,Vector3(x,.34,side*width*.46),a)
			var axle:=Basis(Vector3.UP,a)*Vector3(0,0,1)
			var tire:=MeshInstance3D.new();var mesh:=CylinderMesh.new()
			mesh.top_radius=.37 if not military else .47;mesh.bottom_radius=mesh.top_radius;mesh.height=.26;mesh.radial_segments=28
			tire.mesh=mesh;tire.material_override=materials["rubber"];tire.position=wheel;tire.quaternion=Quaternion(Vector3.UP,axle);add_child(tire)
			var hub:=MeshInstance3D.new();var hm:=CylinderMesh.new()
			hm.top_radius=.21;hm.bottom_radius=.21;hm.height=.275;hm.radial_segments=24
			hub.mesh=hm;hub.material_override=materials["chrome"];hub.position=wheel;hub.quaternion=tire.quaternion;add_child(hub)
			for k in range(5):
				var t:=float(k)/5.*TAU
				box(local_pos(p,Vector3(x+cos(t)*.118,.34+sin(t)*.118,side*(width*.46+.149)),a),Vector3(.055,.055,.021),"wreck",false,a)
		for local_x in [-length*.13,length*.12]:
			box(local_pos(p,Vector3(local_x,.91,side*(width*.50+.013)),a),Vector3(.17,.034,.025),"chrome",false,a)
		box(local_pos(p,Vector3(0,.78,side*(width*.50+.016)),a),Vector3(.016,.33,.017),"tower_shadow",false,a)
		# Pillars of the inert cabin window shell.
		beam(local_pos(p,Vector3(0,1.02,side*width*.42),a),local_pos(p,Vector3(0,roof_height-.07,side*width*.35),a),.045,paint)
		box(local_pos(p,Vector3(length*.47,.70,side*width*.34),a),Vector3(.075,.12,.32),"darkglass",false,a)
		box(local_pos(p,Vector3(-length*.47,.70,side*width*.34),a),Vector3(.075,.11,.28),"red",false,a)
	box(local_pos(p,Vector3(length*.49,.49,0),a),Vector3(.10,.12,width*.83),"chrome",false,a+.07)
	box(local_pos(p,Vector3(-length*.49,.47,0),a),Vector3(.10,.11,width*.81),"black",false,a)
	# Dented outer panel and scattered noninteractive scraps.
	box(local_pos(p,Vector3(length*.39,.91,0),a),Vector3(length*.21,.07,width*.79),"rust",false,a+.16)
	for k in range(3):
		box(local_pos(p,Vector3(length*.53+k*.20,.032, .27+k*.14),a),Vector3(.21,.05,.13),"wreck",false,a+k*.31)

func tower(p:Vector3,w:float,d:float,h:float,style:int,collide:bool=true) -> void:
	tower_count+=1
	var glass:String=["glass","glass2","glass3"][style]
	var podium_h:=3.8
	# The collision footprint remains unchanged; the tower's visual crown and facade vary.
	box(p+Vector3(0,podium_h*.5,0),Vector3(w+1.2,podium_h,d+1.2),"tower_shadow",collide)
	box(p+Vector3(0,podium_h+.09,0),Vector3(w+1.75,.30,d+1.75),"tower_aluminum")
	var height:=h-podium_h
	var main_h:=height*(.79 if style==1 else (.90 if style==2 else 1.))
	box(p+Vector3(0,podium_h+main_h*.5,0),Vector3(w,main_h,d),glass,collide)
	facade_ribs(p,w,d,podium_h,main_h,style)
	if main_h<height:
		var inset:=.80 if style==1 else .89
		var top_h:=height-main_h
		box(p+Vector3(0,podium_h+main_h+top_h*.5,0),Vector3(w*inset,top_h,d*inset),glass)
		facade_ribs(p,w*inset,d*inset,podium_h+main_h,top_h,style)
		box(p+Vector3(0,podium_h+main_h,0),Vector3(w+.19,.28,d+.19),"tower_aluminum")
	# Varied architectural crowns, roof terraces and technical penthouses.
	if style==1:
		box(p+Vector3(-w*.08,h+1.75,0),Vector3(w*.55,3.5,d*.68),"tower_shadow")
		for j in range(5):
			box(p+Vector3(-w*.27+j*w*.10,h+1.75,d*.35),Vector3(.12,3.5,.16),"tower_aluminum")
		cylinder(p+Vector3(0,h+5.4,0),.15,3.8,"chrome",Vector3.ZERO,.04)
	elif style==2:
		box(p+Vector3(0,h+.24,0),Vector3(w*.91,.46,d*.91),"tower_aluminum")
		box(p+Vector3(0,h+1.1,0),Vector3(w*.57,1.8,d*.6),"tower_shadow")
	else:
		box(p+Vector3(0,h+.4,0),Vector3(w+.2,.8,d+.2),"concrete")
		box(p+Vector3(0,h+1.2,0),Vector3(w*.48,1.8,d*.55),"frame")
	for side in [-1,1]:
		for j in range(int(w/2.4)):
			var xx:float=-w*.5+1.3+j*2.4
			box(p+Vector3(xx,1.64,side*(d*.5+.64)),Vector3(1.91,2.55,.12),"darkglass")
			box(p+Vector3(xx-1.06,1.85,side*(d*.5+.70)),Vector3(.21,3.42,.33),"tower_aluminum")
			box(p+Vector3(xx,2.94,side*(d*.5+.82)),Vector3(2.02,.13,.38),"tower_aluminum")
		box(p+Vector3(0,3.13,side*(d*.5+.82)),Vector3(w,.24,.6),"tower_aluminum")
	# Warm and cool architectural edge lighting, not full-building neon outlines.
	var led_mat:String=["neon_warm","neon_cyan","neon_ice"][style]
	if tower_count%6==0:led_mat="neon_magenta"
	for side in [-1,1]:
		night_strip(p+Vector3(side*(w*.5+.09),podium_h+main_h*.52,d*.5+.10),Vector3(.14,main_h*.83,.14),led_mat)
		night_strip(p+Vector3(side*(w*.5+.09),podium_h+main_h*.52,-d*.5-.10),Vector3(.14,main_h*.83,.14),led_mat)
	night_strip(p+Vector3(0,h+.13,d*.5*(.8 if style==1 else .91)+.12),Vector3(w*.76,.14,.12),led_mat)
	if collide:
		# Pool of light at the entrance only; bounded range for performance.
		var light:=OmniLight3D.new()
		light.position=p+Vector3(0,2.85,d*.5+1.0)
		light.omni_range=7.;light.light_color=Color("#ffddb1");light.light_energy=1.15
		night_lights.add_child(light)
		night_strip(p+Vector3(0,2.97,d*.5+.98),Vector3(w*.72,.07,.09),"neon_warm")

func facade_ribs(p:Vector3,w:float,d:float,y:float,h:float,style:int)->void:
	var width:=.14 if style==0 else .085
	for x in [-1,1]:
		for z in [-1,1]:
			box(p+Vector3(x*w*.5,y+h*.5,z*d*.5),Vector3(.18 if style==1 else .34,h,.18 if style==1 else .34),"tower_aluminum")
	var rows:=int(h/3.1)
	for i in range(1,rows+1):
		var yy:=y+i*3.1
		box(p+Vector3(0,yy,0),Vector3(w+.18,.095 if i%5!=0 else .21,d+.18),"tower_aluminum")
	for i in range(1,int(w/2.1)+1):
		var x:float=-w*.5+i*2.1
		if x>w*.5-.25:continue
		for side in [-1,1]:
			box(p+Vector3(x,y+h*.5,side*(d*.5+.05)),Vector3(width,h,.11),"tower_aluminum")
	for i in range(1,int(d/2.1)+1):
		var z:float=-d*.5+i*2.1
		if z>d*.5-.25:continue
		for side in [-1,1]:
			box(p+Vector3(side*(w*.5+.05),y+h*.5,z),Vector3(.11,h,width),"tower_aluminum")

func night_strip(pos:Vector3,size:Vector3,mat:String)->void:
	var mi:=MeshInstance3D.new();var m:=BoxMesh.new();m.size=size
	mi.mesh=m;mi.material_override=materials[mat];mi.position=pos
	neon_group.add_child(mi)

func stone_house(p:Vector3,w:float,d:float,style:int) -> void:
	houses.append(p)
	# Floor and separate wall segments create actual openings.
	var m:="stone" if style==0 else "stone2"
	var h:=3.65
	var half:=w*.5
	var door:=2.7
	var wall:=.36
	box(p+Vector3(0,.04,0),Vector3(w,.11,d),"paver",false)
	box(p+Vector3(0,h*.5,-d*.5),Vector3(w,h,wall),m,true)
	for side in [-1,1]:
		box(p+Vector3(side*half,h*.5,0),Vector3(wall,h,d),m,true)
		var span:float=(w-door)*.5
		box(p+Vector3(side*(door*.5+span*.5),h*.5,d*.5),Vector3(span,h,wall),m,true)
		box(p+Vector3(side*(door*.5+.05),1.38,d*.5+.22),Vector3(.28,2.76,.48),"plaster")
		box(p+Vector3(side*(half-.40),h*.5,d*.5+.25),Vector3(.32,h,.38),"plaster")
	box(p+Vector3(0,3.18,d*.5),Vector3(door,.94,wall),m,true)
	box(p+Vector3(0,2.81,d*.5+.29),Vector3(door+.45,.22,.42),"plaster")
	# Carved stone entry trim and framed ground floor windows.
	for j in range(9):
		var theta:=PI*float(j)/8.
		box(p+Vector3(cos(theta)*1.52,2.66+sin(theta)*.75,d*.5+.24),Vector3(.33,.26,.25),"plaster")
	for side in [-1,1]:
		var xx:float=side*(door*.5+(w-door)*.26)
		box(p+Vector3(xx,1.74,d*.5+.23),Vector3(1.20,1.47,.17),"plaster")
		box(p+Vector3(xx,1.74,d*.5+.34),Vector3(.92,1.18,.08),"door")
		for n in range(3):box(p+Vector3(xx-.29+n*.29,1.74,d*.5+.4),Vector3(.055,1.22,.07),"wood")
		box(p+Vector3(xx,1.74,d*.5+.4),Vector3(.96,.075,.07),"wood")
		box(p+Vector3(xx,1.05,d*.5+.38),Vector3(1.4,.13,.36),"plaster")
	# Interior divider, furnishings, lamps. Doorway remains walkable.
	box(p+Vector3(-half*.48,1.25,-.65),Vector3(half-.6,2.5,.24),"plaster",true)
	box(p+Vector3(half*.67,1.25,-.65),Vector3(half*.55,2.5,.24),"plaster",true)
	box(p+Vector3(0,.08,-2.7),Vector3(w*.53,.025,3.3),"rug")
	box(p+Vector3(0,.12,-2.7),Vector3(w*.45,.025,.07),"roadstripe")
	# Wooden ceiling beams and storage/seat niches near the entrance.
	for j in range(5):
		box(p+Vector3(0,3.49,-d*.40+j*d*.20),Vector3(w-.4,.14,.17),"wood")
	for side in [-1,1]:
		box(p+Vector3(side*(half-.53),.40,1.75),Vector3(.70,.8,2.25),"wood",true)
		box(p+Vector3(side*(half-.53),.84,1.75),Vector3(.76,.17,2.27),"rug")
		box(p+Vector3(side*(half-.28),1.1,1.75),Vector3(.19,.37,2.25),"rug")
		box(p+Vector3(side*(half-.22),2.07,1.75),Vector3(.12,.95,1.15),"door")
		box(p+Vector3(side*(half-.29),2.07,1.75),Vector3(.10,.95,.08),"wood")
		box(p+Vector3(side*(half-.29),2.07,1.75),Vector3(.10,.08,1.15),"wood")
	box(p+Vector3(0,.12,2.65),Vector3(w*.46,.04,2.2),"rug")
	for j in range(4):box(p+Vector3(0,.145,1.77+j*.58),Vector3(w*.40,.025,.055),"roadstripe")
	box(p+Vector3(-half+1.05,.63,-d*.5+1.0),Vector3(1.25,1.25,1.05),"wood",true)
	box(p+Vector3(half-1.1,.44,-d*.5+1.2),Vector3(1.65,.88,.85),"wood",true)
	box(p+Vector3(half-1.08,1.01,-d*.5+1.2),Vector3(1.85,.13,1.05),"plaster")
	box(p+Vector3(-half+1.12,.31,d*.5-1.40),Vector3(1.35,.62,1.0),"wood",true)
	for i in range(3):
		box(p+Vector3(-half+1.12,.35+i*.14,d*.5-1.40),Vector3(1.40,.045,1.04),"black")
	box(p+Vector3(0,h+.12,0),Vector3(w+.55,.25,d+.55),"plaster",true,0.,false)
	# Upper stone façade with decorative windows and parapet.
	var upper_h:=3.05 if style==0 else 2.65
	box(p+Vector3(0,h+.25+upper_h*.5,0),Vector3(w*.95,upper_h,d*.95),m,false)
	var roof_y:=h+upper_h+.5
	box(p+Vector3(0,roof_y,0),Vector3(w+.36,.35,d+.36),"plaster")
	for side in [-1,1]:
		for n in range(3):
			var xx:float=-w*.29+n*w*.29
			var zz:float=-d*.28+n*d*.28
			box(p+Vector3(xx,h+1.55,side*(d*.475+.05)),Vector3(1.12,1.48,.10),"plaster")
			box(p+Vector3(xx,h+1.54,side*(d*.475+.12)),Vector3(.82,1.18,.10),"door")
			box(p+Vector3(xx,h+1.53,side*(d*.475+.19)),Vector3(.07,1.20,.075),"wood")
			box(p+Vector3(xx,h+1.53,side*(d*.475+.19)),Vector3(.88,.07,.07),"wood")
			box(p+Vector3(side*(w*.475+.10),h+1.52,zz),Vector3(.10,1.43,1.08),"plaster")
			box(p+Vector3(side*(w*.475+.15),h+1.52,zz),Vector3(.12,1.12,.82),"door")
		box(p+Vector3(side*(w*.5),roof_y+.41,0),Vector3(.30,.8,d+.3),m)
		box(p+Vector3(0,roof_y+.41,side*(d*.5)),Vector3(w+.3,.8,.30),m)
	for side in [-1,1]:
		for i in range(6):
			box(p+Vector3(-w*.43+i*w*.172,roof_y+.94,side*d*.5),Vector3(.42,.3,.42),"plaster")
	# Over-door awning, entrance threshold and first-floor interior light.
	box(p+Vector3(0,2.98,d*.5+.68),Vector3(3.65,.15,1.1),"awning")
	box(p+Vector3(0,.08,d*.5+.34),Vector3(door+.35,.13,.7),"plaster")
	box(p+Vector3(0,3.25,-.7),Vector3(.45,.09,.45),"warm")
	var light:=OmniLight3D.new();light.position=p+Vector3(0,2.95,-.7);light.omni_range=8.;light.light_color=Color("#ffd7a4");light.light_energy=1.4;add_child(light)

func local_pos(base:Vector3,p:Vector3,a:float)->Vector3:
	return base+Basis(Vector3.UP,a)*p

func container(p:Vector3,len_:float,h:float,mat:String,a:float) -> void:
	var w:=2.65
	box(p+Vector3(0,h*.5,0),Vector3(len_,h,w),mat,true,a)
	for side in [-1,1]:
		for i in range(int(len_/.24)):
			var x:float=-len_*.5+.12+i*.24
			box(local_pos(p,Vector3(x,h*.5,side*(w*.5+.025)),a),Vector3(.065,h-.24,.07),mat,false,a)
		for yy in [.12,h-.12]:
			box(local_pos(p,Vector3(0,yy,side*(w*.5+.065)),a),Vector3(len_+.09,.19,.13),"frame",false,a)
	for side in [-1,1]:
		for z in [-w*.43,w*.43]:
			box(local_pos(p,Vector3(side*(len_*.5+.05),h*.5,z),a),Vector3(.13,h,.16),"frame",false,a)
	for z in [-.72,.72]:
		box(local_pos(p,Vector3(len_*.5+.09,h*.5,z),a),Vector3(.08,h-.35,.06),"chrome",false,a)
		box(local_pos(p,Vector3(len_*.5+.12,h*.43,z),a),Vector3(.16,.08,.37),"frame",false,a)

func trailer(p:Vector3,mat:String,a:float) -> void:
	container(p+Vector3(0,.95,0),9.5,2.75,mat,a)
	box(local_pos(p,Vector3(0,.74,0),a),Vector3(9.8,.24,2.65),"frame",true,a)
	box(local_pos(p,Vector3(-5.28,.62,0),a),Vector3(1.15,.18,1.3),"frame",false,a)
	for x in [-3.15,-2.15,2.45]:
		for s in [-1,1]:
			var wheel_p:=local_pos(p,Vector3(x,.49,s*1.12),a)
			cylinder(wheel_p,.48,.34,"rubber",Vector3(PI*.5,a,0),.48,20)
			cylinder(wheel_p+Basis(Vector3.UP,a)*Vector3(0,0,s*.185),.24,.035,"chrome",Vector3(PI*.5,a,0),.24,16)
	for s in [-1,1]:
		box(local_pos(p,Vector3(4.55,.36,s*.92),a),Vector3(.12,.72,.14),"chrome")
		box(local_pos(p,Vector3(-4.8,.87,s*1.1),a),Vector3(.09,.15,.27),"red")

func crate_stack(p:Vector3) -> void:
	for i in range(3):
		var pp:=p+Vector3(i%2*1.22,.54+int(i/2)*1.06,0)
		box(pp,Vector3(1.10,1.05,1.12),"wood",true)
		for a in [-1,1]:
			box(pp+Vector3(a*.49,0,.58),Vector3(.10,1.13,.07),"container_sand")
			box(pp+Vector3(0,a*.48,.58),Vector3(1.10,.09,.07),"container_sand")

func palm(p:Vector3) -> void:
	cylinder(p+Vector3(0,2.0,0),.17,4.0,"bark",Vector3.ZERO,.10,12)
	for j in range(12):
		cylinder(p+Vector3(0,.35+j*.29,0),.18-j*.005,.043,"bark",Vector3.ZERO,.18-j*.005,10)
	# Tapering curved fronds with individual leaflets, as actual triangle geometry.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf_mat:=StandardMaterial3D.new();leaf_mat.vertex_color_use_as_albedo=true;leaf_mat.cull_mode=BaseMaterial3D.CULL_DISABLED;leaf_mat.roughness=.89
	st.set_material(leaf_mat)
	for i in range(11):
		var a:=float(i)/11.*TAU;var dir:=Vector3(cos(a),0,sin(a));var side:=Vector3(-sin(a),0,cos(a));var crown:=p+Vector3(0,4.10,0)
		var length:=2.1+float(i%3)*.18
		for j in range(12):
			var t:=float(j)/12.;var t2:=float(j+1)/12.
			var c:=crown+dir*length*t+Vector3.UP*(sin(t*PI)*.53-t*t*.60)
			var c2:=crown+dir*length*t2+Vector3.UP*(sin(t2*PI)*.53-t2*t2*.60)
			var width:=sin(t*PI)*.09+.016
			var width2:=sin(t2*PI)*.09+.009
			var color:=Color("#52633d").lerp(Color("#7a8b50"),float(i%4)/4.)
			tri(st,c-side*width,c+side*width,c2+side*width2,color)
			tri(st,c-side*width,c2+side*width2,c2-side*width2,color)
			if j>0 and j<11:
				var spread:=sin(t*PI)*.47+.08
				for sign_ in [-1,1]:
					var tip:Vector3=c+side*spread*sign_+dir*.31+Vector3.DOWN*.18
					var base1:=c-dir*.08;var base2:=c+dir*.08
					var mid:Vector3=c.lerp(tip,.43)+Vector3.UP*.04
					tri(st,base1,mid,tip,color.lightened(.08))
					tri(st,base2,tip,mid,color)
	st.generate_normals()
	var mi:=MeshInstance3D.new();mi.mesh=st.commit();add_child(mi)
	box(p+Vector3(0,.18,0),Vector3(1.25,.36,1.25),"concrete",true)

func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,col:Color)->void:
	for q in [a,b,c]:st.set_color(col);st.add_vertex(q)

func landmark(p:Vector3,height:float)->void:
	# Original tapered glass skyline shape, not a replica of a real tower.
	var y:=0.
	for j in range(5):
		var hh:float=height*[.34,.25,.18,.14,.09][j]
		var r:=7.1-float(j)*.97
		var rr:=r-.57
		cylinder(p+Vector3(0,y+hh*.5,0),r,hh,"glass2",Vector3.ZERO,rr,12)
		for k in range(int(hh/3.0)+1):
			var t:float=float(k)*3./hh
			var band_r:=lerpf(r,rr,clampf(t,0.,1.))+.045
			cylinder(p+Vector3(0,y+k*3.,0),band_r,.14,"frame",Vector3.ZERO,band_r,12)
		for k in range(12):
			var a:=float(k)/12.*TAU
			beam(p+Vector3(cos(a)*r,y,sin(a)*r),p+Vector3(cos(a)*rr,y+hh,sin(a)*rr),.064,"chrome")
		y+=hh
	cylinder(p+Vector3(0,height+2.8,0),.33,5.6,"chrome",Vector3.ZERO,.09,10)

func lamp_site_clear(p:Vector3)->bool:
	for rect in obstacle_rects:
		if rect.has_point(Vector2(p.x,p.z)):return false
	return true

func make_lamp_halo()->ImageTexture:
	var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var d:float=Vector2(x-31.5,y-31.5).length()/31.5
			var a:float=pow(maxf(1.-d,0.),2.7)*.47
			img.set_pixel(x,y,Color(1.,.76,.42,a))
	return ImageTexture.create_from_image(img)

func lamp(p:Vector3,inward:Vector3) -> void:
	var height:=6.3
	var head:=p+inward*1.42+Vector3.UP*(height+.14)
	var fixture_yaw:=atan2(-inward.z,inward.x)
	var light:=SpotLight3D.new();light.name="StreetLamp_%02d"%(street_lamps.size()+1)
	light.position=head-Vector3.UP*.08
	light.spot_range=20.;light.spot_angle=61.;light.spot_attenuation=1.35
	light.light_color=Color("#ffe1bd");light.light_energy=3.6
	# Road materials use a separate static fill map so long batched meshes remain lit
	# on GL Compatibility too; local spots illuminate nearby 3D surfaces.
	light.shadow_enabled=false
	night_lights.add_child(light)
	light.look_at(p+inward*5.4,Vector3.UP)
	street_lamps.append(light)
	var center:=p+inward*4.8
	lamp_pools.append(Vector4(center.x,center.z,inward.x,inward.z))
	# Modern curved arm and long, broad LED fixture.
	cylinder(p+Vector3.UP*(height*.5),.075,height,"frame",Vector3.ZERO,.048,16)
	var elbow:=p+Vector3.UP*(height-.25)+inward*.35
	var arm:=p+Vector3.UP*height+inward*.86
	beam(p+Vector3.UP*(height-.65),elbow,.052,"frame")
	beam(elbow,arm,.048,"frame")
	beam(arm,head,.044,"frame")
	box(head,Vector3(.80,.13,.33),"frame",false,fixture_yaw)
	box(head-Vector3.UP*.082,Vector3(.70,.05,.27),"lamp_day",false,fixture_yaw)
	box(p+Vector3.UP*.16,Vector3(.38,.32,.38),"concrete")
	# Subtle emissive glow only around the lamp head; depth-tested, no fullscreen flare.
	if lamp_halo==null:lamp_halo=make_lamp_halo()
	var halo:=Sprite3D.new();halo.texture=lamp_halo;halo.pixel_size=.024
	halo.position=head-Vector3.UP*.06;halo.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	halo.shaded=false;halo.modulate=Color(1.,1.,1.,.80)
	night_lights.add_child(halo)

func build_street_lightmap()->void:
	# A compact, world-space static illumination field from the actual lamp positions.
	# Used only on ground surfaces, with soft overlapping pools and no floating geometry.
	var n:=STREET_LIGHTMAP_SIZE
	var extent:=STREET_LIGHTMAP_EXTENT
	var data:=PackedFloat32Array();data.resize(n*n)
	for lamp_data in lamp_pools:
		var c:=Vector2(lamp_data.x,lamp_data.y)
		var direction:=Vector2(lamp_data.z,lamp_data.w)
		var side:=Vector2(-direction.y,direction.x)
		for iy in range(maxi(0,int((c.y-10.+extent)/(extent*2.)*n)),mini(n,int((c.y+10.+extent)/(extent*2.)*n)+1)):
			for ix in range(maxi(0,int((c.x-10.+extent)/(extent*2.)*n)),mini(n,int((c.x+10.+extent)/(extent*2.)*n)+1)):
				var q:=Vector2((float(ix)+.5)/n*extent*2.-extent,(float(iy)+.5)/n*extent*2.-extent)-c
				var r2:=pow(q.dot(direction)/7.4,2.)+pow(q.dot(side)/8.9,2.)
				var f:=pow(maxf(0.,1.-r2),1.65)*.88
				data[iy*n+ix]+=f
	var img:=Image.create(n,n,false,Image.FORMAT_R8)
	for y in range(n):
		for x in range(n):
			var value:=clampf(data[y*n+x],0.,1.)
			img.set_pixel(x,y,Color(value,value,value,1.))
	street_lightmap=ImageTexture.create_from_image(img)
	for key in ["asphalt","paver","white","roadstripe","concrete","stone_trim","drain"]:
		var mat:ShaderMaterial=materials.get(key) as ShaderMaterial
		if mat:
			mat.set_shader_parameter("street_lightmap",street_lightmap)
			mat.set_shader_parameter("street_ground_gain",1.55 if key in ["asphalt","paver"] else .62)
	print("STREET LIGHTING: ",street_lamps.size()," LED lamps, ",n,"x",n," ground illumination map")

func planter(p:Vector3) -> void:
	box(p+Vector3(0,.35,0),Vector3(3.6,.7,1.35),"stone2",true)
	for i in range(5):
		cylinder(p+Vector3(-1.4+i*.7,.95,0),.40,.62,"leaf",Vector3.ZERO,.27,8)

func create_batches() -> void:
	for key in batches:
		var poses:Array=batches[key]
		var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
		var mesh:=BoxMesh.new();mesh.size=Vector3.ONE;mesh.material=materials[key]
		mm.mesh=mesh;mm.instance_count=poses.size()
		for i in range(poses.size()):mm.set_instance_transform(i,poses[i])
		var mi:=MultiMeshInstance3D.new();mi.name="Batch_"+key;mi.multimesh=mm;add_child(mi)

func build_grid() -> void:
	grid.region=Rect2i(-53,-53,107,107)
	grid.cell_size=Vector2.ONE
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for rect in obstacle_rects:
		for x in range(maxi(-53,int(floor(rect.position.x))),mini(53,int(ceil(rect.end.x)))+1):
			for z in range(maxi(-53,int(floor(rect.position.y))),mini(53,int(ceil(rect.end.y)))+1):
				if rect.has_point(Vector2(x,z)):grid.set_point_solid(Vector2i(x,z),true)
	nav_valid=true

func nearest_cell(p:Vector3)->Vector2i:
	var cell:=Vector2i(clampi(roundi(p.x),-53,53),clampi(roundi(p.z),-53,53))
	if not grid.is_point_solid(cell):return cell
	for r in range(1,5):
		for x in range(-r,r+1):
			for z in range(-r,r+1):
				var v:=cell+Vector2i(x,z)
				if grid.is_in_boundsv(v) and not grid.is_point_solid(v):return v
	return Vector2i(0,35)

func route(a:Vector3,b:Vector3)->PackedVector2Array:
	return grid.get_point_path(nearest_cell(a),nearest_cell(b))

func spawn_positions(count:int,round_num:int) -> Array[Vector3]:
	var result:Array[Vector3]=[]
	var srng:=RandomNumberGenerator.new();srng.seed=1123+round_num*157
	var origin:=nearest_cell(spawn)
	var attempts:=0
	while result.size()<count and attempts<5000:
		attempts+=1
		var c:=Vector2i(srng.randi_range(-49,49),srng.randi_range(-49,29))
		if grid.is_point_solid(c) or Vector2(c).distance_to(Vector2(origin))<13.:continue
		var p:=Vector3(c.x,.08,c.y)
		var close:=false
		for other in result:
			if p.distance_to(other)<3.3:close=true;break
		if close or grid.get_id_path(c,origin).is_empty():continue
		result.append(p)
	return result
