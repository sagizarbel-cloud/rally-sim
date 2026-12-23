extends SceneTree
## Pure pursuit via input actions. No pose or velocity corrections.
var world
var car
var road
var cautious := OS.get_cmdline_user_args().has("--cautious")
var impacts := 0
var elapsed := 0.0
var high := 0.0
var last := 0.0
var worst := 0.0
var report := 100.0

func _initialize() -> void:
	world = load("res://main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	car = world._car
	road = world._stage_area.gen
	car.max_contacts_reported = 12
	car.contact_monitor = true
	car.body_entered.connect(func(body):
		if body is StaticBody3D and not (body.collision_layer & 4):
			impacts += 1
			print("SCENERY HIT ",body.get_path()," ",car.global_position))

func _physics_process(dt: float) -> bool:
	elapsed += dt
	if elapsed < 2.0:
		return false
	var pos: Vector3 = car.global_position
	var np: Dictionary = road.centreline.nearest_point(pos.x,pos.z)
	var s: float = np.s
	var speed: float = car.linear_velocity.length()
	var aim: Vector3 = road.centreline.point_at(s + clampf(3.0+speed*0.42,4,8)).pos
	var target: Vector3 = car.to_local(aim)
	var steer := -atan(2.0*car.wheelbase*target.x/maxf(target.x*target.x+target.z*target.z,0.1))/deg_to_rad(car.max_steer_deg)
	# On icy descents the preview has to reserve longitudinal grip
	# for the grade as well as for slowing before the next bend.
	var vmax := 8.0 if cautious else 11.0
	for i in range(0,38,3):
		var a: Vector2 = road.centreline.point_at(s+i).heading
		var b: Vector2 = road.centreline.point_at(s+i+6).heading
		var radius := 6.0 / maxf(0.01,absf(a.angle_to(b)))
		var lateral := 1.3 if cautious else 2.1
		var decel := .88 if cautious else 1.5
		vmax = minf(vmax,sqrt(lateral*radius + 2.0*decel*i))
	var gas := clampf((vmax-speed)*0.22+0.15,-0.6,0.65)
	for action in ["throttle","brake","steer_left","steer_right"]:
		Input.action_release(action)
	Input.action_press("throttle" if gas>0 else "brake",absf(gas))
	Input.action_press("steer_left" if steer>0 else "steer_right",minf(absf(steer),1.0))
	worst = maxf(worst,absf(np.lateral))
	if s > high+1:
		high = s
		last = elapsed
	if s > report or elapsed-last>10 or s >= road.timed_end_s + 5.0:
		print("MC DRIVE s=%.2f speed=%.2f offset=%.2f max=%.2f t=%.2f" % [s,speed,np.lateral,worst,elapsed])
		report += 250
	if elapsed-last>10 or absf(np.lateral)>np.width*0.5:
		printerr("MC DRIVE failed ",s," ",np)
		quit(1)
	if s >= road.timed_end_s + 5.0:
		var resets: int = world.get_node("RoadReset").resets
		print("MC DRIVE finish ",world._time_trial.active_info()," contacts=",impacts," resets=",resets)
		quit(int(impacts+resets>0))
	return false
