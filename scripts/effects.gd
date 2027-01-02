extends Node3D
class_name SurfaceEffects
## M11 - the four surface effects, as a data-driven particle system. NAMES MATTER HERE; see the
## table in CLAUDE.md. These four are separate systems and must not be conflated:
##
##   "plume"  - DIRT/DUST PLUMES      : the big billowing dust cloud trailed on gravel/dirt.
##   "gravel" - DIRT/GRAVEL PARTICLES : stones and sand flicked ballistically from the tyre.
##   "smoke"  - ASPHALT SMOKE         : white-grey burnt rubber on tarmac.
##   marks    - ASPHALT TIRE TRACKS   : the dark rubber marks on the road (a MultiMesh).
##
## SIZES ARE IN TYRE DIAMETERS, not metres. The user specifies them that way ("4-6 times larger
## than the tires", "half a tire", "2x tire size") and it is the honest unit: it stays correct if
## the wheel size ever changes. The particle mesh is a 1x1 quad so a particle's SCALE *is* its
## diameter in metres, which keeps the arithmetic readable.
##
## Look, and why (researched, see CHANGELOG):
##  * Sprites are a 2x2 ATLAS of puffs, each a CLUSTER OF OVERLAPPING CIRCLES. `BILLBOARD_PARTICLES`
##    + `anim_offset` gives every particle its own random frame; one texture per emitter made every
##    particle identical, which read as a single oblong blob.
##  * Particles are born small and GROW while fading to alpha 0 - the single biggest factor in
##    whether a particle effect reads as believable.
##  * GPUParticles3D, for `amount_ratio`: it scales emission density continuously with no restart.
##    CPUParticles3D has no equivalent.
##  * Particles are UNSHADED but tinted by the sun, because shaded billboards are lit through a
##    camera-facing normal and change brightness as the camera swings.

var car                              # untyped so get_wheels() resolves dynamically
var stage                            # RallyStage: grip_at() + _surface_color()
var stage_area                       # StageArea (SHAKEDOWN) - streaming stats for the [J] overlay

# --- slip, shared by every layer ----------------------------------------------------------
@export var slip_ref := 6.0          # m/s of contact-patch slip for a full-intensity effect
@export var slip_floor := 1.2        # m/s below which the tyre is gripping and throws nothing
# --- SURFACE TINT: a particle keeps the colour it was BORN with ----------------------------
# `ParticleProcessMaterial.color` is a uniform the process shader re-reads EVERY FRAME, so writing
# it re-tints every particle already in the air. Measured, because it is not obvious: color_ramp,
# alpha_curve, no ramp at all, and even a per-particle `emission_color_texture` ALL behave this way
# - there is no way to bake a colour into one particle of a shared emitter. A plume lifted off
# grass therefore turned white the instant the car reached tarmac. So a tinted layer gets several
# emitters per wheel, each holding ONE frozen colour; a new ground colour hands over to a different
# one, and the retired emitter simply stops emitting while its particles live out their lifetime in
# the colour they were born with.
@export var tint_bin := 0.10         # RGB distance at which a ground colour needs its own emitter
@export var tint_hold := 1.6         # s: shortest gap between surface changes a layer must survive
# --- DIRT/DUST PLUMES ---------------------------------------------------------------------
# Plumes are SPEED-driven: they kick up from 20 km/h and are fully established by 40, with sliding
# adding on top. Size is quoted in TYRE DIAMETERS and grows to a ceiling at 160 km/h.
@export var plume_speed_start := 5.6   # m/s (20 km/h) - plumes begin
@export var plume_speed_full := 11.1   # m/s (40 km/h) - speed gate fully open
@export var plume_speed_ceiling := 44.4  # m/s (160 km/h) - size and rate stop growing
@export var plume_d_min_tyres := 1.2   # plume diameter at death, in tyre diameters, at 20 km/h
@export var plume_d_max_tyres := 6.5   # ...and at the 160 km/h ceiling (~4.2x at 100 km/h)
@export var plume_birth_frac := 0.25   # born a quarter of its final diameter
# --- BIG-PLUME TEST (2026-12-21, user request) ---------------------------------------------
# "make them 10x larger than they are now at end of life and get larger much faster", on the dirt
# plume only for now. A TEST, toggled live with [N]: it deliberately undoes the shrinking tail that
# keeps the plume's fill cost down (see LAYERS), so a 10x end diameter is up to 100x the tail's
# area. Expect a frame-rate hit and read it on [J].
@export var plume_big := true          # [N] on/off
@export var plume_end_mult := 10.0     # end-of-life diameter, as a multiple of today's
@export var plume_grow_speed := 3.0    # the growth knee comes this many times sooner in the life
@export var plume_knee_share := 0.85   # share of the (new) end size already reached at that knee
# GRASS holds its soil in roots and turf, so a tyre lifts far less of it than loose dirt or gravel
# (drive verdict 2026-12-22: "grass should not kick up like dirt and gravel dust do"). A plume laid
# on grass ends at `plume_grass_end_mult` x the OLD plume size (never above the dirt plume's), and is
# thrown up `plume_grass_kick` times as hard.
@export var plume_grass_end_mult := 2.0
@export var plume_grass_kick := 0.4
# [K] cycles the plume's material. 0 = the game's plume SHADER (shaders/dust_plume.gdshader): the
# old look with the fog worked out once per puff instead of per pixel - the default since the
# 2026-12-21 M1 bench showed per-pixel fog was ~5 ms of the BIG plumes' 10 ms. 1 = the old
# StandardMaterial3D, kept for A/B and the bench. 2 = GPT-6.3 Astra's shader (no fog at all).
@export_enum("Game shader", "StandardMaterial3D (old)", "Astra") var plume_mat := 0
# Draw each plume puff on an EIGHT-SIDED card fitted to the atlas instead of a square quad
# (Astra's suggestion 3, 2026-12-21). A square's corners hold no visible pixel yet still run the
# fragment shader and the blend; the octagon is fitted to where the sprite is actually non-zero
# (see _octagon_mesh), so the picture is the same and only empty pixels are dropped. Bench row.
@export var plume_octagon := true
# CHASE CAMERA, FACING FORWARD (2026-12-29): the car leaves its dust behind, so nearly all of the big
# cloud is behind this camera, and what is still in front of it is a handful of puffs a few metres
# away and up to 13 m wide - each one a full screen of blending. In this view only, a puff is drawn no
# wider than `plume_near_share` x its distance from the camera (a 13 m puff is whole again 9 m away),
# so the dust at the wheels stays small and the full-size cloud starts behind the camera. Looking back,
# and the cockpit, dash, hood and mirror views, draw every puff at full size. The Tab panel switches it
# through the car's `gfx_plume_trim`.
@export var plume_near_share := 1.4
# Set by bench.gd's plume run (`-- --bench --bench-plumes`): the bench carries a FROZEN car along the
# road, whose wheels have no contact, so it drives the plume emitters itself via bench_drive().
var external_drive := false
# Frequency has TWO parts. Per-metre: emission proportional to speed, because particles are left in
# world space and a fixed rate is smeared over more ground the faster you go. Fluidity gain: an
# EXTRA multiplier on top, so the plume also thickens in its own right rather than only keeping up
# with distance - 40 km/h to 120 km/h is 3x from distance and another `fluid_gain` from this.
@export var fluid_gain := 1.75
# --- DIRT/GRAVEL PARTICLES ----------------------------------------------------------------
@export var gravel_d := 0.07           # m - stones are stones; they do not scale with the tyre
# A stone leaves the way the TREAD moves over the ground: backwards under wheelspin, forwards under a
# locked brake, sideways out of a slide. Speed and direction both come from that slip (_gravel_throw).
@export var gravel_throw := 0.55       # share of the tread's sliding speed a stone leaves with
@export var gravel_loft := 0.75        # how steeply it leaves: up speed as a share of the along-ground speed
@export var gravel_shutter := 0.005    # s of flight smeared into one picture
@export var gravel_stones := true      # false = the soft round ones from before 2026-12-28
@export var gravel_speed_share := 0.22 # how much high speed alone flicks stones without sliding
# --- ASPHALT SMOKE ------------------------------------------------------------------------
# These two moved with the tyre model on 2026-12-29: only half of a slide's work heats the tyre on asphalt
# now, so the same slide reaches half the rise. 65 and 92.5 are the drive-tuned 110 and 165 on that scale,
# so the same slide smokes at the same moment as before.
@export var smoke_temp := 65.0         # C at which the tread starts to smoke
@export var smoke_full_temp := 92.5    # C at which heat alone smokes as hard as it ever will
@export var smoke_power_ref := 60000.0 # W of friction power at the patch for full smoke, cold
@export var smoke_d_birth_tyres := 0.5 # born at half a tyre diameter
@export var smoke_d_death_tyres := 2.0 # grows to twice a tyre diameter - the BASELINE, not the max
@export var smoke_build_gain := 1.4    # a fully built column grows beyond that baseline by this
@export var smoke_density_floor := 0.45  # frequent from the start, not only once built up
# A tyre does not smoke at full volume the instant it slips: the column BUILDS under pressure and
# keeps drifting after the pressure comes off. This integrates pressure rather than tracking it.
@export var smoke_build_time := 2.6    # s of sustained slip to reach a full column
@export var smoke_decay_time := 8.0    # s for a FULL column to drain once the slide ends (was 5.0)
@export var smoke_scale := 0.55        # smoke stays thinner than the plumes
# --- ASPHALT SMOKE: hard to start, slow to stop (2026-12-22, user request) ---------------------
# "much harder to create - only on longer, hotter slides; once it starts it keeps coming after a
# long burn and fades slowly, like real tyre smoke; ~5x bigger at end of life but drawing out
# slower". Rubber smokes when the TREAD is hot enough to pyrolyse, not the instant it slips, and
# keeps smoking while it cools. So emission now comes ONLY from the built column, which charges
# only while the tyre slides HOT (rate scaled by how far past `smoke_temp` it is) and shows
# nothing until it passes `smoke_onset_build`; a stab or a short cold slide never gets there. Off
# the slide the column drains at 1/smoke_decay_time, so the tail is (build - onset) x decay time:
# a long burn smokes for seconds afterwards, a just-started one stops almost at once.
@export var smoke_onset_build := 0.35  # share of a full column a slide must build before smoke shows
@export var smoke_release := 2.5       # s for the visible cloud to thin out (dust plumes use `release`)
# ASPHALT SMOKE draws with the same per-puff-fog shader and fitted 8-sided card as the dust plumes
# (2026-12-22). The frame log of that day's fullscreen drive blamed the fps dips on the smoke, not
# the plumes: low-speed slides at ~20 km/h, chase p95 55 ms / p99 88 ms against 18 ms with effects
# off, because the bigger, longer-lived puffs still ran Godot's fog per pixel on a square quad.
# Same picture (the shader is the old material's generated code), so false only for A/B.
@export var smoke_shader := true
@export var smoke_life_mult := 2.0     # a puff lives this much longer, so it grows out more slowly
# Size over life (drive verdict 2026-12-22, "about 2x bigger at the end of the curve, and fade into
# 1.5x of that by end of life"; the first try's 5x end was too big): the puff swells to
# `smoke_peak_mult` x the old peak by mid-life, then keeps spreading while it fades, ending at
# `smoke_fade_grow` x that peak - real smoke goes on diluting outward as it thins, it never shrinks.
@export var smoke_peak_mult := 2.0
@export var smoke_fade_grow := 1.5
# --- ASPHALT TIRE TRACKS ------------------------------------------------------------------
@export var mark_pool := 900
@export var mark_fade := 14.0
@export var mark_interval := 0.03
# --- shared -------------------------------------------------------------------------------
# DENSITY AND COST ARE THE SAME KNOB. These particles are fill-rate bound, not count bound: every
# transparent sprite is drawn back-to-front whether or not something covers it later, so cost
# scales with AREA on screen. At the 160 km/h ceiling one plume particle is 4.4 m across = 15 m2 of
# sprite, and 600 of them is ~9200 m2 - roughly 23x full-screen overdraw if they all overlapped in
# view. Doubling the COUNT therefore doubles the cost while barely looking denser, because the
# cloud is already opaque where it overlaps. Perceived density is bought far more cheaply from
# per-particle ALPHA and from the sprite carrying more of its own detail. `density` is here so the
# ceiling can still be raised deliberately, with the cost understood.
@export var density := 1.0           # build-time multiplier on every layer's particle ceiling
@export var sim_fps := 30            # particles simulate at this rate, interpolated - see _make_emitter
@export var atlas_cells := 2         # 2x2 = 4 distinct puff sprites per atlas
@export var atlas_px := 64
@export var attack := 0.18           # s for an effect to swell to a new intensity
@export var release := 1.60          # s for a CLOUD to fade back down (see _smooth)
@export var release_gravel := 0.14   # s for GRAVEL PARTICLES - stones stop when the slip does

# `grow` is [birth, peak_t, peak_frac, death] as FRACTIONS of the layer's diameter: born at
# `birth`, reaching `peak_frac` by `peak_t` of its life, then easing to `death`.
# THE TAIL SHRINKS ON PURPOSE, and it is a fill-rate fix, not a look choice. A particle that has
# faded to alpha 0.02 costs exactly as much fill as an opaque one - the GPU still rasterises every
# pixel of a 4.4 m sprite to blend nothing. With a 4.6 s life and a long fade, the plume kept
# costing full price for seconds after it looked gone, which is the "drops persist after the dust
# disappears" symptom. Collapsing the diameter to half over the fade quarters the area of that
# invisible tail while the visible part of the life is unchanged.
const LAYERS := {
	"plume":  {"amount": 240, "life": 4.6, "gravity": -0.45, "rise": 2.4,
			   "grow": [0.25, 0.45, 1.0, 0.50], "alpha": 0.52, "spread": 36.0, "damp": [1.1, 2.6],
			   "box": Vector3(0.32, 0.14, 0.32), "prio": 1, "spin": 20.0, "turb": 0.55, "tint": true},
	"smoke":  {"amount": 170, "life": 3.0, "gravity": -0.30, "rise": 3.0,
			   "grow": [0.25, 0.50, 1.0, 0.60], "alpha": 0.36, "spread": 30.0, "damp": [1.4, 3.0],
			   "box": Vector3(0.16, 0.10, 0.16), "prio": 2, "spin": 16.0, "turb": 0.30, "tint": false},
	"gravel": {"amount": 170, "life": 0.95, "gravity": -9.81, "rise": 9.0,
			   "grow": [1.0, 0.5, 1.0, 1.0], "alpha": 1.0, "spread": 17.0, "damp": [0.0, 0.4],
			   "box": Vector3(0.05, 0.03, 0.05), "prio": 0, "spin": 90.0, "turb": 0.0, "tint": true},
}

var _em := {}                        # layer name -> Array[GPUParticles3D], EVERY emitter of that layer
var _slots := {}                     # layer -> [wheel][gen] -> GPUParticles3D  (one per live colour)
var _slot_col := {}                  # layer -> [wheel][gen] -> Color, FROZEN while that emitter runs
var _slot_idle := {}                 # layer -> [wheel][gen] -> s since it last emitted
var _slot_cur := {}                  # layer -> [wheel] -> gen currently emitting, -1 for none
var _sm := {}                        # layer name -> Array[float], smoothed intensity per wheel
var _atlas: ImageTexture
var _sun: DirectionalLight3D
var _mm: MultiMesh
var _mark_next := 0
var _marks: Array = []
var _lay_accum := 0.0
var _build := [0.0, 0.0, 0.0, 0.0]   # ASPHALT SMOKE column build-up per wheel, 0..1
var _sz := {}                        # smoothed speed-driven quantities (see _physics_process)
var enabled := true                  # [G] master off-switch, for attributing frame-rate drops
var _perf: Label                     # [J] on-screen performance readout
var _perf_t := 0.0
var _kg := false
var _kj := false
var _curves := {}                    # layer -> [CurveTexture], growth curves from slow to fast
var _cbucket := {}                   # layer -> which bucket is currently assigned
var _kk := false
var _kn := false
var _astra_mat: ShaderMaterial        # [K] plume material 2 (built on first use)
var _spec := {}                      # layer -> its LAYERS entry with the exports applied (_layer_spec)
var _smoke_mat: ShaderMaterial        # ASPHALT SMOKE on the same per-puff-fog shader (own priority)
var _game_mat: ShaderMaterial         # [K] plume material 0, shared by every plume emitter
var _toast: Label                    # brief on-screen note of what [K] / [N] just switched to
var _toast_t := 0.0
const GROW_BUCKETS := 6              # speed steps for how FAST a puff expands (see _build_curves)

func _ready() -> void:
	_atlas = _make_puff_atlas(atlas_cells, atlas_px)
	for lname in LAYERS.keys():
		_spec[lname] = _layer_spec(lname)
		_build_curves(lname, _spec[lname])
		_build_layer(lname, _spec[lname])
		_sm[lname] = [0.0, 0.0, 0.0, 0.0]
	_build_marks()
	_sun = _find_sun()
	if plume_big:
		_rebuild_plume_curves()          # the big-plume test's wider cull box
	_apply_plume_material()
	_apply_smoke_material()
	_apply_gravel_material()

func _process(_dt: float) -> void:
	# Keys are POLLED, not taken from _unhandled_input, and they are letters rather than F-keys.
	# The first attempt used F9/F10, which macOS reserves for Mission Control and volume - the app
	# never receives them, so the toggles looked broken when they were merely unreachable.
	#   [G] all surface effects off/on      [H] worn-line overlay off/on      [J] perf readout
	if Input.is_key_pressed(KEY_G) != _kg:
		_kg = not _kg
		if _kg:
			_toggle_effects()
	if Input.is_key_pressed(KEY_J) != _kj:
		_kj = not _kj
		if _kj:
			_toggle_perf()
	#   [K] plume material: game / Astra   [N] big-plume test on/off
	if Input.is_key_pressed(KEY_K) != _kk:
		_kk = not _kk
		if _kk:
			plume_mat = (plume_mat + 1) % 3
			_apply_plume_material()
			_show_toast("dust plume material: %s" % PLUME_MAT_NAMES[plume_mat])
	if Input.is_key_pressed(KEY_N) != _kn:
		_kn = not _kn
		if _kn:
			plume_big = not plume_big
			_rebuild_plume_curves()
			_show_toast("dust plume size: %s" % ("BIG TEST (%.0fx end, %.0fx faster growth)" % [plume_end_mult, plume_grow_speed] if plume_big else "NORMAL"))
	_update_plume_fog()
	_update_plume_trim()
	if _toast != null and _toast.visible:
		_toast_t -= _dt
		if _toast_t <= 0.0:
			_toast.visible = false
	if _perf != null and _perf.visible:
		_perf_t += _dt
		if _perf_t > 0.25:
			_perf_t = 0.0
			_update_perf()

func _toggle_effects() -> void:
	enabled = not enabled
	if is_instance_valid(winter_fx):
		winter_fx.visible = enabled
	var slots := 0
	for lname in _em.keys():
		for p in _em[lname]:
			p.emitting = false
			p.visible = enabled
			slots += p.amount
	print("[PERF] surface effects %s (%d particle slots, %d emitters)" % [
		"ON" if enabled else "OFF", slots, _em.size() * 4])

func _toggle_perf() -> void:
	if _perf == null:
		var cl := CanvasLayer.new()
		cl.layer = 4
		add_child(cl)
		_perf = Label.new()
		_perf.position = Vector2(16, 16)
		_perf.add_theme_font_size_override("font_size", 15)
		_perf.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
		_perf.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		_perf.add_theme_constant_override("outline_size", 6)
		cl.add_child(_perf)
	_perf.visible = not _perf.visible

func _update_perf() -> void:
	# The numbers that separate the candidates. DRAW CALLS and PRIMITIVES move with particles and
	# other geometry; PROCESS/PHYSICS time moves with script cost. If the frame rate falls while
	# draw calls and primitives stay flat, it is not the particles - it is fill rate or CPU.
	var live := 0
	for lname in _em.keys():
		for p in _em[lname]:
			if p.emitting:
				live += int(round(float(p.amount) * p.amount_ratio))
	_perf.text = "FPS %d   frame %.1f ms\nprocess %.2f ms   physics %.2f ms\ndraw calls %d   primitives %s\nemitting ~%d particles   effects %s" % [
		int(Performance.get_monitor(Performance.TIME_FPS)),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		String.num_uint64(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))),
		live, "ON" if enabled else "OFF"]
	_perf.text += "\nplume [K] %s   [N] %s" % [PLUME_MAT_NAMES[plume_mat],
		("BIG %.0fx" % plume_end_mult) if plume_big else "normal size"]
	# SHAKEDOWN's streamer, on the same overlay as draw calls and primitives, because the resident
	# chunk budget is what moves those two. `chunks n/N` is what you GOT against what you ASKED for
	# on the Tab slider - they part company at the low end, where the collidable disc alone fills
	# the budget. Only shown when chunks actually exist, so the legacy map is not given a line of
	# zeros.
	_perf.text += _stream_line()

func _stream_line() -> String:
	if stage_area == null or stage_area.chunks == null:
		return ""
	var st: Dictionary = stage_area.chunks.stats()
	if int(st["live"]) <= 0:
		return ""
	return "\nchunks %d/%d resident   %d collidable   peak %d   cached %d\nsolid %.0f m   detail %.0f m   view %.0f m   worst build %.1f ms" % [
		int(st["live"]), int(st["budget"]), int(st["colliders"]), int(st["peak"]), int(st["cached"]),
		float(st["r_solid"]), float(st["r_detail"]), float(st["r_view"]), float(st["worst_finalise_ms"])]

func _find_sun() -> DirectionalLight3D:
	var p := get_parent()
	if p == null:
		return null
	for c in p.get_children():
		if c is DirectionalLight3D:
			return c
	return null

# --- sprite generation ---------------------------------------------------------------------

func _make_puff_atlas(cells: int, px: int) -> ImageTexture:
	# One texture holding cells x cells puff frames. Each frame is drawn as a CLUSTER OF CIRCLES
	# rather than one blob: overlapping lobes are what give smoke and dust their bumpy, rounded
	# silhouette, and taking the max of soft circular falloffs merges them into a single shape
	# instead of a bag of separate dots.
	var n := cells * px
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260814
	for cy in range(cells):
		for cx in range(cells):
			_draw_puff(img, cx * px, cy * px, px, rng)
	# Mipmaps: distant particles then sample a smaller level, which both stops them shimmering and
	# cuts texture-cache pressure when a plume fills the screen. Frames fade to alpha 0 at their
	# borders (see _draw_puff), so lower mips do not bleed one frame into its neighbour.
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _draw_puff(img: Image, ox: int, oy: int, sz: int, rng: RandomNumberGenerator) -> void:
	var lobes: Array = []
	for i in range(rng.randi_range(4, 7)):
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(0.0, 0.24)
		lobes.append([0.5 + cos(a) * d, 0.5 + sin(a) * d, rng.randf_range(0.17, 0.30)])
	for y in range(sz):
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz)
			var v := (float(y) + 0.5) / float(sz)
			var a := 0.0
			for L in lobes:
				var dx: float = u - L[0]
				var dy: float = v - L[1]
				var r: float = sqrt(dx * dx + dy * dy) / L[2]
				a = maxf(a, clampf(1.0 - r, 0.0, 1.0))
			a = a * a * (3.0 - 2.0 * a)                    # soft shoulder, never a hard rim
			a = clampf(a * 1.35, 0.0, 1.0)                 # denser core, shorter fringe: a wide band
			                                               # of near-transparent pixels costs exactly
			                                               # as much fill as opaque ones and shows
			                                               # nothing, so spend the area on the middle
			var edge: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			a *= clampf(edge / 0.07, 0.0, 1.0)             # frames must not bleed into each other
			img.set_pixel(ox + x, oy + y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))

func _curve(g: Array) -> Curve:
	# [birth, knee_t, knee_scale, death] - fast early expansion, then easing toward a ceiling.
	var c := Curve.new()
	c.max_value = maxf(maxf(float(g[0]), float(g[2])), maxf(float(g[3]), 1.0))
	c.add_point(Vector2(0.0, float(g[0])))
	c.add_point(Vector2(clampf(float(g[1]), 0.05, 0.95), float(g[2])))
	c.add_point(Vector2(1.0, float(g[3])))
	return c

func _build_curves(lname: String, spec: Dictionary) -> void:
	# The faster the car is going, the sooner a puff should reach full size - a plume torn off at
	# 140 km/h billows out almost at once, while one lifted at 30 loafs upward. Final SIZE already
	# scales with speed; this scales the RATE. The curve is a baked texture, so rather than rebuild
	# it every frame we bake a handful with progressively earlier peaks and swap between them, which
	# is a texture-pointer assignment.
	var g: Array = _grow_for(lname, spec)
	var arr: Array = []
	for i in range(GROW_BUCKETS):
		var t := float(i) / float(GROW_BUCKETS - 1)
		var peak_t: float = lerpf(float(g[1]), float(g[1]) * 0.32, t)   # peaks up to 3x sooner
		arr.append(_curve_tex([g[0], peak_t, g[2], g[3]]))
	_curves[lname] = arr
	_cbucket[lname] = -1

func _layer_spec(lname: String) -> Dictionary:
	# A layer's LAYERS entry with the live exports folded in. ASPHALT SMOKE lives `smoke_life_mult`
	# times longer; its particle ceiling grows with it so the emission RATE (amount / life) is kept.
	var spec: Dictionary = LAYERS[lname].duplicate()
	if lname == "smoke":
		var k: float = maxf(smoke_life_mult, 0.1)
		spec["life"] = float(spec["life"]) * k
		spec["amount"] = int(round(float(spec["amount"]) * k))
	return spec

func _grow_for(lname: String, spec: Dictionary) -> Array:
	# The layer's [birth, knee_t, knee_frac, death], or for the PLUME under the big-plume test: the
	# end grows by `plume_end_mult`, the knee moves `plume_grow_speed` times earlier, and the knee is
	# set to `plume_knee_share` of the new end so most of the growth happens early - "much faster" -
	# rather than as a slow late swell. With mult 1 and speed 1 this returns today's curve exactly.
	var g: Array = spec["grow"]
	if lname == "smoke":
		var speak: float = float(g[2]) * maxf(smoke_peak_mult, 0.01)
		return [g[0], g[1], speak, speak * maxf(smoke_fade_grow, 0.01)]
	if lname != "plume" or not plume_big:
		return g
	var death: float = float(g[3]) * maxf(plume_end_mult, 0.01)
	var knee_t: float = float(g[1]) / maxf(plume_grow_speed, 0.01)
	var knee: float = maxf(float(g[2]), death * clampf(plume_knee_share, 0.0, 1.0))
	return [g[0], knee_t, knee, death]

func _rebuild_plume_curves() -> void:
	# [N]: re-bake the plume's growth buckets and force _grow_bucket to re-assign on its next call.
	# Particles already in the air keep sampling the curve they were assigned, which is the point:
	# the switch is visible within one plume lifetime.
	_build_curves("plume", _spec["plume"])
	var big := plume_big
	for p in _em.get("plume", []):
		var gp: GPUParticles3D = p
		# A wider cull box when the end size is 10x: a 20 m puff whose emitter box is off screen
		# must not be culled while it still fills the view.
		gp.visibility_aabb = AABB(Vector3(-60.0, -6.0, -60.0), Vector3(120.0, 60.0, 120.0)) if big \
				else AABB(Vector3(-25.0, -4.0, -25.0), Vector3(50.0, 22.0, 50.0))
		(gp.process_material as ParticleProcessMaterial).scale_curve = _curves["plume"][0]
	_cbucket["plume"] = -1

const PLUME_MAT_NAMES := ["GAME shader (per-puff fog)", "OLD StandardMaterial3D", "GPT-6.3 ASTRA shader"]

func _apply_plume_material() -> void:
	# [K]: put the chosen material on every plume emitter. The StandardMaterial3D and square QuadMesh
	# that _make_emitter built are kept on the emitter as meta, so material 1 restores exactly them.
	# With `plume_octagon` the material goes on the eight-sided card instead of the square.
	if plume_mat == 2 and _astra_mat == null:
		_astra_mat = ShaderMaterial.new()
		_astra_mat.shader = load("res://shaders/dust_plume_astra.gdshader")
		_astra_mat.set_shader_parameter("puff_atlas", _atlas)
		_astra_mat.set_shader_parameter("fade_m", 0.5)          # the game's proximity_fade_distance
		_astra_mat.render_priority = int(LAYERS["plume"]["prio"])
	if plume_mat == 0 and _game_mat == null:
		_game_mat = ShaderMaterial.new()
		_game_mat.shader = load("res://shaders/dust_plume.gdshader")
		_game_mat.set_shader_parameter("puff_atlas", _atlas)
		_game_mat.render_priority = int(LAYERS["plume"]["prio"])
		_update_plume_fog()
	for p in _em.get("plume", []):
		var gp: GPUParticles3D = p
		if not gp.has_meta("std_mat"):
			var q0: QuadMesh = gp.draw_pass_1
			gp.set_meta("std_mat", q0.material)
			gp.set_meta("quad", q0)
		var mat: Material = gp.get_meta("std_mat")
		if plume_mat == 0:
			mat = _game_mat
		elif plume_mat == 2:
			mat = _astra_mat
		if plume_octagon:
			if not gp.has_meta("octa"):
				gp.set_meta("octa", _octagon_mesh())
			var om: ArrayMesh = gp.get_meta("octa")
			om.surface_set_material(0, mat)
			gp.draw_pass_1 = om
		else:
			var q: QuadMesh = gp.get_meta("quad")
			q.material = mat
			gp.draw_pass_1 = q

func _apply_smoke_material() -> void:
	# ASPHALT SMOKE onto the per-puff-fog shader + 8-sided card (see smoke_shader), or back onto the
	# StandardMaterial3D and square quad _make_emitter built, kept as meta exactly like the plumes'.
	if smoke_shader and _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = load("res://shaders/dust_plume.gdshader")
		_smoke_mat.set_shader_parameter("puff_atlas", _atlas)
		_smoke_mat.render_priority = int(LAYERS["smoke"]["prio"])
		_set_puff_fog(_smoke_mat)
	for p in _em.get("smoke", []):
		var gp: GPUParticles3D = p
		if not gp.has_meta("std_mat"):
			var q0: QuadMesh = gp.draw_pass_1
			gp.set_meta("std_mat", q0.material)
			gp.set_meta("quad", q0)
		if smoke_shader:
			if not gp.has_meta("octa"):
				gp.set_meta("octa", _octagon_mesh())
			var om: ArrayMesh = gp.get_meta("octa")
			om.surface_set_material(0, _smoke_mat)
			gp.draw_pass_1 = om
		else:
			var q: QuadMesh = gp.get_meta("quad")
			q.material = gp.get_meta("std_mat")
			gp.draw_pass_1 = q

func _update_plume_fog() -> void:
	# The per-puff-fog shader (dirt/dust plumes, and asphalt smoke since 2026-12-22) is told what the
	# Environment's fog and the sun are doing. Read live: time of day changes all of these.
	if _game_mat != null:
		_set_puff_fog(_game_mat)
	if _smoke_mat != null:
		_set_puff_fog(_smoke_mat)

func _set_puff_fog(_m: ShaderMaterial) -> void:
	var w := get_parent()
	var env: Environment = w.get("_env") if w != null else null
	if env == null or not env.fog_enabled:
		_m.set_shader_parameter("fog_density", 0.0)
		return
	_m.set_shader_parameter("fog_density", env.fog_density)
	# close_fog.gd switches the scene to depth fog (0 at begin, full at end); end 0 = exponential
	var depth_fog: bool = env.fog_mode == Environment.FOG_MODE_DEPTH
	_m.set_shader_parameter("fog_begin", env.fog_depth_begin)
	_m.set_shader_parameter("fog_end", env.fog_depth_end if depth_fog else 0.0)
	# Colours go to the shader in LINEAR space, as the engine converts them before its own fog sum.
	var fl: Color = env.fog_light_color.srgb_to_linear()
	_m.set_shader_parameter("fog_light", Vector3(fl.r, fl.g, fl.b) * env.fog_light_energy)
	_m.set_shader_parameter("fog_aerial", env.fog_aerial_perspective)
	_m.set_shader_parameter("fog_scatter", env.fog_sun_scatter)
	var sky_mat: ShaderMaterial = w.get("_sky_mat")
	if sky_mat != null:
		var top: Variant = sky_mat.get_shader_parameter("top_col")
		var hor: Variant = sky_mat.get_shader_parameter("horizon_col")
		if top is Color and hor is Color:
			var avg: Color = (hor as Color).lerp(top as Color, 0.35).srgb_to_linear()   # blurred hemisphere
			_m.set_shader_parameter("sky_col", Vector3(avg.r, avg.g, avg.b))
	if _sun != null:
		_m.set_shader_parameter("sun_toward", _sun.global_transform.basis.z)
		var sc: Color = _sun.light_color.srgb_to_linear()
		_m.set_shader_parameter("sun_light", Vector3(sc.r, sc.g, sc.b) * _sun.light_energy)

var _octa_pts: PackedVector2Array = PackedVector2Array()
func octagon_area_share() -> float:
	# Area of the fitted octagon as a share of the unit square: the fraction of today's pixels kept.
	if _octa_pts.is_empty():
		_octa_pts = _fit_octagon()
	var a := 0.0
	for k in range(_octa_pts.size()):
		var p0: Vector2 = _octa_pts[k]
		var p1: Vector2 = _octa_pts[(k + 1) % _octa_pts.size()]
		a += p0.x * p1.y - p1.x * p0.y
	return absf(a) * 0.5

func _update_plume_trim() -> void:
	if _game_mat == null:
		return
	var trim := 0.0
	var cam: Node = get_viewport().get_camera_3d()
	if cam != null and cam.get("orbit_yaw") != null and car != null and bool(car.get("gfx_plume_trim")):
		# by where the DRIVER looks, not the car's heading, so a slide does not switch it off
		trim = smoothstep(0.0, 0.5, cos(float(cam.get("orbit_yaw"))))
	_game_mat.set_shader_parameter("chase_trim", trim)
	_game_mat.set_shader_parameter("near_share", plume_near_share)

func _fit_octagon() -> PackedVector2Array:
	# For each of eight directions, push a straight edge out exactly as far as the furthest pixel
	# with any alpha, over EVERY atlas cell (all cells share one mesh), plus one texel of margin
	# for bilinear filtering. The axis edges can never pass the square's own edge. The octagon is
	# the intersection of those eight half-planes, so nothing visible is ever clipped.
	var img: Image = _atlas.get_image()
	var cells := atlas_cells
	var px: int = img.get_width() / cells
	var h := PackedFloat32Array()
	h.resize(8)
	for k in range(8):
		h[k] = -1.0
	var dirs: Array = []
	for k in range(8):
		var a := float(k) * PI / 4.0
		dirs.append(Vector2(cos(a), sin(a)))
	for cy in range(cells):
		for cx in range(cells):
			for y in range(px):
				for x in range(px):
					if img.get_pixel(cx * px + x, cy * px + y).a <= 1.0 / 255.0:
						continue
					var q := Vector2((float(x) + 0.5) / float(px) - 0.5, 0.5 - (float(y) + 0.5) / float(px))
					for k in range(8):
						h[k] = maxf(h[k], q.dot(dirs[k]))
	var margin := 1.0 / float(px)
	for k in range(8):
		h[k] = minf(h[k] + margin, 0.5 if k % 2 == 0 else 0.7072)
	var pts := PackedVector2Array()
	for k in range(8):
		# corner between edge k and edge k+1: solve d_k . p = h_k, d_k1 . p = h_k1
		var d0: Vector2 = dirs[k]
		var d1: Vector2 = dirs[(k + 1) % 8]
		var det := d0.x * d1.y - d0.y * d1.x
		var h0: float = h[k]
		var h1: float = h[(k + 1) % 8]
		pts.append(Vector2((h0 * d1.y - h1 * d0.y) / det, (d0.x * h1 - d1.x * h0) / det))
	return pts

func _octagon_mesh() -> ArrayMesh:
	if _octa_pts.is_empty():
		_octa_pts = _fit_octagon()
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var nrm := PackedVector3Array()
	var idx := PackedInt32Array()
	for p in _octa_pts:
		verts.append(Vector3(p.x, p.y, 0.0))
		uvs.append(Vector2(p.x + 0.5, 0.5 - p.y))     # QuadMesh's mapping: uv (0,0) at top-left
		nrm.append(Vector3(0, 0, 1))
	for k in range(1, 7):
		idx.append_array([0, k + 1, k])                 # clockwise seen from +Z = Godot's front face
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _show_toast(text: String) -> void:
	print("[FX] " + text)
	if _toast == null:
		var cl := CanvasLayer.new()
		cl.layer = 4
		add_child(cl)
		_toast = Label.new()
		_toast.position = Vector2(16, 120)
		_toast.add_theme_font_size_override("font_size", 18)
		_toast.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
		_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		_toast.add_theme_constant_override("outline_size", 6)
		cl.add_child(_toast)
	_toast.text = text
	_toast.visible = true
	_toast_t = 2.5

func _grow_bucket(lname: String, v: float) -> void:
	if not _curves.has(lname):
		return
	var b: int = clampi(int(round(plume_speed_t(v) * float(GROW_BUCKETS - 1))), 0, GROW_BUCKETS - 1)
	if _cbucket[lname] == b:
		return
	_cbucket[lname] = b
	for p in _em[lname]:
		var pm: ParticleProcessMaterial = p.process_material
		pm.scale_curve = _curves[lname][b]

func _curve_tex(g: Array) -> CurveTexture:
	var t := CurveTexture.new()
	t.curve = _curve(g)
	return t

func _ramp_tex() -> GradientTexture1D:
	# Ending on alpha 0 is the single biggest factor in whether particles read as believable.
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	grad.add_point(0.10, Color(1, 1, 1, 1.0))
	grad.add_point(0.40, Color(1, 1, 1, 0.75))
	var t := GradientTexture1D.new()
	t.gradient = grad
	return t

func _gens_for(spec: Dictionary) -> int:
	# How many colours a layer can hold at once is set by its LIFETIME, not by a magic number: a
	# retired emitter must not be wanted again until its last particle has died, so it needs enough
	# emitters to cover `life` at one surface change every `tint_hold` seconds. Untinted layers
	# (ASPHALT SMOKE) never change colour and need exactly one.
	if not bool(spec.get("tint", false)):
		return 1
	return clampi(int(ceil(float(spec["life"]) / maxf(tint_hold, 0.1))), 2, 4)

func _build_layer(lname: String, spec: Dictionary) -> void:
	var gens := _gens_for(spec)
	var all: Array = []
	var per_wheel: Array = []
	var cols: Array = []
	var idle: Array = []
	for i in range(4):
		var row: Array = []
		var crow: Array = []
		var irow: Array = []
		for g in range(gens):
			var p := _make_emitter(spec)
			row.append(p)
			all.append(p)
			crow.append(Color(-1, -1, -1))     # nothing can match this, so the first emit allocates
			irow.append(1.0e9)                  # never used = long dead, free to take
		per_wheel.append(row)
		cols.append(crow)
		idle.append(irow)
	_em[lname] = all                           # flat: every "for p in _em[lname]" still means ALL
	_slots[lname] = per_wheel
	_slot_col[lname] = cols
	_slot_idle[lname] = idle
	_slot_cur[lname] = [-1, -1, -1, -1]

func _cdist(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)

func _pick_slot(lname: String, i: int, col: Color) -> int:
	# Same ground as last frame -> keep laying into the emitter already running, so a colour that
	# drifts slowly (the wear line darkening under the car) never splinters into new emitters.
	var cols: Array = _slot_col[lname][i]
	var cur: int = _slot_cur[lname][i]
	if cur >= 0 and _cdist(cols[cur], col) < tint_bin:
		return cur
	# Otherwise prefer an emitter ALREADY holding this colour before opening a new one: grass ->
	# dirt -> grass then costs nothing and never cuts a cloud short.
	var best := -1
	var bd := tint_bin
	for g in range(cols.size()):
		var d: float = _cdist(cols[g], col)
		if d < bd:
			bd = d
			best = g
	if best < 0:
		best = 0                               # a genuinely new colour: take the stalest emitter,
		var idle: Array = _slot_idle[lname][i]  # whose particles are the oldest and faintest
		for g in range(idle.size()):
			if float(idle[g]) > float(idle[best]):
				best = g
		# ...but ONLY if every particle it laid has died. Writing a new colour into an emitter whose
		# cloud is still in the air re-tints that whole cloud, which is the "old dust changes colour
		# after it was born" bug: with 3 emitters per wheel and a 4.6 s life, a road edge flicking
		# between dirt, grass and the wear line runs out of free emitters inside one lifetime, and
		# the stalest one was being reused live. When none is free the new dust is laid by the
		# emitter whose frozen colour is NEAREST instead - slightly the wrong shade for a moment,
		# never a colour change on dust that already exists.
		if float(idle[best]) < float(_spec[lname]["life"]):
			var near := cur
			var nd := INF
			for g in range(cols.size()):
				var d2: float = _cdist(cols[g], col)
				if d2 < nd:
					nd = d2
					near = g
			_slot_cur[lname][i] = near
			return near
		cols[best] = col                       # frozen for as long as this emitter keeps running
	_slot_cur[lname][i] = best
	return best

func _make_emitter(spec: Dictionary) -> GPUParticles3D:
	# GPU particles, not CPU, for one reason that matters: `amount_ratio`. It scales emission
	# density continuously with no restart, which is what lets dust thicken with speed. The CPU
	# node has no equivalent - its only rate control is `amount`, and writing that mid-drive
	# restarts the system and wipes the live cloud.
	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.0, 1.0)           # unit quad: a particle's SCALE is its diameter in metres
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED    # tinted by the sun instead - see _light()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES    # required for per-particle atlas frames
	mat.billboard_keep_scale = true
	mat.particles_anim_h_frames = atlas_cells
	mat.particles_anim_v_frames = atlas_cells
	mat.particles_anim_loop = false
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _atlas
	mat.proximity_fade_enabled = true       # soft particles: fade where the sprite cuts the ground
	mat.proximity_fade_distance = 0.5
	mat.render_priority = spec["prio"]
	mesh.material = mat

	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0, spec["gravity"], 0)
	pm.direction = Vector3.UP
	pm.spread = spec["spread"]
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = spec["rise"]
	pm.damping_min = spec["damp"][0]
	pm.damping_max = spec["damp"][1]
	pm.scale_min = 0.75
	pm.scale_max = 1.35
	pm.scale_curve = _curve_tex(spec["grow"])
	pm.color_ramp = _ramp_tex()
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -float(spec["spin"])
	pm.angular_velocity_max = float(spec["spin"])
	pm.anim_offset_min = 0.0                # every particle draws a RANDOM atlas frame
	pm.anim_offset_max = 1.0
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX   # a volume, so a cloud has body
	pm.emission_box_extents = spec["box"]
	if float(spec["turb"]) > 0.0:
		pm.turbulence_enabled = true        # dust swirls rather than drifting in straight lines
		pm.turbulence_noise_strength = float(spec["turb"])
		pm.turbulence_noise_scale = 2.2

	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = mesh
	p.amount = maxi(8, int(round(float(spec["amount"]) * maxf(density, 0.05))))   # CEILING; amount_ratio scales it live
	p.lifetime = spec["life"]
	p.randomness = 0.5
	p.amount_ratio = 1.0
	# Simulate at sim_fps rather than every rendered frame, and interpolate between those steps.
	# Dust has no fast transients to miss, so a third of the simulation cost is free real estate -
	# and it is what pays for the density above.
	p.fixed_fps = sim_fps
	p.interpolate = true
	# Index order, not VIEW_DEPTH: a per-frame depth sort of ~1900 particles buys very little here,
	# because the puffs are near-identical in colour and alpha so mis-ordered blending is invisible.
	p.draw_order = GPUParticles3D.DRAW_ORDER_INDEX
	# A generous fixed visibility box. Without one Godot recomputes the bounds, and a moving emitter
	# with world-space particles can otherwise cull a plume that is still perfectly visible.
	p.visibility_aabb = AABB(Vector3(-25.0, -4.0, -25.0), Vector3(50.0, 22.0, 50.0))
	p.local_coords = false                  # particles stay where they were born
	p.emitting = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _build_marks() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.26, 0.95)
	_mm.mesh = quad
	_mm.instance_count = mark_pool
	for i in range(mark_pool):
		_mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -1000.0, 0)))
		_mm.set_instance_color(i, Color(0, 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = -1
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

# --- physical drivers ----------------------------------------------------------------------

func slip_speed(w, v: float) -> float:
	var long_slip: float = absf(float(w.kappa)) * maxf(v, 2.0)
	var lat_slip: float = absf(sin(float(w.slip_angle))) * v
	return sqrt(long_slip * long_slip + lat_slip * lat_slip)

func slip_frac(w, v: float, fz_ref: float) -> float:
	var s: float = slip_speed(w, v)
	if s < slip_floor:
		return 0.0
	var load: float = clampf(float(w.Fz) / maxf(fz_ref, 1.0), 0.0, 1.6)
	return clampf((s - slip_floor) / maxf(slip_ref - slip_floor, 0.1), 0.0, 1.0) * load

func tyre_d() -> float:
	# Sizes are quoted in tyre diameters, so everything downstream stays correct if the wheel changes.
	var r := 0.34
	if car != null and car.get("wheel_radius") != null:
		r = float(car.wheel_radius)
	return r * 2.0

func plume_frac(v: float, slip_amt: float) -> float:
	# DIRT/DUST PLUMES: speed-driven from 20 km/h, fully established by 40, sliding adds on top.
	var s: float = clampf((v - plume_speed_start) / maxf(plume_speed_full - plume_speed_start, 0.1), 0.0, 1.0)
	return s * lerpf(0.60, 1.0, clampf(slip_amt, 0.0, 1.0))

func plume_speed_t(v: float) -> float:
	return clampf((v - plume_speed_start) / maxf(plume_speed_ceiling - plume_speed_start, 0.1), 0.0, 1.0)

func plume_diameter_at(v: float) -> float:
	# Final (death) diameter in METRES, from tyre diameters, growing to the 160 km/h ceiling.
	return tyre_d() * lerpf(plume_d_min_tyres, plume_d_max_tyres, plume_speed_t(v))

func plume_density_at(v: float) -> float:
	# Per-metre emission (rate proportional to speed) TIMES a fluidity gain, so the plume thickens
	# faster than distance alone would. Normalised so the 160 km/h ceiling lands exactly on 1.0.
	var per_m: float = clampf(v / maxf(plume_speed_ceiling, 0.1), 0.0, 1.0)
	var t: float = clampf((v - plume_speed_full) / maxf(33.3 - plume_speed_full, 0.1), 0.0, 1.0)
	var gain: float = lerpf(1.0, fluid_gain, t)
	return clampf(per_m * gain / maxf(fluid_gain, 0.01), 0.03, 1.0)

func gravel_frac(v: float, slip_amt: float) -> float:
	# DIRT/GRAVEL PARTICLES: mainly slides, but high speed alone flicks some stones too, and a slide
	# at low speed throws fewer of them than the same slide at speed.
	var sf: float = clampf(v / maxf(plume_speed_ceiling, 0.1), 0.0, 1.0)
	var from_slip: float = clampf(slip_amt, 0.0, 1.0) * lerpf(0.45, 1.0, sf)
	var from_speed: float = gravel_speed_share * clampf((sf - 0.45) / 0.55, 0.0, 1.0)
	return clampf(from_slip + from_speed, 0.0, 1.0)

## Where and how fast the tread throws stones, m/s in the world. The tread's speed over the ground is the
## car's speed at that wheel less the rolling speed of the tyre; friction drags the stones along with it.
func _gravel_throw(w, fwd: Vector3, travel: Vector3) -> Vector3:
	var tread: Vector3 = travel - fwd * (float(w.omega) * tyre_d() * 0.5)
	tread.y = 0.0
	# rolling fast without sliding still flicks a few off the back of the tyre
	var along: Vector3 = tread * gravel_throw - travel * 0.10
	var s: float = clampf(along.length(), 1.5, 17.0)
	return along.normalized() * s + Vector3.UP * s * gravel_loft if along.length() > 0.05 else Vector3.UP * s

var _gravel_mat: ShaderMaterial

func _apply_gravel_material() -> void:
	if not gravel_stones:
		return
	_gravel_mat = ShaderMaterial.new()
	_gravel_mat.shader = load("res://shaders/gravel_stone.gdshader")
	_gravel_mat.render_priority = LAYERS["gravel"]["prio"]
	for p in _em["gravel"]:
		(p.draw_pass_1 as QuadMesh).material = _gravel_mat
		p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		p.fixed_fps = 0                    # few and fast: a stone needs every frame, dust does not
		var pm: ParticleProcessMaterial = p.process_material
		pm.color_ramp = null               # a stone does not fade in or out
		pm.anim_offset_max = 0.999

func smoke_build(prev: float, press: float, dt: float) -> float:
	# Integrates pressure instead of tracking it: a long hot slide builds a column, a stab does not,
	# and letting off drains it over smoke_decay_time rather than switching off.
	if press > 0.0:
		return clampf(prev + press * dt / maxf(smoke_build_time, 0.05), 0.0, 1.0)
	return clampf(prev - dt / maxf(smoke_decay_time, 0.05), 0.0, 1.0)

func smoke_emit_at(build: float) -> float:
	# What the column actually puts out: nothing below the onset, rising to full at a full column.
	return clampf((build - smoke_onset_build) / maxf(1.0 - smoke_onset_build, 0.01), 0.0, 1.0)

func smoke_diameter_at(build: float) -> float:
	# 0.5 -> 2.0 tyre diameters is the stated baseline (born half a tyre, grown to two), so it is
	# what an unbuilt column already does; pressure then grows it BEYOND that rather than up to it.
	return tyre_d() * smoke_d_death_tyres * lerpf(1.0, smoke_build_gain, clampf(build, 0.0, 1.0))

func smoke_density_at(v: float, build: float) -> float:
	# Frequent from the start (floor), then rising with speed and with the built column.
	var d: float = maxf(plume_density_at(v), clampf(build, 0.0, 1.0))
	return clampf(smoke_density_floor + (1.0 - smoke_density_floor) * d, smoke_density_floor, 1.0)

func smoke_frac(temp: float, fz: float, vslip: float, grip: float) -> float:
	# HOW FAST the column builds, 0..1. Heat is the gate: below `smoke_temp` the tread does not
	# smoke however hard it slips (before 2026-12-22 friction power alone could, which is why a cold
	# stab smoked). Above it, the hotter the tread the faster it builds, and the slide's friction
	# power sets how much of that it gets - a hot tyre that has stopped sliding builds nothing.
	if vslip < slip_floor:
		return 0.0
	var thermal := clampf((temp - smoke_temp) / maxf(smoke_full_temp - smoke_temp, 1.0), 0.0, 1.0)
	var power := clampf(grip * fz * vslip / maxf(smoke_power_ref, 1.0), 0.0, 1.0)
	return thermal * lerpf(0.35, 1.0, power)

func _smooth(prev: float, target: float, dt: float, rel: float = -1.0) -> float:
	# Fast attack, slow release. CPUParticles3D.color is a uniform over the whole system, so a raw
	# per-frame intensity re-tints every live particle at once and the load pumping through the
	# bump stops under braking showed up as the cloud flickering. This rides over the troughs.
	var tau: float = attack if target > prev else (release if rel < 0.0 else rel)
	return move_toward(prev, target, dt / maxf(tau, 0.01))

func _light() -> Color:
	# Particles are unshaded, so they must be told what the light is doing or they stay at noon
	# brightness through dusk and night while the ground darkens around them.
	if _sun == null:
		return Color(1, 1, 1)
	var e: float = clampf(_sun.light_energy, 0.18, 1.35)
	return _sun.light_color.lerp(Color.WHITE, 0.45) * e

func ground_color(x: float, z: float) -> Color:
	# The colour the player actually SEES there - not the terrain's own colour, because wear.gd
	# paints the driven line dark and the car lives on that line. The wear fraction is recovered
	# from the grip the wear node reports against the stage's base grip, so no extra plumbing.
	return _ground_color_g0(x, z, NAN)

func _ground_color_g0(x: float, z: float, g0_known: float) -> Color:
	# ground_color() for a caller that ALREADY holds stage.grip_at(x, z) - the per-wheel loop does,
	# and resolving the same ground twice more to recover a wear fraction was two of the five
	# ground resolves each wheel paid every tick. Pass NAN to have it looked up here. Same colour to
	# the last bit either way: g0 is the same call's result, and wear.gd's grip_from_base() applies
	# the same factor to it that its grip_at() does.
	var base := Color(0.56, 0.48, 0.34)
	if stage != null and stage.has_method("_surface_color"):
		base = stage._surface_color(x, z)
	var src = car.surface_source if car != null and car.get("surface_source") != null else null
	if src != null and src != stage and src.has_method("grip_at") and src.get("wear_grip") != null:
		var g0: float = stage.grip_at(x, z) if is_nan(g0_known) else g0_known
		var g1: float = src.grip_from_base(x, z, g0) if src.has_method("grip_from_base") else src.grip_at(x, z)
		var wg: float = float(src.wear_grip)
		if g0 > 0.001 and absf(wg) > 0.001:
			var wn: float = clampf((g1 / g0 - 1.0) / wg, 0.0, 1.0)
			base = base.lerp(Color(0.08, 0.055, 0.04), clampf(wn * 1.05, 0.0, 0.84))
	# airborne dust is finer than the packed surface and scatters more light, so it reads a shade
	# lighter than the ground it came off - but only a shade, or it stops matching
	return base.lightened(0.10)

# --- per-frame ----------------------------------------------------------------------------

var winter_fx

func _physics_process(delta: float) -> void:
	_fade_marks(delta)
	if car == null or stage == null or not enabled or external_drive:
		return
	if stage_area != null and stage_area.snow != null and stage_area.in_area(car.global_position.x,car.global_position.z):
		if not is_instance_valid(winter_fx):
			winter_fx = preload("res://scripts/snow_effects.gd").new()
			stage_area.add_child(winter_fx)
		winter_fx.visible = true
		winter_fx.throw_snow(car,stage_area.snow,delta)
		return
	if is_instance_valid(winter_fx):
		winter_fx.visible = false
	var wheels: Array = car.get_wheels()
	if wheels.is_empty():
		return
	var v: float = car.linear_velocity.length()
	var mass := 1250.0
	if car.get("chassis_mass") != null:
		mass = float(car.chassis_mass)
	var fz_ref: float = mass * 9.81 * 0.25
	_lay_accum += delta
	var lay := _lay_accum > mark_interval
	if lay:
		_lay_accum = 0.0
	var fwd: Vector3 = -car.global_transform.basis.z
	var travel: Vector3 = car.linear_velocity
	var back: Vector3 = -travel.normalized() if travel.length() > 1.0 else -fwd
	var kick: Vector3 = (Vector3.UP + back * 0.55).normalized()
	var lit := _light()

	# Speed-driven quantities, smoothed: scale_min/max and amount_ratio are shader uniforms read
	# every frame, not values baked at spawn, so writing them raw resizes every LIVE particle at
	# once. Easing them means a change reads as the cloud swelling rather than popping.
	var p_d := plume_diameter_at(v)
	var p_dens := plume_density_at(v)
	var p_rise := lerpf(0.6, 1.7, plume_speed_t(v))     # faster cars throw it up harder, too
	_sz["pd"] = move_toward(float(_sz.get("pd", p_d)), p_d, delta * 6.0)
	_sz["pn"] = move_toward(float(_sz.get("pn", p_dens)), p_dens, delta / 0.7)
	_sz["pr"] = move_toward(float(_sz.get("pr", p_rise)), p_rise, delta / 0.7)
	_grow_bucket("plume", v)      # faster car -> the puff reaches full size sooner, not just bigger
	_grow_bucket("smoke", v)

	for i in range(mini(wheels.size(), 4)):
		var w = wheels[i]
		if not w.contact:
			for nm in _slots.keys():
				if _slot_cur[nm][i] == -1:
					continue                     # nothing of this layer is emitting; see _emit()
				for q in _slots[nm][i]:
					(q as GPUParticles3D).emitting = false
				_slot_cur[nm][i] = -1
			continue
		var cp: Vector3 = w.contact_point
		# D1: which of the four effects fire is now the ground map's call, not a grip threshold.
		# The retired `asphalt_grip = 1.2` export agreed with it on all 6608 golden-lattice points,
		# so this is a measured no-op - but a threshold would have started lying the moment D6
		# drags gravel onto tarmac, which is the whole reason the map exists.
		var tarmac: bool = stage.ground_map.is_tarmac_at(cp.x, cp.z)
		var vs: float = slip_speed(w, v)
		var sa: float = slip_frac(w, v, fz_ref)
		# THE GROUND IS ONLY ASKED WHAT SOMETHING WILL USE. This loop used to resolve the ground FIVE
		# times per wheel every tick - tarmac-or-not, grip, the colour, and two more grips inside
		# ground_color() - whether or not anything was emitting, which is why the four effects cost
		# over 200 us a tick with the car PARKED (measured 2026-11-17). The dust colour is only read
		# by a DIRT/DUST PLUME or DIRT/GRAVEL PARTICLE emitter that is actually running, so it is
		# fetched only when one will be; grip is the ASPHALT SMOKE power scale and the colour's wear
		# reference, so it is fetched only for those. What reaches each emitter is unchanged.
		var plume_t: float = 0.0 if tarmac else plume_frac(v, sa)
		var gravel_t: float = 0.0 if tarmac else gravel_frac(v, sa)
		var need_col: bool = _will_emit(i, "plume", plume_t, delta) \
				or _will_emit(i, "gravel", gravel_t, delta, release_gravel)
		var grip := 0.0                                  # still the SMOKE POWER scale, not a class
		if tarmac or need_col:
			grip = stage.grip_at(cp.x, cp.z)
		# Sampled on BOTH branches: winding a plume down over tarmac used to pass Color.WHITE, which
		# (being a live uniform) flashed the whole fading cloud white - the reported bug in its
		# purest form. Dust is the colour of the ground it was lifted off, wherever that is. (When
		# neither dust layer is running the value below is never read by anything.)
		var col := Color.WHITE
		if need_col:
			col = _ground_color_g0(cp.x, cp.z, grip)
		if tarmac:
			_emit(i, "plume", 0.0, delta, cp, kick, col, lit, 1.0, 1.0, 1.0)
			_emit(i, "gravel", 0.0, delta, cp, kick, col.darkened(0.14), lit, gravel_d, 1.0, 1.0, release_gravel)
			# ASPHALT SMOKE
			var press: float = smoke_frac(float(w.temp), float(w.Fz), vs, grip)
			_build[i] = smoke_build(_build[i], press, delta)
			_emit(i, "smoke", smoke_emit_at(_build[i]) * smoke_scale, delta, cp, kick,
					Color(0.90, 0.90, 0.92), lit, smoke_diameter_at(_build[i]),
					smoke_density_at(v, _build[i]), 1.0, smoke_release)
			if lay and sa > 0.12:
				_lay_mark(cp, w.contact_normal, fwd, clampf(sa, 0.0, 1.0))   # ASPHALT TIRE TRACKS
		else:
			_emit(i, "smoke", 0.0, delta, cp, kick, Color.WHITE, lit, 1.0, 1.0, 1.0, smoke_release)
			_build[i] = maxf(_build[i] - delta / maxf(smoke_decay_time, 0.05), 0.0)
			# DIRT/DUST PLUMES - smaller and lower off grass (see plume_grass_end_mult)
			var p_mult := 1.0
			var p_kick := 1.0
			if need_col and stage.ground_map.surface_at(cp.x, cp.z) == 0:     # GroundMap.Surface.GRASS
				var end_now: float = plume_end_mult if plume_big else 1.0
				p_mult = minf(plume_grass_end_mult, end_now) / maxf(end_now, 0.01)
				p_kick = plume_grass_kick
			_emit(i, "plume", plume_t, delta, cp, kick, col, lit,
					float(_sz["pd"]) * p_mult, float(_sz["pn"]), float(_sz["pr"]) * p_kick)
			# DIRT/GRAVEL PARTICLES
			if gravel_stones:
				var throw: Vector3 = _gravel_throw(w, fwd, travel)
				if gravel_t > 0.0 and _gravel_mat != null:
					_gravel_mat.set_shader_parameter("streak", throw.length() * 0.7 * gravel_shutter)
					if _sun != null:
						_gravel_mat.set_shader_parameter("sun_toward", _sun.global_transform.basis.z.normalized())
				_emit(i, "gravel", gravel_t, delta, cp, throw.normalized(), col.darkened(0.14), lit,
						gravel_d, 1.0, throw.length() / float(LAYERS["gravel"]["rise"]), release_gravel)
			else:
				_emit(i, "gravel", gravel_t, delta, cp, kick, col.darkened(0.14), lit,
						gravel_d, 1.0, 1.0, release_gravel)

func bench_drive(delta: float, v: float, contacts: Array, on: bool) -> void:
	# The plume half of _physics_process for bench.gd: the same speed-driven size, density, rise and
	# growth bucket, the same _emit() and the same ground colour, at full intensity (`on`) or winding
	# down (not `on`), from four contact points the bench puts on the ground under the frozen car.
	var travel: Vector3 = car.linear_velocity
	var back: Vector3 = -travel.normalized() if travel.length() > 1.0 else car.global_transform.basis.z
	var kick: Vector3 = (Vector3.UP + back * 0.55).normalized()
	var lit := _light()
	_sz["pd"] = move_toward(float(_sz.get("pd", plume_diameter_at(v))), plume_diameter_at(v), delta * 6.0)
	_sz["pn"] = move_toward(float(_sz.get("pn", plume_density_at(v))), plume_density_at(v), delta / 0.7)
	var rise := lerpf(0.6, 1.7, plume_speed_t(v))
	_grow_bucket("plume", v)
	for i in range(mini(contacts.size(), 4)):
		var cp: Vector3 = contacts[i]
		_emit(i, "plume", 1.0 if on else 0.0, delta, cp, kick, ground_color(cp.x, cp.z), lit,
				float(_sz["pd"]), float(_sz["pn"]), rise)

func bench_drive_smoke(delta: float, v: float, contacts: Array, on: bool) -> void:
	# The ASPHALT SMOKE half of _physics_process for bench.gd (--bench-smoke): a fully built burn
	# (build 1.0, the size and density a long hot slide reaches) from the two contacts the bench
	# gives it, at the car speed the bench passes, winding down through smoke_release when not `on`.
	var travel: Vector3 = car.linear_velocity
	var back: Vector3 = -travel.normalized() if travel.length() > 1.0 else car.global_transform.basis.z
	var kick: Vector3 = (Vector3.UP + back * 0.55).normalized()
	var lit := _light()
	_grow_bucket("smoke", v)
	var b := 1.0 if on else 0.0
	for i in range(mini(contacts.size(), 4)):
		_emit(i, "smoke", smoke_emit_at(b) * smoke_scale, delta, contacts[i], kick,
				Color(0.90, 0.90, 0.92), lit, smoke_diameter_at(1.0), smoke_density_at(v, 1.0), 1.0, smoke_release)

func _will_emit(i: int, layer: String, target: float, dt: float, rel: float = -1.0) -> bool:
	# What _emit() is about to decide for this wheel and layer, without deciding it: the same
	# smoothing step from the same state, compared against the same floor. Lets the caller skip
	# fetching inputs that an idle emitter would never read.
	return _smooth(_sm[layer][i], target, dt, rel) > 0.01

func _emit(i: int, layer: String, target: float, dt: float, cp: Vector3, kick: Vector3, col: Color, lit: Color, diameter: float, density: float, rise_mult: float, rel: float = -1.0) -> void:
	var arr: Array = _sm[layer]
	arr[i] = _smooth(arr[i], target, dt, rel)
	var amt: float = arr[i]
	var slots: Array = _slots[layer][i]
	var idle: Array = _slot_idle[layer][i]
	for g in range(idle.size()):
		idle[g] = float(idle[g]) + dt
	if amt <= 0.01:
		# _slot_cur == -1 already means every emitter of this layer and wheel is off (they are built
		# off, and every path that turns one on records it there), so an idle layer writes nothing.
		# It used to re-send `emitting = false` to every slot every tick - a RenderingServer call each.
		if _slot_cur[layer][i] != -1:
			for q in slots:
				(q as GPUParticles3D).emitting = false
			_slot_cur[layer][i] = -1
		return
	var gi := _pick_slot(layer, i, col)
	for g in range(slots.size()):
		if g != gi:
			(slots[g] as GPUParticles3D).emitting = false   # retired: its particles finish as born
	idle[gi] = 0.0
	var p: GPUParticles3D = slots[gi]
	var spec: Dictionary = _spec[layer]
	var pm: ParticleProcessMaterial = p.process_material
	p.global_position = cp + Vector3.UP * 0.05
	pm.direction = kick if kick.length() > 0.01 else Vector3.UP
	var rise: float = float(spec["rise"]) * rise_mult
	pm.initial_velocity_min = rise * 0.35 * amt
	pm.initial_velocity_max = rise * amt
	pm.scale_min = diameter * 0.82        # the mesh is a unit quad, so scale IS diameter in metres
	pm.scale_max = diameter * 1.22
	p.amount_ratio = clampf(density * (0.4 + 0.6 * amt), 0.03, 1.0)
	var a_max: float = float(spec["alpha"])
	# The emitter's OWN colour, not this frame's ground - that is the whole point. Alpha still moves
	# with intensity (it always has, and it reads as the cloud thinning rather than re-colouring).
	var tint: Color = _slot_col[layer][i][gi] if bool(spec.get("tint", false)) else col
	var c := Color(tint.r * lit.r, tint.g * lit.g, tint.b * lit.b)
	c.a = clampf(a_max * (0.35 + 0.65 * amt), 0.0, a_max)
	pm.color = c
	p.emitting = true

func _lay_mark(pos: Vector3, nrm: Vector3, fwd: Vector3, amt: float) -> void:
	var y := nrm.normalized()
	var zc := fwd - y * fwd.dot(y)
	zc = zc.normalized() if zc.length() > 0.01 else Vector3.FORWARD
	var xc := y.cross(zc).normalized()
	zc = xc.cross(y).normalized()
	var idx := _mark_next
	_mark_next = (_mark_next + 1) % mark_pool
	_mm.set_instance_transform(idx, Transform3D(Basis(xc, y, zc), pos + y * 0.02))
	var a: float = clampf(0.30 + 0.45 * amt, 0.0, 0.85)
	_mm.set_instance_color(idx, Color(0.08, 0.06, 0.05, a))
	_marks.append({"i": idx, "t": 0.0, "a": a})

func _fade_marks(delta: float) -> void:
	if _mm == null:
		return
	var keep: Array = []
	for m in _marks:
		m["t"] += delta
		var k: float = 1.0 - m["t"] / maxf(mark_fade, 0.01)
		if k <= 0.0:
			_mm.set_instance_color(m["i"], Color(0, 0, 0, 0))
			continue
		_mm.set_instance_color(m["i"], Color(0.08, 0.06, 0.05, m["a"] * k))
		keep.append(m)
	_marks = keep
