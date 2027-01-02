extends SceneTree
var world; var car; var area; var cl
var t0 := 0; var tot := []; var wh := []; var pl := []; var dirty := []
class First extends Node:
	var o
	func _physics_process(_d): o.t0 = Time.get_ticks_usec(); o.area.snow.tw=0; o.area.snow.tp=0
class Last extends Node:
	var o
	func _physics_process(_d):
		o.tot.append(Time.get_ticks_usec()-o.t0); o.wh.append(o.area.snow.tw); o.pl.append(o.area.snow.tp); o.dirty.append(o.area.snow.dirty.size()); o.area.snow.dirty.clear()
func _initialize(): call_deferred("go")
func st(a): 
	var b: Array = a.duplicate(); b.sort(); var s := 0.0
	for x in b: s += x
	return "mean %d p95 %d max %d" % [s/b.size(),b[int(b.size()*.95)],b[-1]]
func place(s,lat,ang,v,slide:=0.0):
	var pt: Dictionary = cl.point_at(s); var fw := Vector3(pt.heading.x,0,pt.heading.y); var p: Vector3 = pt.pos+fw.cross(Vector3.UP)*lat
	p.y = area.height_at(p.x,p.z)+0.5; var d := fw.rotated(Vector3.UP,-ang)
	car.global_transform = Transform3D(Basis.looking_at(d.rotated(Vector3.UP,slide)),p); car.linear_velocity=d*v; car.angular_velocity=Vector3.ZERO; car._prev_vel=d*v
	for w in car.get_wheels(): w.omega=v/car.wheel_radius
	area.snow.last.clear()
func go():
	world = load("res://main.tscn").instantiate(); root.add_child(world)
	car = world._car; area = world._stage_area
	for i in 150: await physics_frame
	cl = area.gen.centreline
	area.snow = load("res://tools/snow/probes/timed_field.gd").new(area)
	area.chunks.prime(car.global_position)
	var f := First.new(); f.o=self; f.process_physics_priority=-9999; root.add_child(f)
	var l := Last.new(); l.o=self; l.process_physics_priority=9999; root.add_child(l)
	for c in [["road",0.0,0.0,25.0,0.0],["road drift",0.0,0.0,25.0,0.6],["bank along",1.0,0.0,25.0,0.0],["bank sideways",1.0,0.1,25.0,1.2],["bank dive",0.0,0.45,28.0,0.0]]:
		place(520.0,0,0,0); for i in 100: await physics_frame
		var half: float = cl.point_at(520.0).width*0.5
		place(520.0,(half+0.6)*c[1],c[2],c[3],c[4]); 
		for a in [tot,wh,pl,dirty]: a.clear()
		Input.action_press("throttle",0.7)
		for i in 120: await physics_frame
		Input.action_release("throttle")
		print("COST %-14s tick us %s | wheels %s | plough %s | dirty tiles %s | v end %.1f" % [c[0],st(tot),st(wh),st(pl),st(dirty),car.linear_velocity.length()])
	# upload, CPU side only
	var t = area.snow.Tile.new(); var a := Time.get_ticks_usec()
	for i in 200: Image.create_from_data(130,130,false,Image.FORMAT_RF,t.h.to_byte_array())
	print("COST upload image per tile us ",(Time.get_ticks_usec()-a)/200.0)
	quit()
