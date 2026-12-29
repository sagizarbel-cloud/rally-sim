extends SceneTree
## Pace notes on roads whose shape is known exactly, so each word can be checked against what was built.
## Run: "$G" --headless --path ~/rally-sim --script res://tests/test_pace_notes.gd   (prints PASS or what failed)
##
## A road is a list of pieces: [metres, radius (0 = straight), +1 left / -1 right].

var _fails := 0

func _initialize() -> void:
	call_deferred("run")

func road(pieces: Array, height := Callable()) -> Centreline:
	var pts := PackedVector3Array([Vector3(0.0, height.call(0.0) if height.is_valid() else 0.0, 0.0)])
	var hw := PackedFloat32Array([1.0])       # one car wide: the driven line IS the road, so radii are the grades
	var heading := 0.0
	var s := 0.0
	for p in pieces:
		var steps := int(p[0])                # a point every metre
		for i in range(steps):
			var bend: float = 0.0 if float(p[1]) == 0.0 else float(p[2]) / float(p[1])
			heading += bend * 0.5
			var q: Vector3 = pts[-1] + Vector3(sin(heading), 0.0, cos(heading))
			heading += bend * 0.5
			s += 1.0
			q.y = height.call(s) if height.is_valid() else 0.0
			pts.append(q)
			hw.append(1.0)
	return Centreline.from_points(pts, hw, false)

func notes(cl: Centreline) -> Array:
	var pn = load("res://scripts/pace_notes.gd").new()
	var out: Array = pn._build_route(cl, "TEST", 0.011, 1.0, -1.0, true)["corners"]
	pn.free()
	var said: Array = []
	for c in out:
		if c["speech_base"] != "finish":
			said.append((String(c["join"]) + " " + String(c["speech_base"])).strip_edges())
	return said

func expect(what: String, cl: Centreline, want: Array) -> void:
	var got := notes(cl)
	if got != want:
		_fails += 1
		print("FAIL  %s\n   want %s\n   got  %s" % [what, str(want), str(got)])

func run() -> void:
	var deg := func(a: float, r: float) -> float: return deg_to_rad(a) * r
	expect("a plain bend has no shape word", road([[300, 0, 0], [60, 45, 1], [200, 0, 0]]), ["brake, left three"])
	expect("5 that tightens to 3", road([[60, 0, 0], [45, 110, 1], [45, 45, 1], [200, 0, 0]]), ["brake, left five tightens to 3"])
	expect("3 that opens to 5", road([[60, 0, 0], [45, 45, -1], [45, 110, -1], [200, 0, 0]]), ["right three, opens to 5"])
	expect("a bend that closes within its grade", road([[40, 0, 0], [24, 53, 1], [24, 40, 1], [200, 0, 0]]), ["left three, closes"])
	expect("fast four, 30 m, hairpin: slowing and immediate",
		road([[400, 0, 0], [50, 85, 1], [30, 0, 0], [deg.call(180, 10), 10, -1], [100, 0, 0]]),
		["left four, slowing", "immediate right hairpin"])
	expect("the same hairpin after a long straight: brake",
		road([[60, 0, 0], [50, 85, 1], [250, 0, 0], [deg.call(180, 10), 10, -1], [100, 0, 0]]),
		["left four", "brake, right hairpin"])
	expect("equal bends in a rhythm: into, no braking words",
		road([[40, 0, 0], [40, 45, 1], [15, 0, 0], [40, 45, -1], [15, 0, 0], [40, 45, 1], [100, 0, 0]]),
		["left three", "into right three", "into left three"])
	# crests on a straight: the same 6 % up, 6 % down, joined over 40 m; then one too small to hide a car
	var hill := func(rise: float) -> Callable:
		return func(s: float) -> float: return -rise * sqrt(pow(s - 300.0, 2.0) + 400.0)
	expect("a real crest on a straight", road([[700, 0, 0]], hill.call(0.06)), ["crest"])
	expect("a ripple is not a crest", road([[700, 0, 0]], hill.call(0.004)), [])
	expect("a crest in a bend", road([[270, 0, 0], [60, 85, 1], [300, 0, 0]], hill.call(0.06)), ["brake, left four, over crest"])
	expect("a crest does not shorten the straight you brake on",
		road([[40, 0, 0], [40, 45, 1], [270, 0, 0], [deg.call(180, 10), 10, -1], [100, 0, 0]], hill.call(0.06)),
		["left three", "crest", "brake, right hairpin"])
	expect("a dip is not a crest", road([[700, 0, 0]], hill.call(-0.06)), [])
	print("PASS" if _fails == 0 else "%d FAILED" % _fails)
	quit(0 if _fails == 0 else 1)
