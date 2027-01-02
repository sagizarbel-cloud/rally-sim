extends SceneTree
## Godot --headless --path . --fixed-fps 120 --script res://tests/test_snow_shakedown.gd -- --map=snow-shakedown
var world
var car
var area
var snow
var cl
var bad := 0

func _initialize():
	call_deferred("go")

func ok(condition: bool, label: String):
	if not condition:
		print("FAIL ",label)
		bad += 1

func go():
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	car = world._car
	area = world._stage_area
	for flag in OS.get_cmdline_user_args():
		if flag == "--map=rally-loop" or flag == "--map=shakedown":
			await legacy(flag.substr(6))
			quit(int(bad>0))
			return
	var tt = world.get_node("TimeTrial")
	for i in 5: await physics_frame
	tt._switch_circuit(5)
	for i in 150: await physics_frame
	snow = area.snow
	cl = area.gen.centreline
	ok(car.car_model == 3 and snow != null,"winter v6")
	var dry := StageGen.new(StageDef.named("SHAKEDOWN"))
	dry.generate()
	ok(cl.fingerprint() == dry.centreline.fingerprint(),"same winter road")
	ok(area.def.duplicate_def().snow,"winter definition copy")
	ok(world.get_node("PaceNotes").notes_of("SNOW SHAKEDOWN").size()>10,"winter pace notes")
	await banks()
	await deep_banks()
	await snow_passes()
	if OS.get_cmdline_user_args().has("--banks-only"):
		print("PASS SNOW BANKS" if bad==0 else "%d FAILED" % bad)
		quit(int(bad>0))
		return
	await drive(tt,0)
	await drive(tt,3)
	print("PASS SNOW SHAKEDOWN" if bad == 0 else "%d FAILED" % bad)
	quit(int(bad > 0))

# These are the complete 720-position traces printed by Godot 4.4
# at e376b27 on Apple Silicon, including the initial map transition.
func legacy(name_of_map: String):
	var baseline := {
		"rally-loop": "2bbf05d0da13239449bc28e7439be3b6debf187516cdfab011835ed033e9ea90",
		"shakedown": "81147279cfea62491938e4528a76dfea22fd06d92b7c216ff32c029814497579"
	}
	var trace := ""
	for i in 720:
		await physics_frame
		if i == 150: Input.action_press("throttle",0.55)
		if i == 460: Input.action_press("steer_left",0.18)
		trace += "PATH %d %s\n" % [i,car.global_position]
	ok(trace.sha256_text() == baseline[name_of_map],"path differs on "+name_of_map)
	if bad == 0:
		print("PASS ",name_of_map," matches 720 ticks")

func drive(tt, hour: int):
	world._tod = hour
	world._apply_tod(hour)
	car.respawn()
	tt._reset_lap(car.global_position)
	tt._last[5] = 0
	for i in 150: await physics_frame
	var far := 0.0
	var worst := 0.0
	for i in 80000:
		var p: Vector3 = car.global_position
		var np: Dictionary = cl.nearest_point(p.x,p.z)
		var s: float = np.s
		if i%3000 == 0: print("RUN ",hour," ",i," ",s," ",car.linear_velocity.length()," ",np.lateral)
		if s < far-5 or absf(np.lateral)>6 or tt._last[5]>0:
			break
		far = maxf(far,s)
		worst = maxf(worst,absf(np.lateral))
		var target: Vector3 = cl.point_at(s+8).pos
		var local: Vector3 = car.to_local(target)
		var steer := clampf(-local.x*0.19-car.angular_velocity.y*0.065,-1,1)
		Input.action_press("steer_left",maxf(0,steer))
		Input.action_press("steer_right",maxf(0,-steer))
		var speed: float = car.linear_velocity.length()
		var limit := 12.0
		for ahead in [0,8,16,24]:
			limit = minf(limit,sqrt(2.65/maxf(0.001,absf(cl.point_at(s+ahead).curvature))))
		Input.action_press("throttle",clampf(0.18+(limit-speed)*0.22,0,0.8))
		Input.action_press("brake",clampf((speed-limit-0.5)*0.16,0,0.6))
		await physics_frame
	for key in ["throttle","brake","steer_left","steer_right"]:
		Input.action_release(key)
	print("FINISH ",hour," ",tt._last[5]," worst offset ",worst," at distance ",far)
	ok(tt._last[5] > 0 and far > area.gen.timed_end_s-1,"finish with no reset")

func place(s: float, lateral: float, angle: float, speed: float, slide := 0.0):
	var point: Dictionary = cl.point_at(s)
	var f := Vector3(point.heading.x,0,point.heading.y)
	var p: Vector3 = point.pos + f.cross(Vector3.UP)*lateral
	p.y = area.height_at(p.x,p.z)+0.42
	var dir := f.rotated(Vector3.UP,-angle)
	car.global_transform = Transform3D(Basis.looking_at(dir.rotated(Vector3.UP,slide)),p)
	car.linear_velocity = dir*speed
	car._prev_vel = car.linear_velocity
	car.angular_velocity = Vector3.ZERO
	car._gear = 0
	car._damage = 0
	for w in car.get_wheels():
		w.omega = speed*cos(slide)/car.wheel_radius
		w.snow_height = 0
	snow.last.clear()

func banks():
	for s in [88.0,112.0,125.0,175.0]:
		for side in [-1,1]:
			for angle in [10,25,45]:
				for kmh in [50,90,130]:
					snow.reset()
					var half: float = cl.point_at(s).width*0.5
					place(s,side*(half-1.3),side*deg_to_rad(angle),kmh/3.6)
					var peak := 0.0
					var up := 0.0
					var rise := 0.0
					var climb := 0.0
					var distance := 0.0
					var upright := 1.0
					var moved := 0.0
					var v: float = kmh/3.6
					for i in 300:
						await physics_frame
						v = car.linear_velocity.length()
						peak = maxf(peak,snow.force_sum/car.mass/9.81)
						up = maxf(up,car.linear_velocity.y)
						upright = minf(upright,car.global_basis.y.y)
						distance += v/120.0
						moved += snow.body_flow/120.0
						var p: Vector3 = car.global_position
						# Separate climbing the grade from an upward kick. Sample
						# the unworked road under the chassis over a wheelbase.
						var dir: Vector3 = car.linear_velocity
						dir.y = 0
						var step: Vector3 = dir.normalized()*car.wheelbase*0.5
						var grade: float = (area.height_at(p.x+step.x,p.z+step.z)-area.height_at(p.x-step.x,p.z-step.z))/car.wheelbase
						# Suspension retains vertical speed after a crest.
						climb = maxf(climb,grade*dir.length())
						rise = maxf(rise,car.linear_velocity.y-climb)
						if v < 0.7*kmh/3.6 or absf(cl.nearest_point(p.x,p.z).lateral) > half+2.5:
							break
					print("BANK %d %d %d %d g %.3f up %.3f kick %.3f upright %.3f distance %.2f end %.1f body %.3f" % [s,side,angle,kmh,peak,up,rise,upright,distance,3.6*v,moved])
					ok(peak > 0.1 and peak < 3 and rise <= 1.5 and upright > 0.5,"bank impulse or roll")
					ok(moved > 0 and v < 0.95*kmh/3.6 and distance < 45,"bank slows car")
					ok(absf(snow.piled+snow.packed-snow.removed)<snow.removed*0.15,"volume")

func coast(s: float, angle := 0.0) -> float:
	place(s,0,0,80.0/3.6,angle)
	for i in 48:
		await physics_frame
	return 80.0-car.linear_velocity.length()*3.6

func snow_passes():
	var meters := 0.0
	for p in snow.patches:
		meters += p.y
	var share: float = meters/(area.gen.timed_end_s-area.gen.timed_start_s)
	print("PATCHES ",snow.patches.size()," share ",share)
	ok(snow.patches.size() in range(8,13) and share >= 0.1 and share <= 0.15,"patch distribution")
	snow.reset()
	var road: float = await coast(108)
	var point: Dictionary = cl.point_at(112)
	var side := Vector3(-point.heading.y,0,point.heading.x)
	var cut := 0.0
	var width := 0.0
	var deepest := Vector2.ZERO
	for i in range(-40,41):
		var pos: Vector3 = point.pos+side*i*0.05
		var q := Vector2(pos.x,pos.z)
		if -snow.change(q)>cut:
			deepest = q
			cut = -snow.change(q)
		if snow.change(q)<-0.002:
			width += 0.05
	ok(cut > 0.012 and cut < 0.032 and width>0.25,"rolling ruts")
	var net := stored_volume()
	ok(snow.piled > 0 and absf(net+snow.packed)<0.15*snow.piled,"stored volume")
	print("VOLUME ",snow.removed," packed ",snow.packed," lips ",snow.piled," net ",net)
	# Evict and reload the start with no respawn.
	for s in [620,112]:
		place(s,0,0,0)
		area.chunks.prime(car.global_position)
		for i in 10: await physics_frame
	ok(is_equal_approx(-snow.change(deepest),cut),"return after 508 m")
	Input.action_press("reset")
	await physics_frame
	await physics_frame
	Input.action_release("reset")
	ok(snow.change(deepest)==0,"R clears")
	var before: float = snow.grip(deepest)
	snow.change(deepest,-cut)
	ok(snow.grip(deepest) > before,"studs reach packed surface")
	snow.reset()
	await coast(108,0.53)
	var fan := 0.0
	for i in range(-60,61):
		var pos: Vector3 = point.pos+side*i*0.05
		if snow.change(Vector2(pos.x,pos.z)) < -0.002:
			fan += 0.05
	print("RUT ",cut," width ",width," sliding ",fan)
	ok(fan > width,"drift wider")
	snow.reset()
	area.chunks.prime(cl.point_at(230).pos)
	var first: float = await coast(225)
	var second: float = await coast(225)
	print("COAST km/h loss road ",road," fresh ",first," repeat ",second)
	ok(first > road and first > second,"packing work")

func stored_volume() -> float:
	# Integrate only the interiors. The one-pixel aprons are duplicates.
	var net := 0.0
	for tile in snow.tiles.values():
		for z in range(1,snow.N+1):
			for x in range(1,snow.N+1):
				net += tile.h[x+snow.STRIDE*z]*0.0025
	return net

func deep_banks():
	# Drive along the shoulder, far enough outside the carriageway to
	# bury the bumper, inside the first trunks. Measure to walking pace.
	for side in [-1,1]:
		for kmh in [50,90,130]:
			snow.reset()
			place(88,side*5.85,0,kmh/3.6)
			var half := 0.0
			var d := 0.0
			var worst := 0.0
			for i in 700:
				await physics_frame
				var v: float = car.linear_velocity.length()
				worst = maxf(worst,snow.force_sum/car.mass/9.81)
				d += v/120
				if v*3.6 < kmh/2.0 and half == 0:
					half = d
				if v < 1.0 or d > 47:
					break
			var error := absf(stored_volume()+snow.packed)/maxf(0.0001,snow.piled)
			print("DEEP ",side," ",kmh," half ",half," below 1 m/s ",d," g ",worst," moved ",snow.removed," piled ",snow.piled," volume error ",error)
			ok(worst < 3 and half > 1 and d < 45 and car.linear_velocity.length()<1,"deep stop")
			ok(snow.piled > 0.5 and error < 0.15,"bank volume stored")
