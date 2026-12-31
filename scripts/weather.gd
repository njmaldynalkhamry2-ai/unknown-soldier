extends Node3D
## Four authored weather presets. Rain is cosmetic; round progress is unchanged.
var environment: Environment
var sun: DirectionalLight3D
var city: Node3D
var camera: Camera3D
var sky_material: ProceduralSkyMaterial
var rain: GPUParticles3D
var preset := 0
const NAMES := ["مشمس", "غروب", "مطر", "ليل"]
const PRESETS := [
	["#5686b3", "#c8dce7", "#aab3a5", "#ffe5bb", 1.22, .98, .0014, .56, Vector3(-55,-38,0)],
	["#423e72", "#f3a477", "#927477", "#ffac69", 1.07, .99, .003, .37, Vector3(-12,-65,0)],
	["#394b5d", "#84939e", "#66747b", "#b7c7d5", .50, .91, .009, .55, Vector3(-40,-30,0)],
	["#10182d", "#354b70", "#303d52", "#6f8dbd", .42, 1.03, .004, .59, Vector3(-28,65,0)]
]

func setup(env: Environment, light: DirectionalLight3D, world: Node3D, cam: Camera3D) -> void:
	environment=env;sun=light;city=world;camera=cam
	sky_material=env.sky.sky_material as ProceduralSkyMaterial
	create_rain()
	apply(0)

func create_rain() -> void:
	rain=GPUParticles3D.new()
	rain.name="LocalRain"
	rain.amount=1250
	rain.lifetime=1.15
	rain.visibility_aabb=AABB(Vector3(-24,-12,-24),Vector3(48,30,48))
	var pm:=ParticleProcessMaterial.new()
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents=Vector3(19,1,19)
	pm.direction=Vector3(.15,-1,0)
	pm.spread=3.
	pm.gravity=Vector3(0,-18,0)
	pm.initial_velocity_min=15.
	pm.initial_velocity_max=22.
	pm.scale_min=.65
	pm.scale_max=1.25
	rain.process_material=pm
	var mesh:=BoxMesh.new()
	mesh.size=Vector3(.012,.38,.012)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(.62,.77,.91,.50)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material=mat
	rain.draw_pass_1=mesh
	add_child(rain)
	rain.emitting=false

func apply(index:int) -> void:
	if not is_instance_valid(environment):return
	preset=clampi(index,0,3)
	var p:Array=PRESETS[preset]
	sky_material.sky_top_color=Color(p[0]);sky_material.sky_horizon_color=Color(p[1])
	sky_material.ground_horizon_color=Color(p[2]);sky_material.ground_bottom_color=Color(p[0]).darkened(.25)
	environment.ambient_light_color=Color(p[1]).lerp(Color(p[2]),.36);environment.ambient_light_energy=float(p[7])
	environment.tonemap_exposure=float(p[5]);environment.fog_light_color=Color(p[1]);environment.fog_density=float(p[6])
	sun.light_color=Color(p[3]);sun.light_energy=float(p[4]);sun.rotation_degrees=p[8]
	rain.emitting=preset==2
	rain.visible=preset==2
	city.set_weather(preset)

func _process(_delta:float)->void:
	if rain and rain.emitting and is_instance_valid(camera):
		rain.global_position=camera.global_position+Vector3.UP*9.
