extends Control
var game:Node
var tick:=0.0
func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func _process(delta:float)->void:
	if not is_visible_in_tree():return
	tick+=delta
	if tick>.1:tick=0.;queue_redraw()
func point(p:Vector3)->Vector2:
	return Vector2(16.,16.)+Vector2((p.x+55.)/110.,(p.z+55.)/110.)*(size-Vector2(32.,32.))
func _draw()->void:
	if not game or not is_instance_valid(game.hero):return
	var rect:=Rect2(Vector2.ZERO,size)
	draw_rect(rect,Color(0.045,.073,.082,.91),true)
	draw_rect(rect,Color("#4a5e60"),false,1.)
	var center:=point(Vector3.ZERO)
	var scale_=(size.x-32.)/110.
	draw_rect(Rect2(Vector2(center.x-7.*scale_,16.),Vector2(14.*scale_,size.y-32.)),Color("#55605f"))
	draw_rect(Rect2(Vector2(16.,center.y-8.5*scale_),Vector2(size.x-32.,13.*scale_)),Color("#55605f"))
	for h in game.city.houses:
		var p:=point(h)
		draw_rect(Rect2(p-Vector2(9.,9.),Vector2(18.,18.)),Color("#b29470"))
	for obj in [Vector3(20,0,-25),Vector3(39,0,-31),Vector3(38,0,-12),Vector3(20,0,-43),Vector3(-20,0,-38),Vector3(-40,0,-40)]:
		draw_rect(Rect2(point(obj)-Vector2(10.,10.),Vector2(20.,20.)),Color("#607984"))
	for g in game.guard_list:
		if is_instance_valid(g) and g.alive:
			draw_circle(point(g.global_position),2.8,Color("#ee8b71"))
	var pp:=point(game.hero.global_position)
	var direction:=Vector2(sin(game.hero.visual.rotation.y),cos(game.hero.visual.rotation.y))
	var side:=Vector2(-direction.y,direction.x)
	draw_colored_polygon(PackedVector2Array([pp+direction*7.,pp-direction*4.+side*4.,pp-direction*4.-side*4.]),Color("#ffdb8b"))
	draw_line(Vector2(16.,16.),Vector2(size.x-16.,16.),Color("#89938b"),1.)
