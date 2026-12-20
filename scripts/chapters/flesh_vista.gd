extends RefCounted

## Chapter XIV (ch14_flesh) — The Fleshworks: Monumental Kinetic Breathing Machine Below the Hollow.
##
## A breathtaking bio-mechanical subterranean cathedral of carved bone-ivory buttresses,
## burnished alchemical brass, hanging cardiac bells, luminous teal fluid conduits & reservoirs,
## and sweeping wine-red braided cable networks — deeply architectural and organic, avoiding gore.
##
## Spatial clearance contract (ground y = 0, strictly non-colliding, zero Light3D, zero Environment edits):
##   - Central Hall (OPEN ceiling): x in [-12, +12], z in [-16, +38] -> clear of solids below y = 12.8
##   - North Finale:                x in [-16, +16], z in [-54, -16] -> clear of solids below y = 12.8
##   - East & West Wings:          |x| in [12, 52],  z in [-16, +16] -> clear of solids below y = 12.8
##   - Deep abyssal reservoir sits strictly at y = -17.5 beneath playable footprints.
##
## Key sightlines:
##   - Player at (0, 1.6, 30) looking North (-Z): framed by curving South Approach ivory buttresses
##     and side-canal vistas (|x| > 13.5, z = 18..38), looking directly at the Great Beating Organ
##     suspended over the Central Hall (0, 23.0, -3.5) with the Great Luminous Teal Rose-Valve and
##     North Aortic Apse (z = -62..-84) soaring behind it.
##   - Player at (0, 1.6, 5) looking Up (+Y): gazing directly into the pulsing scalloped brass-and-ivory
##     bell-mouth of the Great Beating Organ, its counter-oscillating astrolabe gimbal rings, swinging
##     luminous teal clapper, 4 flanking crossing cardiac bells, and converging cathedral rib-vault dome.
##
## Public API:
##   static func build(game, root: Node3D, st: Dictionary) -> void
##   static func step(game, st: Dictionary, delta: float) -> void
##   Reads st.get("pulse", 0.0) in [0..1] (0..0.5 inhale, 0.5..1.0 exhale),
##   st.get("lung_done", false), st.get("loom_done", false), and st.get("core_done", false).

const VISTA_SHADER := preload("res://shaders/flesh_vista.gdshader")
const ORGAN_SHADER := preload("res://shaders/flesh_organ.gdshader")
const FLUID_SHADER := preload("res://shaders/flesh_fluid.gdshader")
const SHAFTS_SHADER := preload("res://shaders/flesh_shafts.gdshader")
const MOTES_SHADER := preload("res://shaders/flesh_motes.gdshader")
const FLOOR_SIGNAL_SHADER := preload("res://shaders/flesh_floor_signal.gdshader")

const META := &"flesh_vista"

# Material bands for flesh_vista.gdshader (UV2.x)
const MAT_IVORY := 0.00
const MAT_BRASS := 0.20
const MAT_CAVERN := 0.40
const MAT_CABLE := 0.60
const MAT_VELLUM := 0.80
const MAT_CONDUIT := 1.00

# Emissive modes for flesh_vista.gdshader (UV2.y)
const EM_NONE := 0.00
const EM_TEAL_VEIN := 0.25
const EM_ROSE_IRIS := 0.50
const EM_BRASS_LAMP := 0.75
const EM_WINE_PULSE := 0.95

# Material bands for flesh_organ.gdshader (UV2.x)
const OMAT_IVORY := 0.00
const OMAT_BRASS := 0.33
const OMAT_VELLUM := 0.66
const OMAT_CORE := 1.00

# Hero anchors
const ORGAN_CENTER := Vector3(0.0, 23.0, -3.5)
const APSE_ROSE_CENTER := Vector3(0.0, 34.0, -72.0)

# Cached procedural reusable meshes
static var _unit_quad: QuadMesh
static var _cardiac_bell_mesh: ArrayMesh
static var _organ_core_mesh: ArrayMesh
static var _organ_pipes_mesh: ArrayMesh
static var _organ_ring_outer_mesh: ArrayMesh
static var _organ_ring_inner_mesh: ArrayMesh
static var _organ_clapper_mesh: ArrayMesh
static var _organ_piston_mesh: ArrayMesh


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_ensure_cached_meshes()

	var container := Node3D.new()
	container.name = "flesh_vista"
	root.add_child(container)

	var rng := RandomNumberGenerator.new()
	rng.seed = 140814

	var vista_mat := ShaderMaterial.new()
	vista_mat.shader = VISTA_SHADER
	vista_mat.set_shader_parameter("u_use_instance_custom", false)

	var organ_mat := ShaderMaterial.new()
	organ_mat.shader = ORGAN_SHADER
	organ_mat.set_shader_parameter("u_use_instance_custom", false)

	var bells_mat := ShaderMaterial.new()
	bells_mat.shader = ORGAN_SHADER
	bells_mat.set_shader_parameter("u_use_instance_custom", true)

	var fluid_mat := ShaderMaterial.new()
	fluid_mat.shader = FLUID_SHADER

	var shafts_mat := ShaderMaterial.new()
	shafts_mat.shader = SHAFTS_SHADER

	var motes_mat := ShaderMaterial.new()
	motes_mat.shader = MOTES_SHADER

	var floor_signal_mat := ShaderMaterial.new()
	floor_signal_mat.shader = FLOOR_SIGNAL_SHADER

	var vista_glass_mat := StandardMaterial3D.new()
	vista_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vista_glass_mat.albedo_color = Color(0.18, 0.72, 0.76, 0.14)
	vista_glass_mat.roughness = 0.14
	vista_glass_mat.metallic = 0.12
	vista_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 9 spatially disjoint static architectural sectors so every AABB remains outside playable footprints.
	var sectors := {
		"sw_side": _new_sector(),
		"se_side": _new_sector(),
		"nw_pocket": _new_sector(),
		"ne_pocket": _new_sector(),
		"north_apse": _new_sector(),
		"south_throat": _new_sector(),
		"west_outer": _new_sector(),
		"east_outer": _new_sector(),
		"overhead_vault": _new_sector(),
	}

	# 1. South Approach Side Vistas (|x| >= 14.0, z in [17.8..42.0]) — rich flanking cathedral canals!
	_build_south_side_vista(sectors.sw_side, -1.0, rng)
	_build_south_side_vista(sectors.se_side, 1.0, rng)

	# 2. NW & NE Crossing Pier-Clusters & Subterranean Cloister Pockets (|x| >= 18.5, z <= -18.5).
	_build_north_cloister_pocket(sectors.nw_pocket, -1.0, rng)
	_build_north_cloister_pocket(sectors.ne_pocket, 1.0, rng)

	# 3. Great North Aortic Apse & Luminous Teal Rose-Valve (z <= -56.5).
	_build_north_apse(sectors.north_apse, rng)

	# 4. East & West Outer Cavern Walls & Intake Bellows Roses (|x| >= 54.5).
	_build_outer_wing_cavern(sectors.west_outer, -1.0, rng)
	_build_outer_wing_cavern(sectors.east_outer, 1.0, rng)

	# 5. South Cavern Threshold & Ascending Hollow Umbilical Shaft (z >= 40.5).
	_build_south_throat(sectors.south_throat, rng)

	# 6. Overhead Cathedral Rib-Vault Canopy, High Oculus Crown & Organ Suspension Tendons (y >= 15.5).
	_build_overhead_vault(sectors.overhead_vault, rng)

	# Commit all 9 batched static sectors (9 draw calls for the entire monumental cavern!).
	for sname: String in sectors.keys():
		_commit_sector(container, sname, sectors[sname], vista_mat)

	# 7. Luminous Teal Fluid Side Canals, Cloister Cisterns, Deep Abyssal Basin & Vertical Cascades.
	_build_fluid_networks(container, fluid_mat)

	# 8. Hero Centerpiece: THE GREAT BEATING ORGAN suspended above the Central Hall!
	var organ_rig := _build_hero_organ(container, organ_mat)

	# 9. 26 GPU-Animated Hanging Cardiac Bells across side canals, crossing, cloisters & North Apse.
	_build_cardiac_bells(container, bells_mat)

	# 10. Volumetric Luminous Breath-Shafts & High Cavern Oculus Mist Canopy.
	_build_breath_shafts(container, shafts_mat)

	# 11. 520 GPU-Animated Drifting Bioluminescent Teal Spores, Brass Motes & Harmonic Embers.
	_build_cavern_motes(container, motes_mat, rng)

	# 12. Non-colliding transparent glass canal balustrades & observation panes.
	_build_vista_glass(container, vista_glass_mat)

	# 13. Non-colliding animated floor signal reflecting st.lung_done / st.loom_done.
	_build_floor_signal(container, floor_signal_mat)

	var init_done := bool(st.get("core_done", false)) if st != null else false
	var init_lung := bool(st.get("lung_done", false)) if st != null else false
	var init_loom := bool(st.get("loom_done", false)) if st != null else false
	var init_pulse := _read_pulse(st)
	var init_val := 1.0 if init_done else 0.0

	var runtime := {
		"container": container,
		"vista_mat": vista_mat,
		"organ_mat": organ_mat,
		"bells_mat": bells_mat,
		"fluid_mat": fluid_mat,
		"shafts_mat": shafts_mat,
		"motes_mat": motes_mat,
		"floor_signal_mat": floor_signal_mat,
		"organ_rig": organ_rig,
		"time": 0.0,
		"pulse": init_pulse,
		"lung": 1.0 if init_lung else 0.0,
		"loom": 1.0 if init_loom else 0.0,
		"done": init_val,
		"done_wave": init_val,
		"prev_done": init_done,
	}

	root.set_meta(META, runtime)
	if game != null and game is Object:
		var lr = game.get("level_root")
		if lr is Node3D and is_instance_valid(lr) and lr != root:
			lr.set_meta(META, runtime)

	_apply_runtime(runtime)


static func step(game, st: Dictionary, delta: float) -> void:
	var runtime := _resolve_runtime(game)
	if runtime.is_empty():
		return
	var container: Node3D = runtime.get("container")
	if not is_instance_valid(container):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var done_now := bool(st.get("core_done", false)) if st != null else false
	var prev_done := bool(runtime.get("prev_done", false))
	if done_now and not prev_done:
		runtime.done_wave = 0.0
	runtime.prev_done = done_now

	var target_done := 1.0 if done_now else 0.0
	var rate := 0.52 if target_done > float(runtime.done) else 0.90
	runtime.done = move_toward(float(runtime.done), target_done, dt * rate)
	if target_done > 0.5:
		runtime.done_wave = minf(1.0, float(runtime.done_wave) + dt * 0.34)
	else:
		runtime.done_wave = move_toward(float(runtime.done_wave), 0.0, dt * 0.72)

	runtime.time = float(runtime.time) + dt
	runtime.pulse = _read_pulse(st)
	var target_lung := 1.0 if (st != null and bool(st.get("lung_done", false))) else 0.0
	var target_loom := 1.0 if (st != null and bool(st.get("loom_done", false))) else 0.0
	runtime.lung = move_toward(float(runtime.get("lung", 0.0)), target_lung, dt * 1.4)
	runtime.loom = move_toward(float(runtime.get("loom", 0.0)), target_loom, dt * 1.4)
	_apply_runtime(runtime)


static func _read_pulse(st: Dictionary) -> float:
	if st == null:
		return 0.0
	return fposmod(float(st.get("pulse", 0.0)), 1.0)


static func _apply_runtime(runtime: Dictionary) -> void:
	var t := float(runtime.time)
	var pulse := float(runtime.pulse)
	var done_eased := _smoothstep(0.0, 1.0, float(runtime.done))
	var wave_eased := _smoothstep(0.0, 1.0, float(runtime.done_wave))

	# Smooth 0..1 inhale-exhale curve (0 at start inhale, 1 at peak inhale pulse=0.5, 0 at end exhale).
	var breath := 0.5 - 0.5 * cos(pulse * TAU)
	# Double-beat cardiac systole ("lub-dub") around the inhale->exhale turn.
	var beat_1 := exp(-pow((pulse - 0.50) * 14.0, 2.0))
	var beat_2 := exp(-pow((pulse - 0.63) * 18.0, 2.0)) * 0.62
	var systole := clampf(beat_1 + beat_2, 0.0, 1.0)

	var vista_mat: ShaderMaterial = runtime.vista_mat
	vista_mat.set_shader_parameter("u_time", t)
	vista_mat.set_shader_parameter("u_pulse", pulse)
	vista_mat.set_shader_parameter("u_breath", breath)
	vista_mat.set_shader_parameter("u_systole", systole)
	vista_mat.set_shader_parameter("u_done", done_eased)
	vista_mat.set_shader_parameter("u_done_wave", wave_eased)

	for mkey: String in ["organ_mat", "bells_mat", "fluid_mat", "shafts_mat", "motes_mat"]:
		var mat: ShaderMaterial = runtime[mkey]
		mat.set_shader_parameter("u_time", t)
		mat.set_shader_parameter("u_pulse", pulse)
		mat.set_shader_parameter("u_breath", breath)
		mat.set_shader_parameter("u_systole", systole)
		mat.set_shader_parameter("u_done", done_eased)

	var floor_mat: ShaderMaterial = runtime.get("floor_signal_mat")
	if floor_mat != null:
		floor_mat.set_shader_parameter("u_time", t)
		floor_mat.set_shader_parameter("u_pulse", pulse)
		floor_mat.set_shader_parameter("u_breath", breath)
		floor_mat.set_shader_parameter("u_systole", systole)
		floor_mat.set_shader_parameter("u_lung", _smoothstep(0.0, 1.0, float(runtime.get("lung", 0.0))))
		floor_mat.set_shader_parameter("u_loom", _smoothstep(0.0, 1.0, float(runtime.get("loom", 0.0))))
		floor_mat.set_shader_parameter("u_done", done_eased)

	_animate_hero_organ(runtime.organ_rig, t, pulse, breath, systole, done_eased)


# ---------------------------------------------------------------------------
# Hero Centerpiece: The Great Beating Organ
# ---------------------------------------------------------------------------

static func _build_hero_organ(parent: Node3D, organ_mat: Material) -> Dictionary:
	var rig := Node3D.new()
	rig.name = "great_beating_organ"
	rig.position = ORGAN_CENTER
	parent.add_child(rig)

	var core_mi := _attach_mesh(rig, "organ_core", _organ_core_mesh, organ_mat)
	core_mi.custom_aabb = AABB(Vector3(-12.0, -11.0, -12.0), Vector3(24.0, 24.0, 24.0))

	var pipes_mi := _attach_mesh(rig, "organ_aortic_pipes", _organ_pipes_mesh, organ_mat)
	pipes_mi.custom_aabb = AABB(Vector3(-13.0, 4.0, -13.0), Vector3(26.0, 30.0, 26.0))

	var outer_ring := _attach_mesh(rig, "organ_ring_outer", _organ_ring_outer_mesh, organ_mat)
	var inner_ring := _attach_mesh(rig, "organ_ring_inner", _organ_ring_inner_mesh, organ_mat)

	var clapper_pivot := Node3D.new()
	clapper_pivot.name = "organ_clapper_pivot"
	clapper_pivot.position = Vector3(0.0, -2.0, 0.0)
	rig.add_child(clapper_pivot)
	_attach_mesh(clapper_pivot, "organ_clapper", _organ_clapper_mesh, organ_mat)

	# 4 symmetrical articulated radial bellows pistons around the organ equator.
	var pistons: Array[Node3D] = []
	for i in 4:
		var ang := float(i) * PI * 0.5
		var p_node := Node3D.new()
		p_node.name = "organ_piston_%d" % i
		p_node.rotation.y = ang
		rig.add_child(p_node)
		_attach_mesh(p_node, "piston_mesh", _organ_piston_mesh, organ_mat)
		pistons.append(p_node)

	return {
		"root": rig,
		"core": core_mi,
		"pipes": pipes_mi,
		"outer_ring": outer_ring,
		"inner_ring": inner_ring,
		"clapper": clapper_pivot,
		"pistons": pistons,
	}


static func _animate_hero_organ(
	rig: Dictionary,
	t: float,
	pulse: float,
	breath: float,
	systole: float,
	done_eased: float
) -> void:
	var root_n: Node3D = rig.root
	if not is_instance_valid(root_n):
		return

	var relax := lerpf(1.0, 0.72, done_eased)
	# Dignified vertical breathing lift (strictly stays >= y = 22.8 so clapper tip stays >= y = 13.7!).
	root_n.position = ORGAN_CENTER + Vector3(0.0, (breath * 0.62 - systole * 0.16) * relax, 0.0)
	# Very gentle organic breathing sway
	root_n.rotation = Vector3(
		sin(t * 0.31) * 0.022,
		sin(t * 0.17) * 0.045,
		cos(t * 0.27) * 0.022
	)

	var outer_ring: Node3D = rig.outer_ring
	outer_ring.rotation = Vector3(
		0.14 * sin(pulse * TAU) * relax + 0.08 * sin(t * 0.42),
		t * 0.14 + breath * 0.18,
		0.12 * cos(pulse * TAU) * relax
	)

	var inner_ring: Node3D = rig.inner_ring
	inner_ring.rotation = Vector3(
		0.36 + 0.16 * cos(pulse * TAU) * relax,
		-t * 0.21 - breath * 0.24,
		0.22 * sin(t * 0.36 + 1.1)
	)

	# Inner pendulum clapper tolls gently on cardiac systole
	var clapper: Node3D = rig.clapper
	var toll_x := sin(t * 0.78) * 0.09 + sin(pulse * TAU) * 0.075 * relax
	var toll_z := cos(t * 0.64) * 0.065 + systole * 0.045 * relax
	clapper.rotation = Vector3(toll_x, t * 0.22, toll_z)

	# 4 radial bellows pistons expand smoothly outward on inhale and press inward on exhale!
	var pistons: Array = rig.pistons
	var stroke := (breath * 0.92 + systole * 0.22) * relax
	for i in pistons.size():
		var p_node: Node3D = pistons[i]
		var ang := float(i) * PI * 0.5
		var r_off := 5.75 + stroke
		p_node.position = Vector3(cos(ang) * r_off, 0.45 + breath * 0.24 * relax, -sin(ang) * r_off)
		p_node.scale = Vector3(1.0 + stroke * 0.08, 1.0 + breath * 0.06 * relax, 1.0 + stroke * 0.08)


# ---------------------------------------------------------------------------
# 1. South Approach Side Vistas (|x| >= 14.0, z in [17.8..42.0])
# ---------------------------------------------------------------------------

static func _build_south_side_vista(sec: Dictionary, side: float, rng: RandomNumberGenerator) -> void:
	var ivory_warm := Color(0.95, 0.91, 0.84, 0.0)
	var ivory_deep := Color(0.84, 0.80, 0.74, 0.0)
	var brass_col := Color(0.96, 0.86, 0.66, 0.0)
	var cavern_col := Color(0.76, 0.74, 0.82, 0.0)
	var teal_col := Color(0.72, 0.98, 0.92, 0.0)
	var wine_col := Color(0.95, 0.76, 0.80, 0.0)

	# Stepped carved ivory basin walls enclosing the South Approach Side Canal (strictly |x| >= 13.6, z >= 17.8)
	# Lowered inner parapet sill (top at y = -3.4) lets players look straight down into the glowing turquoise canal!
	_sec_box(sec, Vector3(side * 14.3, -11.4, 30.8), Vector3(1.4, 16.0, 26.0), Vector3.ZERO, ivory_deep, MAT_IVORY, EM_NONE)
	_sec_box(sec, Vector3(side * 28.0, -11.4, 17.9), Vector3(28.0, 13.0, 1.4), Vector3.ZERO, ivory_deep, MAT_IVORY, EM_NONE)
	_sec_box(sec, Vector3(side * 37.5, -13.5, 31.2), Vector3(6.5, 22.0, 26.0), Vector3.ZERO, cavern_col, MAT_CAVERN, EM_NONE)

	# Ornate brass canal coping rail & stanchions framing the transparent glass canal balustrade!
	_sec_box(sec, Vector3(side * 14.2, -3.25, 30.8), Vector3(0.52, 0.34, 25.8), Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(side * 14.2, -1.05, 30.8), Vector3(0.24, 0.14, 25.8), Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
	for gz: float in [18.5, 23.0, 27.5, 32.0, 36.5, 41.0]:
		_sec_cyl(sec, Vector3(side * 14.2, -2.15, gz), 0.11, 0.11, 2.2, 8, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(side * 28.0, -4.8, 17.9), Vector3(27.8, 0.48, 1.55), Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(side * 15.2, -5.1, 30.8), Vector3(0.32, 0.48, 25.0), Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Dedicated South-side wing-vault anchor piers at z = 19.8 for overhead East/West wing ribs (|x| = 37, 49)
	for wx: float in [37.0, 49.0]:
		_sec_fluted_pillar(sec, Vector3(side * wx, 2.0, 19.8), 1.45, 1.05, 44.0, 8, ivory_deep, MAT_IVORY, EM_NONE)
		for cy: float in [-3.5, 6.0, 15.5]:
			_sec_cyl(sec, Vector3(side * wx, cy, 19.8), 1.52, 1.52, 0.56, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

	# 4 monumental flanking Ivory Cathedral Buttress Bays along the South Approach (z = 19.5, 25.5, 31.5, 37.5).
	var bay_zs: Array[float] = [19.5, 25.5, 31.5, 37.5]
	for idx in bay_zs.size():
		var bz := bay_zs[idx]
		var is_crossing := idx == 0

		# Inner cathedral pier shaft pushed outward slightly (|x| = 17.0..17.8) for a wide-open eye-level vista!
		var ix := side * (17.8 if is_crossing else 17.0)
		var pier_w := 2.6 if is_crossing else 1.65
		var pier_h := 56.0 if is_crossing else 32.0
		var top_y := -18.0 + pier_h
		_sec_fluted_pillar(sec, Vector3(ix, -18.0 + pier_h * 0.5, bz), pier_w * 0.56, pier_w * 0.44, pier_h, 8, ivory_warm, MAT_IVORY, EM_NONE)

		# Stepped burnished brass collar bands hugging the ivory pier
		for cy: float in [-4.5, 0.8, 5.8, 11.4, 17.5]:
			if cy < top_y - 1.5:
				_sec_cyl(sec, Vector3(ix, cy, bz), pier_w * 0.62, pier_w * 0.62, 0.48, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

		# Slim recessed luminous teal perfusion flute on the hall-facing side of the pier
		var flute_x := ix - side * (pier_w * 0.48)
		_sec_cyl(sec, Vector3(flute_x, 6.2, bz), 0.16, 0.13, 12.0, 8, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)
		# Brass pressure lantern brackets at eye-friendly heights (y = 3.6 and y = 10.6)
		for ly: float in [3.6, 10.6]:
			var lx := ix - side * (pier_w * 0.58)
			_sec_box(sec, Vector3(lx, ly, bz), Vector3(0.45, 0.22, 0.36), Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
			_sec_cyl(sec, Vector3(lx - side * 0.16, ly - 0.34, bz), 0.18, 0.24, 0.58, 8, Vector3.ZERO, brass_col, MAT_BRASS, EM_BRASS_LAMP)

		# Outer counter-buttress pier across the glowing teal side canal (|x| = 27.8)
		var ox := side * 27.8
		var oh := 42.0 + rng.randf_range(-2.0, 4.0)
		_sec_fluted_pillar(sec, Vector3(ox, -20.0 + oh * 0.5, bz + 0.6), 1.45, 1.05, oh, 8, ivory_deep, MAT_IVORY, EM_NONE)
		for cy: float in [-3.5, 4.2, 12.0, 20.5]:
			_sec_cyl(sec, Vector3(ox, cy, bz + 0.6), 1.48, 1.48, 0.55, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

		# Graceful flying ivory buttress rib sweeping from outer pier up to the inner cathedral pier!
		_sec_swept_arch(
			sec,
			Vector3(ox - side * 0.8, 7.5, bz + 0.5),
			Vector3(side * 22.0, 14.2, bz + 0.2),
			Vector3(ix + side * 0.5, 14.8, bz),
			0.66, 0.46, 10, 7, ivory_warm, MAT_IVORY, EM_NONE
		)
		# Upper secondary flying rib
		_sec_swept_arch(
			sec,
			Vector3(ox - side * 0.6, 18.0, bz + 0.5),
			Vector3(side * 22.4, 25.5, bz + 0.2),
			Vector3(ix + side * 0.5, 27.0, bz),
			0.54, 0.40, 10, 7, ivory_warm, MAT_IVORY, EM_NONE
		)

		# Curved ivory davit arm projecting out over the side canal to suspend the side-vista Cardiac Bell!
		var bell_x := side * (21.0 if idx % 2 == 0 else 25.2)
		var bell_y := 15.2 if idx % 2 == 0 else 17.8
		var davit_root := Vector3(ix + side * 0.7, bell_y - 1.2, bz + 1.2) if idx % 2 == 0 else Vector3(ox - side * 0.8, bell_y - 1.0, bz + 1.2)
		_sec_swept_arch(
			sec,
			davit_root,
			Vector3(lerpf(davit_root.x, bell_x, 0.55), bell_y + 1.8, bz + 1.3),
			Vector3(bell_x, bell_y + 0.3, bz + 1.5),
			0.38, 0.24, 8, 6, brass_col, MAT_BRASS, EM_NONE
		)

	# 3 grounded Ivory-and-Brass Aqueduct Bridges spanning across the glowing side canal (z = 22.5, 28.5, 34.5),
	# anchored cleanly into canal-side corbel piers so no open tube ends float in mid-air!
	for az: float in [22.5, 28.5, 34.5]:
		var corbel_x := side * 19.2
		_sec_fluted_pillar(sec, Vector3(corbel_x, -7.2, az), 0.92, 0.68, 21.6, 8, ivory_deep, MAT_IVORY, EM_NONE)
		_sec_cyl(sec, Vector3(corbel_x, 3.6, az), 0.86, 0.76, 0.56, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
		_sec_cyl(sec, Vector3(corbel_x, -4.6, az), 1.02, 1.02, 0.48, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
		var p_a := Vector3(corbel_x, 2.5, az)
		var p_mid := Vector3(side * 28.2, 5.4, az)
		var p_b := Vector3(side * 38.0, 2.8, az)
		_sec_swept_arch(sec, p_a, p_mid, p_b, 0.54, 0.50, 12, 7, ivory_warm, MAT_IVORY, EM_NONE)
		# Glowing luminous teal perfusion trough running right on top of the curved aqueduct!
		_sec_swept_arch(
			sec,
			p_a + Vector3(0.0, 0.48, 0.0),
			p_mid + Vector3(0.0, 0.50, 0.0),
			p_b + Vector3(0.0, 0.48, 0.0),
			0.22, 0.22, 12, 6, teal_col, MAT_CONDUIT, EM_TEAL_VEIN
		)

	# Sweeping Wine-Red Braided Cable Harps lacing between buttresses and outer cliff colonnade!
	for idx in bay_zs.size() - 1:
		var z0 := bay_zs[idx]
		var z1 := bay_zs[idx + 1]
		for h_i in 3:
			var y_hi := 6.5 + float(h_i) * 5.2
			var sag := 1.4 + float(h_i) * 0.45
			# Inner longitudinal harp
			_sec_catenary(
				sec,
				Vector3(side * 17.2, y_hi, z0),
				Vector3(side * 17.2, y_hi, z1),
				sag, 0.14, 10, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.85
			)
			# Transverse diagonal cables draping from outer wall to inner piers
			_sec_catenary(
				sec,
				Vector3(side * 35.0, y_hi + 4.5, z0 + 2.0),
				Vector3(side * 17.3, y_hi + 0.4, z1),
				2.4, 0.16, 12, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.90
			)

	# Outer Tiered Organ-Pipe Cliff Colonnade & Cavern Wall (|x| = 36..56, z = 18..48)
	for i in 7:
		var cz := 18.5 + float(i) * 4.4
		var cx := side * (38.5 + sin(float(i) * 0.7) * 2.5)
		var ch := 48.0 + sin(float(i) * 1.1) * 8.0
		_sec_fluted_pillar(sec, Vector3(cx, -20.0 + ch * 0.5, cz), 2.1, 1.45, ch, 8, ivory_deep, MAT_IVORY, EM_NONE)
		# Brass organ-pipe clusters tucked between the cliff buttresses
		for p_i in 3:
			var px := cx - side * 1.8
			var pz := cz + (float(p_i) - 1.0) * 1.05
			var ph := 18.0 + float(p_i % 2) * 6.5 + rng.randf_range(0.0, 5.0)
			_sec_cyl(sec, Vector3(px, 2.0 + ph * 0.5, pz), 0.34, 0.30, ph, 8, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
			# Luminous teal bevel tip
			_sec_cyl(sec, Vector3(px, 2.0 + ph + 0.45, pz), 0.28, 0.12, 0.95, 8, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Deep outer basalt cavern backdrop shell behind the colonnade (|x| = 46..58, strictly z >= 18.0)
	_sec_box(sec, Vector3(side * 51.0, 14.0, 36.5), Vector3(10.0, 74.0, 35.0), Vector3(0.0, 0.0, side * -0.10), cavern_col, MAT_CAVERN, EM_NONE)


# ---------------------------------------------------------------------------
# 2. NW & NE Crossing Pier-Clusters & Subterranean Cloister Pockets
# ---------------------------------------------------------------------------

static func _build_north_cloister_pocket(sec: Dictionary, side: float, rng: RandomNumberGenerator) -> void:
	var ivory_warm := Color(0.95, 0.91, 0.84, 0.0)
	var ivory_deep := Color(0.84, 0.80, 0.74, 0.0)
	var brass_col := Color(0.96, 0.86, 0.66, 0.0)
	var cavern_col := Color(0.76, 0.74, 0.82, 0.0)
	var teal_col := Color(0.72, 0.98, 0.92, 0.0)
	var wine_col := Color(0.95, 0.76, 0.80, 0.0)

	# Colossal Crossing Corner Pier-Cluster at (±19.8, z = -19.8) — anchors the diagonal groin vaults!
	var cx := side * 19.8
	var cz := -19.8
	_sec_fluted_pillar(sec, Vector3(cx, 15.0, cz), 2.55, 1.95, 76.0, 10, ivory_warm, MAT_IVORY, EM_NONE)
	for sub_ang: float in [0.0, 1.57, 3.14, 4.71]:
		var sx := cx + cos(sub_ang) * 1.65
		var sz := cz + sin(sub_ang) * 1.65
		_sec_fluted_pillar(sec, Vector3(sx, 12.0, sz), 0.78, 0.58, 66.0, 7, ivory_deep, MAT_IVORY, EM_NONE)
	for cy: float in [-4.0, 2.0, 9.5, 17.5, 27.0, 38.0]:
		_sec_cyl(sec, Vector3(cx, cy, cz), 2.72, 2.72, 0.75, 12, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
	# Glowing vertical teal vein shaft facing the crossing
	_sec_cyl(sec, Vector3(cx - side * 2.15, 14.0, cz + 1.55), 0.34, 0.28, 36.0, 8, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Stepped carved ivory basin walls & brass weir lips enclosing the NW/NE Cloister Cistern (y = -6.5)
	# so the elevated glowing turquoise cistern never has floating bare edges!
	_sec_box(sec, Vector3(side * 18.0, -12.2, -37.0), Vector3(1.5, 12.6, 39.2), Vector3.ZERO, ivory_deep, MAT_IVORY, EM_NONE)
	_sec_box(sec, Vector3(side * 36.0, -12.2, -17.9), Vector3(36.6, 12.6, 1.5), Vector3.ZERO, ivory_deep, MAT_IVORY, EM_NONE)
	_sec_box(sec, Vector3(side * 18.0, -5.8, -37.0), Vector3(1.68, 0.48, 39.4), Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
	_sec_box(sec, Vector3(side * 36.0, -5.8, -17.9), Vector3(36.8, 0.48, 1.68), Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

	# Dedicated grounded piers for North Finale overhead vault arches (|x| = 21.8, z = -28, -40, -52)
	for nz: float in [-28.0, -40.0, -52.0]:
		_sec_fluted_pillar(sec, Vector3(side * 21.8, 2.0, nz), 1.55, 1.15, 44.0, 8, ivory_warm, MAT_IVORY, EM_NONE)
		for cy: float in [-3.5, 5.5, 15.5]:
			_sec_cyl(sec, Vector3(side * 21.8, cy, nz), 1.62, 1.62, 0.58, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

	# Dedicated North-side wing-vault anchor piers at z = -19.8 for overhead East/West wing ribs (|x| = 27.8, 37.0, 49.0)
	for wx: float in [27.8, 37.0, 49.0]:
		_sec_fluted_pillar(sec, Vector3(side * wx, 2.0, -19.8), 1.45, 1.05, 44.0, 8, ivory_deep, MAT_IVORY, EM_NONE)
		for cy: float in [-3.5, 6.0, 15.5]:
			_sec_cyl(sec, Vector3(side * wx, cy, -19.8), 1.52, 1.52, 0.56, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

	# Cloister Ivory Rib-Arcade stepping into the NW/NE pocket (|x| = 24..50, z = -22..-52)
	var cloister_pts: Array[Vector3] = [
		Vector3(side * 25.0, 0.0, -28.0),
		Vector3(side * 34.0, 0.0, -24.0),
		Vector3(side * 24.0, 0.0, -40.0),
		Vector3(side * 36.0, 0.0, -38.0),
		Vector3(side * 46.0, 0.0, -28.0),
		Vector3(side * 44.0, 0.0, -48.0),
	]
	for idx in cloister_pts.size():
		var bp := cloister_pts[idx]
		var h := 44.0 + float(idx % 3) * 8.0 + rng.randf_range(-2.0, 3.0)
		_sec_fluted_pillar(sec, Vector3(bp.x, -20.0 + h * 0.5, bp.z), 1.65, 1.15, h, 8, ivory_deep, MAT_IVORY, EM_NONE)
		for cy: float in [-2.5, 6.5, 16.0, 26.5]:
			_sec_cyl(sec, Vector3(bp.x, cy, bp.z), 1.70, 1.70, 0.58, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
		# Luminous brass lantern ring
		_sec_cyl(sec, Vector3(bp.x - side * 1.45, 7.2, bp.z + 0.6), 0.26, 0.26, 0.85, 8, Vector3.ZERO, brass_col, MAT_BRASS, EM_BRASS_LAMP)

	# Arched flying ivory ribs connecting the cloister piers across the glowing cistern!
	var pairs: Array[Array] = [[0, 1], [0, 2], [2, 3], [1, 3], [1, 4], [3, 5]]
	for pair in pairs:
		var a := cloister_pts[int(pair[0])]
		var b := cloister_pts[int(pair[1])]
		var mid := (a + b) * 0.5 + Vector3(0.0, 19.5, 0.0)
		_sec_swept_arch(sec, a + Vector3(0.0, 11.0, 0.0), mid, b + Vector3(0.0, 11.0, 0.0), 0.62, 0.50, 10, 7, ivory_warm, MAT_IVORY, EM_NONE)
		# Draped wine-red braided cable network beneath every cloister rib
		_sec_catenary(
			sec,
			a + Vector3(0.0, 16.0, 0.0),
			b + Vector3(0.0, 16.0, 0.0),
			3.2, 0.18, 12, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.90
		)
		_sec_catenary(
			sec,
			a + Vector3(0.0, 9.0, 0.0),
			b + Vector3(0.0, 9.0, 0.0),
			2.1, 0.14, 10, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.80
		)

	# Curved aqueduct manifold feeding luminous teal fluid from the pocket toward the Crossing Pier!
	_sec_swept_arch(
		sec,
		Vector3(side * 44.0, 5.5, -36.0),
		Vector3(side * 31.0, 9.5, -27.0),
		Vector3(cx + side * 1.4, 7.0, cz - 1.2),
		0.48, 0.42, 12, 7, teal_col, MAT_CONDUIT, EM_TEAL_VEIN
	)

	# Outer curved basalt & ivory cavern wall enclosing the NW/NE corner (|x| >= 55, z <= -20)
	_sec_box(sec, Vector3(side * 60.0, 16.0, -40.0), Vector3(12.0, 82.0, 38.0), Vector3(0.0, side * 0.24, side * -0.10), cavern_col, MAT_CAVERN, EM_NONE)


# ---------------------------------------------------------------------------
# 3. Great North Aortic Apse & Luminous Teal Rose-Valve (z <= -56.5)
# ---------------------------------------------------------------------------

static func _build_north_apse(sec: Dictionary, rng: RandomNumberGenerator) -> void:
	var ivory_warm := Color(0.96, 0.92, 0.85, 0.0)
	var ivory_deep := Color(0.84, 0.80, 0.74, 0.0)
	var brass_col := Color(0.98, 0.88, 0.68, 0.0)
	var cavern_col := Color(0.75, 0.72, 0.82, 0.0)
	var teal_col := Color(0.76, 0.99, 0.94, 0.0)
	var wine_col := Color(0.95, 0.76, 0.80, 0.0)

	# Semicircular apse amphitheater of 9 colossal carved ivory vertebral buttresses (strictly z <= -58).
	var apse_origin := Vector3(0.0, 0.0, -56.0)
	var apse_rx := 46.0
	var apse_rz := 28.0
	var pillar_pts: Array[Vector3] = []
	for i in 9:
		var u := float(i) / 8.0
		var ang := lerpf(0.18, PI - 0.18, u)
		var px := apse_origin.x + cos(ang) * apse_rx
		var pz := apse_origin.z - sin(ang) * apse_rz
		# Ensure strict clearance behind North Finale z <= -57.5
		pz = minf(pz, -57.5)
		pillar_pts.append(Vector3(px, 0.0, pz))

		var center_w := 1.0 - absf(u - 0.5) * 1.4
		var ph := 68.0 + center_w * 26.0
		var rad := 2.25 + center_w * 0.95
		_sec_fluted_pillar(sec, Vector3(px, -24.0 + ph * 0.5, pz), rad, rad * 0.66, ph, 10, ivory_warm, MAT_IVORY, EM_NONE)

		# Heavy riveted brass vertebral rings at majestic elevation intervals
		for cy: float in [-4.0, 8.0, 20.0, 34.0, 48.0, 60.0]:
			if cy < -24.0 + ph - 3.0:
				_sec_cyl(sec, Vector3(px, cy, pz), rad * 1.12, rad * 1.12, 0.95, 12, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

		# Vertical luminous teal conduit rib hugging the inner face of every apse spine
		var to_c := (Vector3(0.0, 0.0, -40.0) - Vector3(px, 0.0, pz)).normalized()
		var cpos := Vector3(px, 18.0, pz) + to_c * (rad * 0.92)
		_sec_cyl(sec, cpos, 0.42, 0.32, 54.0, 8, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Curved horizontal brass-and-ivory apse rib galleries linking the 9 spines!
	for gy: float in [14.5, 28.5, 44.0, 56.5]:
		for i in pillar_pts.size() - 1:
			var a := pillar_pts[i] + Vector3(0.0, gy, 0.0)
			var b := pillar_pts[i + 1] + Vector3(0.0, gy, 0.0)
			var mid := (a + b) * 0.5 + Vector3(0.0, 2.8, 0.0)
			_sec_swept_arch(sec, a, mid, b, 0.72, 0.72, 8, 7, ivory_deep, MAT_IVORY, EM_NONE)
			# Wine-red tension cables draped gracefully across each apse bay
			_sec_catenary(sec, a - Vector3(0.0, 1.2, 0.0), b - Vector3(0.0, 1.2, 0.0), 3.4, 0.22, 10, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.85)

	# THE GREAT LUMINOUS TEAL ROSE-VALVE centered at (0, 34.0, -72.0) — heroic northern focal mandala!
	var rc := APSE_ROSE_CENTER
	var rose_r := 13.5
	# Glowing recessed mandala disc (facing +Z toward the player!)
	_sec_disc_facing_z(sec, rc + Vector3(0.0, 0.0, -0.4), rose_r, 24, teal_col, MAT_CONDUIT, EM_ROSE_IRIS, 1.0)
	# Triple stepped concentric ivory-and-brass framing torus rings around the Rose-Valve
	_sec_torus_z(sec, rc, rose_r + 1.35, 1.25, 28, 10, ivory_warm, MAT_IVORY, EM_NONE)
	_sec_torus_z(sec, rc + Vector3(0.0, 0.0, 0.75), rose_r + 0.15, 0.68, 28, 10, brass_col, MAT_BRASS, EM_NONE)
	_sec_torus_z(sec, rc + Vector3(0.0, 0.0, 1.05), rose_r * 0.52, 0.44, 24, 8, brass_col, MAT_BRASS, EM_NONE)
	# 12 radial carved brass tracery spokes & wine-red tension filaments
	for k in 12:
		var ang := TAU * float(k) / 12.0
		var p_in := rc + Vector3(cos(ang) * 2.2, sin(ang) * 2.2, 0.95)
		var p_out := rc + Vector3(cos(ang) * (rose_r + 0.6), sin(ang) * (rose_r + 0.6), 0.85)
		_sec_tube_segment(sec, p_in, p_out, 0.26, 0.34, 6, brass_col, MAT_BRASS, EM_NONE)
	# Central glowing brass-and-teal boss hub
	_sec_cyl(sec, rc + Vector3(0.0, 0.0, 1.2), 2.35, 1.65, 1.6, 14, Vector3(PI * 0.5, 0.0, 0.0), brass_col, MAT_BRASS, EM_NONE)
	_sec_cyl(sec, rc + Vector3(0.0, 0.0, 2.0), 1.25, 0.85, 0.5, 12, Vector3(PI * 0.5, 0.0, 0.0), teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Monumental flanking organ-pipe towers standing beside the Rose-Valve (|x| = 18..30, z = -70)
	for side: float in [-1.0, 1.0]:
		for k in 5:
			var px := side * (17.2 + float(k) * 2.3)
			var pz := -72.0 + float(k) * 1.4
			var ph := 46.0 - float(k) * 3.8 + rng.randf_range(-1.5, 1.5)
			_sec_cyl(sec, Vector3(px, 6.0 + ph * 0.5, pz), 0.72, 0.64, ph, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
			_sec_cyl(sec, Vector3(px, 6.0 + ph + 0.9, pz), 0.58, 0.18, 1.8, 10, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Deep dark enclosing North Cavern Wall behind the apse (z = -90..-104)
	_sec_box(sec, Vector3(0.0, 20.0, -94.0), Vector3(132.0, 104.0, 14.0), Vector3.ZERO, cavern_col, MAT_CAVERN, EM_NONE)
	for side: float in [-1.0, 1.0]:
		_sec_box(sec, Vector3(side * 58.0, 20.0, -76.0), Vector3(18.0, 96.0, 48.0), Vector3(0.0, side * -0.45, 0.0), cavern_col, MAT_CAVERN, EM_NONE)


# ---------------------------------------------------------------------------
# 4. East & West Outer Cavern Walls & Intake Bellows Roses (|x| >= 54.5)
# ---------------------------------------------------------------------------

static func _build_outer_wing_cavern(sec: Dictionary, side: float, rng: RandomNumberGenerator) -> void:
	var ivory_warm := Color(0.95, 0.91, 0.84, 0.0)
	var ivory_deep := Color(0.84, 0.80, 0.74, 0.0)
	var brass_col := Color(0.96, 0.86, 0.66, 0.0)
	var cavern_col := Color(0.75, 0.72, 0.82, 0.0)
	var teal_col := Color(0.74, 0.98, 0.92, 0.0)
	var wine_col := Color(0.95, 0.76, 0.80, 0.0)

	# Giant Circular Brass-and-Ivory Bellows Intake Rose at (±67.0, 20.0, 0.0), facing inward toward X=0!
	var rc := Vector3(side * 67.0, 20.0, 0.0)
	var rose_r := 11.2
	_sec_disc_facing_x(sec, rc + Vector3(side * 0.4, 0.0, 0.0), rose_r, 20, teal_col, MAT_CONDUIT, EM_ROSE_IRIS, -side)
	_sec_torus_x(sec, rc, rose_r + 1.15, 1.1, 24, 10, ivory_warm, MAT_IVORY, EM_NONE)
	_sec_torus_x(sec, rc - Vector3(side * 0.6, 0.0, 0.0), rose_r + 0.1, 0.58, 24, 8, brass_col, MAT_BRASS, EM_NONE)
	for k in 10:
		var ang := TAU * float(k) / 10.0
		var p_in := rc + Vector3(-side * 0.7, sin(ang) * 1.8, cos(ang) * 1.8)
		var p_out := rc + Vector3(-side * 0.6, sin(ang) * (rose_r + 0.4), cos(ang) * (rose_r + 0.4))
		_sec_tube_segment(sec, p_in, p_out, 0.24, 0.30, 6, brass_col, MAT_BRASS, EM_NONE)

	# Curved arc of 7 monumental ivory cavern-rib buttresses flanking the wing horizon (|x| = 57..74, z = -34..+34)
	for i in 7:
		var u := float(i) / 6.0
		var bz := lerpf(-34.0, 34.0, u)
		var bx := side * (62.0 + (1.0 - absf(u - 0.5) * 2.0) * 10.5)
		var bh := 64.0 + rng.randf_range(-4.0, 8.0)
		_sec_fluted_pillar(sec, Vector3(bx, -22.0 + bh * 0.5, bz), 2.35, 1.55, bh, 8, ivory_deep, MAT_IVORY, EM_NONE)
		for cy: float in [2.0, 14.0, 28.0, 42.0]:
			_sec_cyl(sec, Vector3(bx, cy, bz), 2.48, 2.48, 0.82, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
		if i > 0:
			var pz := lerpf(-34.0, 34.0, float(i - 1) / 6.0)
			var px := side * (62.0 + (1.0 - absf(float(i - 1) / 6.0 - 0.5) * 2.0) * 10.5)
			_sec_catenary(sec, Vector3(px, 26.0, pz), Vector3(bx, 26.0, bz), 4.2, 0.22, 10, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.85)
			_sec_catenary(sec, Vector3(px, 14.0, pz), Vector3(bx, 14.0, bz), 3.0, 0.18, 10, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.80)

	# Deep basalt outer cavern wall (|x| = 82)
	_sec_box(sec, Vector3(side * 82.0, 18.0, 0.0), Vector3(14.0, 98.0, 128.0), Vector3.ZERO, cavern_col, MAT_CAVERN, EM_NONE)


# ---------------------------------------------------------------------------
# 5. South Cavern Threshold & Ascending Hollow Umbilical Shaft (z >= 40.5)
# ---------------------------------------------------------------------------

static func _build_south_throat(sec: Dictionary, _rng: RandomNumberGenerator) -> void:
	var ivory_warm := Color(0.95, 0.91, 0.84, 0.0)
	var ivory_deep := Color(0.84, 0.80, 0.74, 0.0)
	var brass_col := Color(0.96, 0.86, 0.66, 0.0)
	var cavern_col := Color(0.76, 0.74, 0.82, 0.0)
	var teal_col := Color(0.74, 0.98, 0.92, 0.0)
	var wine_col := Color(0.95, 0.76, 0.80, 0.0)

	# Colossal ascending Hollow Umbilical Shaft behind the player (z = 54, rising from y = -18 to y = 72)
	var shaft_c := Vector3(0.0, 26.0, 54.0)
	_sec_fluted_pillar(sec, shaft_c, 6.2, 4.8, 92.0, 14, ivory_deep, MAT_IVORY, EM_NONE)
	for cy: float in [-4.0, 4.0, 12.0, 20.0, 29.0, 38.0, 48.0, 58.0]:
		_sec_cyl(sec, Vector3(0.0, cy, 54.0), 6.5, 6.5, 1.15, 16, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
		_sec_cyl(sec, Vector3(0.0, cy + 1.0, 54.0), 5.95, 5.95, 0.62, 16, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# Twin flanking South Entry Arch Buttresses (strictly z >= 42.5)
	for side: float in [-1.0, 1.0]:
		_sec_fluted_pillar(sec, Vector3(side * 16.5, 14.0, 43.5), 2.3, 1.7, 74.0, 10, ivory_warm, MAT_IVORY, EM_NONE)
		_sec_fluted_pillar(sec, Vector3(side * 30.0, 14.0, 49.0), 2.5, 1.8, 76.0, 10, ivory_deep, MAT_IVORY, EM_NONE)
		_sec_swept_arch(
			sec,
			Vector3(side * 16.5, 15.0, 43.5),
			Vector3(side * 8.2, 24.5, 48.5),
			Vector3(side * 4.2, 29.0, 52.5),
			0.85, 0.62, 10, 7, ivory_warm, MAT_IVORY, EM_NONE
		)
		# Draped wine-red umbilical cables linking the shaft to the flanking entry piers
		for cy: float in [10.0, 20.0, 32.0]:
			_sec_catenary(
				sec,
				Vector3(side * 5.6, cy + 4.0, 52.0),
				Vector3(side * 16.2, cy, 43.5),
				2.6, 0.22, 10, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.85
			)

	# Enclosing South Cavern Wall behind the shaft (z = 74)
	_sec_box(sec, Vector3(0.0, 18.0, 74.0), Vector3(132.0, 98.0, 14.0), Vector3.ZERO, cavern_col, MAT_CAVERN, EM_NONE)


# ---------------------------------------------------------------------------
# 6. Overhead Cathedral Rib-Vault Canopy & Organ Suspension Tendons (y >= 15.5)
# ---------------------------------------------------------------------------

static func _build_overhead_vault(sec: Dictionary, _rng: RandomNumberGenerator) -> void:
	var ivory_breath := Color(0.96, 0.92, 0.85, 0.85) # alpha = 0.85 enables subtle living rib-vault breath!
	var ivory_solid := Color(0.92, 0.88, 0.81, 0.35)
	var brass_col := Color(0.98, 0.88, 0.68, 0.0)
	var cavern_col := Color(0.72, 0.70, 0.80, 0.0)
	var teal_col := Color(0.74, 0.98, 0.92, 0.0)
	var wine_col := Color(0.95, 0.76, 0.80, 0.0)

	# A. Monumental Pointed Gothic Ivory Rib-Arches arching across the South Approach open ceiling (z = 37.5, 31.5, 25.5, 19.5)
	for bz: float in [37.5, 31.5, 25.5, 19.5]:
		var span_x := 17.8 if bz < 21.0 else 17.0
		var apex_y := 48.0 if bz < 21.0 else 36.5
		for side: float in [-1.0, 1.0]:
			_sec_swept_arch(
				sec,
				Vector3(side * span_x, 14.8, bz),
				Vector3(side * (span_x * 0.68), apex_y * 0.74, bz),
				Vector3(0.0, apex_y, bz),
				0.92, 0.62, 12, 8, ivory_breath, MAT_IVORY, EM_NONE
			)
		# Brass keystone boss at the pointed arch apex
		_sec_cyl(sec, Vector3(0.0, apex_y - 0.4, bz), 1.35, 1.10, 1.25, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)
		_sec_cyl(sec, Vector3(0.0, apex_y - 1.15, bz), 0.55, 0.25, 0.65, 8, Vector3.ZERO, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)

	# B. 4 Colossal Diagonal Groin-Vault Ivory Ribs sweeping from the 4 Crossing Pier-Clusters to the High Oculus Crown!
	var oculus_c := Vector3(0.0, 56.0, -3.5)
	var crossing_piers: Array[Vector3] = [
		Vector3(-17.8, 16.0, 19.5),
		Vector3(17.8, 16.0, 19.5),
		Vector3(-19.8, 16.0, -19.8),
		Vector3(19.8, 16.0, -19.8),
	]
	for p in crossing_piers:
		var mid_v := Vector3(p.x * 0.62, 43.0, lerpf(p.z, oculus_c.z, 0.52))
		var top_v := oculus_c + Vector3(signf(p.x) * 10.5, -1.0, signf(p.z - oculus_c.z) * 10.5)
		_sec_swept_arch(sec, p, mid_v, top_v, 1.35, 0.85, 14, 8, ivory_breath, MAT_IVORY, EM_NONE)
		# Secondary sweeping rib cradling the Great Beating Organ from below-side (strictly y >= 17.5!)
		var cradle_mid := Vector3(p.x * 0.76, 26.5, lerpf(p.z, ORGAN_CENTER.z, 0.45))
		var cradle_top := ORGAN_CENTER + Vector3(signf(p.x) * 7.8, 7.2, signf(p.z - ORGAN_CENTER.z) * 6.5)
		_sec_swept_arch(sec, p + Vector3(0.0, 3.0, 0.0), cradle_mid, cradle_top, 0.72, 0.45, 12, 7, ivory_solid, MAT_IVORY, EM_NONE)

	# C. High Overhead Rib-Vault Arches framing the North Finale ceiling (grounded on |x| = 21.8 piers!)
	for nz: float in [-28.0, -40.0, -52.0]:
		for side: float in [-1.0, 1.0]:
			_sec_swept_arch(
				sec,
				Vector3(side * 21.8, 18.0, nz),
				Vector3(side * 14.5, 39.5, nz),
				Vector3(0.0, 50.5, nz),
				1.05, 0.72, 12, 8, ivory_breath, MAT_IVORY, EM_NONE
			)
		_sec_cyl(sec, Vector3(0.0, 50.0, nz), 1.45, 1.15, 1.35, 10, Vector3.ZERO, brass_col, MAT_BRASS, EM_NONE)

	# D. Overhead East & West Wing Vault Ribs (|x| = 27.8, 37.0, 49.0, grounded on z = ±19.8 piers!)
	for side: float in [-1.0, 1.0]:
		for wx: float in [27.8, 37.0, 49.0]:
			for zs: float in [-1.0, 1.0]:
				_sec_swept_arch(
					sec,
					Vector3(side * wx, 17.5, zs * 19.8),
					Vector3(side * wx, 34.0, zs * 11.0),
					Vector3(side * wx, 42.5, 0.0),
					0.88, 0.62, 10, 7, ivory_breath, MAT_IVORY, EM_NONE
				)

	# E. High Concentric Brass Oculus Crown Rings directly over the Great Beating Organ (y = 55.5)
	_sec_torus_y(sec, oculus_c, 15.5, 1.05, 32, 10, brass_col, MAT_BRASS, EM_NONE)
	_sec_torus_y(sec, oculus_c + Vector3(0.0, 3.2, 0.0), 24.0, 1.35, 36, 10, ivory_solid, MAT_IVORY, EM_NONE)
	_sec_torus_y(sec, oculus_c - Vector3(0.0, 0.8, 0.0), 14.2, 0.36, 32, 8, teal_col, MAT_CONDUIT, EM_TEAL_VEIN)
	# 8 radial brass spokes & suspension chains descending from the Oculus Crown to the Great Organ's upper manifold!
	for k in 8:
		var ang := TAU * float(k) / 8.0
		var top_p := oculus_c + Vector3(cos(ang) * 15.2, -0.4, sin(ang) * 15.2)
		var org_p := ORGAN_CENTER + Vector3(cos(ang) * 5.2, 10.5, sin(ang) * 5.2)
		_sec_catenary(sec, top_p, org_p, 1.2, 0.24, 10, brass_col, MAT_BRASS, EM_NONE, 0.15)
		# Outer sweeping wine-red braided artery-cables from Oculus Crown outward to high vault piers
		var far_p := oculus_c + Vector3(cos(ang) * 38.0, -14.0, sin(ang) * 38.0)
		_sec_catenary(sec, top_p, far_p, 5.2, 0.26, 12, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.85)

	# F. 12 Sweeping High Wine-Red Suspension Artery-Cables anchoring the Great Organ to Crossing Piers & North Apse!
	for p in crossing_piers:
		var org_anchor := ORGAN_CENTER + Vector3(signf(p.x) * 7.4, 3.8, signf(p.z - ORGAN_CENTER.z) * 5.8)
		_sec_catenary(sec, org_anchor, p + Vector3(0.0, 14.0, 0.0), 3.6, 0.28, 14, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.90)
		_sec_catenary(sec, org_anchor + Vector3(0.0, -2.6, 0.0), p + Vector3(0.0, 6.5, 0.0), 2.8, 0.20, 12, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.85)
		# Luminous teal arterial feed-pipe curving gracefully from Crossing Pier into the Great Organ!
		_sec_swept_arch(
			sec,
			p + Vector3(0.0, 9.5, 0.0),
			Vector3(p.x * 0.56, 22.5, lerpf(p.z, ORGAN_CENTER.z, 0.50)),
			org_anchor + Vector3(0.0, -1.0, 0.0),
			0.38, 0.30, 12, 7, teal_col, MAT_CONDUIT, EM_TEAL_VEIN
		)
	# Twin long arterial wine-red suspension spans linking the Great Organ straight back to the North Apse Rose-Valve!
	for side: float in [-1.0, 1.0]:
		_sec_catenary(
			sec,
			ORGAN_CENTER + Vector3(side * 4.5, 6.5, -6.5),
			APSE_ROSE_CENTER + Vector3(side * 11.5, 5.5, 2.0),
			6.5, 0.30, 16, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.95
		)
		_sec_catenary(
			sec,
			ORGAN_CENTER + Vector3(side * 3.0, 10.0, -5.0),
			APSE_ROSE_CENTER + Vector3(side * 6.5, 11.0, 2.0),
			4.5, 0.24, 14, wine_col, MAT_CABLE, EM_WINE_PULSE, 0.90
		)

	# G. Longitudinal Spine Ridge Beam connecting South Throat -> Oculus -> North Apse far overhead (y = 54..58)
	_sec_swept_arch(sec, Vector3(0.0, 48.0, 48.0), Vector3(0.0, 58.0, 22.0), oculus_c + Vector3(0.0, 2.0, 15.0), 1.15, 0.95, 12, 8, ivory_solid, MAT_IVORY, EM_NONE)
	_sec_swept_arch(sec, oculus_c + Vector3(0.0, 2.0, -15.0), Vector3(0.0, 56.5, -42.0), Vector3(0.0, 54.0, -76.0), 1.15, 0.95, 12, 8, ivory_solid, MAT_IVORY, EM_NONE)

	# H. Enclosing High Cavern Basalt Vault Shell far overhead (y = 68..82) so looking up never hits empty sky!
	_sec_vault_dome(sec, Vector3(0.0, 68.0, -8.0), 96.0, 16.0, 18, 5, cavern_col, MAT_CAVERN, EM_NONE)


# ---------------------------------------------------------------------------
# 7. Luminous Teal Fluid Side Canals, Cloister Cisterns, Deep Abyssal Sea & Cascades
# ---------------------------------------------------------------------------

static func _build_fluid_networks(parent: Node3D, fluid_mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_horiz := Color(1.0, 1.0, 1.0, 0.0) # alpha < 0.5 -> horizontal fluid surface
	var col_fall := Color(1.0, 1.0, 1.0, 1.0)  # alpha >= 0.5 -> vertical cascading fluid fall

	# 1. SW & SE South Approach Side Canals (y = -5.5, strictly outside |x| >= 13.6, z in [17.8..44.0])
	for side: float in [-1.0, 1.0]:
		var x0 := 13.8 if side > 0.0 else -42.0
		var x1 := 42.0 if side > 0.0 else -13.8
		_st_fluid_grid(st, Vector3(x0, -5.5, 17.8), Vector3(x1, -5.5, 44.0), 10, 10, col_horiz)

	# 2. NW & NE Subterranean Cloister Cisterns (y = -6.5, |x| in [17.8..54.0], z in [-56.0..-17.8])
	for side: float in [-1.0, 1.0]:
		var x0 := 17.8 if side > 0.0 else -54.0
		var x1 := 54.0 if side > 0.0 else -17.8
		_st_fluid_grid(st, Vector3(x0, -6.5, -56.0), Vector3(x1, -6.5, -17.8), 10, 10, col_horiz)

	# 3. Deep Abyssal Cavern Sea far below ground (y = -17.5, spanning entire cavern below everything)
	_st_fluid_grid(st, Vector3(-92.0, -17.5, -92.0), Vector3(92.0, -17.5, 74.0), 22, 22, col_horiz)

	# 4. Monumental Vertical Cascading Teal Fluid Falls!
	# North Apse twin cascades flanking the Rose-Valve
	for side: float in [-1.0, 1.0]:
		_st_fluid_cascade(st, Vector3(side * 19.5, 42.0, -67.5), Vector3(side * 19.5, -18.0, -66.5), Vector3(1.0, 0.0, side * 0.25).normalized(), 4.6, col_fall)
		_st_fluid_cascade(st, Vector3(side * 33.0, 36.0, -60.5), Vector3(side * 33.0, -18.0, -59.5), Vector3(0.85, 0.0, side * 0.52).normalized(), 3.8, col_fall)
		# South Approach Side-Vista outer alcove cascades (visible when glancing right/left from z = 18..38!)
		_st_fluid_cascade(st, Vector3(side * 37.2, 26.0, 23.0), Vector3(side * 36.4, -6.0, 23.0), Vector3(0.0, 0.0, 1.0), 3.4, col_fall)
		_st_fluid_cascade(st, Vector3(side * 37.2, 24.0, 33.5), Vector3(side * 36.4, -6.0, 33.5), Vector3(0.0, 0.0, 1.0), 3.2, col_fall)
		# East & West Outer Wing-End cascades
		_st_fluid_cascade(st, Vector3(side * 61.5, 34.0, -15.5), Vector3(side * 60.5, -18.0, -15.5), Vector3(0.0, 0.0, 1.0), 3.8, col_fall)
		_st_fluid_cascade(st, Vector3(side * 61.5, 34.0, 15.5), Vector3(side * 60.5, -18.0, 15.5), Vector3(0.0, 0.0, 1.0), 3.8, col_fall)

	st.generate_normals()
	var mesh := st.commit()
	var mi := _attach_mesh(parent, "luminous_teal_fluids", mesh, fluid_mat)
	mi.custom_aabb = AABB(Vector3(-96.0, -22.0, -96.0), Vector3(192.0, 68.0, 174.0))


# ---------------------------------------------------------------------------
# 9. 26 GPU-Animated Hanging Cardiac Bells (1 MultiMeshInstance3D Draw Call!)
# ---------------------------------------------------------------------------

static func _build_cardiac_bells(parent: Node3D, bells_mat: Material) -> void:
	# Each entry: [position (pivot at top bail), scale, phase_offset, swing_amp]
	# Every single bell hangs strictly outside playable footprints below y = 12.8!
	var specs: Array[Array] = [
		# 4 Hero Crossing Cardiac Bells framing the Great Beating Organ (|x| >= 15.0, y_bottom >= 17.0)
		[Vector3(-15.2, 27.5, 4.5), 1.32, 0.08, 0.72],
		[Vector3(15.2, 27.5, 4.5), 1.32, 0.14, 0.72],
		[Vector3(-16.2, 29.0, -11.5), 1.38, 0.22, 0.68],
		[Vector3(16.2, 29.0, -11.5), 1.38, 0.28, 0.68],

		# 8 South Approach Side-Vista Processional Cardiac Bells over the glowing side canals!
		# Strictly |x| >= 19.8, z >= 20.5, hanging gracefully right at eye-to-mid height beside the approach!
		[Vector3(-21.0, 15.4, 21.0), 1.04, 0.05, 0.85],
		[Vector3(21.0, 15.4, 21.0), 1.04, 0.11, 0.85],
		[Vector3(-25.2, 18.0, 27.0), 1.16, 0.19, 0.78],
		[Vector3(25.2, 18.0, 27.0), 1.16, 0.25, 0.78],
		[Vector3(-21.0, 15.4, 33.0), 1.02, 0.34, 0.88],
		[Vector3(21.0, 15.4, 33.0), 1.02, 0.40, 0.88],
		[Vector3(-25.2, 18.0, 39.0), 1.12, 0.48, 0.80],
		[Vector3(25.2, 18.0, 39.0), 1.12, 0.54, 0.80],

		# 6 NW & NE Cloister Cardiac Bells (|x| >= 24.0, z <= -25.0)
		[Vector3(-26.5, 22.0, -27.5), 1.22, 0.16, 0.76],
		[Vector3(26.5, 22.0, -27.5), 1.22, 0.22, 0.76],
		[Vector3(-35.0, 24.5, -34.0), 1.28, 0.36, 0.72],
		[Vector3(35.0, 24.5, -34.0), 1.28, 0.42, 0.72],
		[Vector3(-27.0, 20.5, -44.5), 1.15, 0.56, 0.80],
		[Vector3(27.0, 20.5, -44.5), 1.15, 0.62, 0.80],

		# 6 North Apse Belfry Choir Bells framing the Great Rose-Valve (z <= -59.0)
		[Vector3(-12.5, 32.0, -62.5), 1.35, 0.04, 0.65],
		[Vector3(12.5, 32.0, -62.5), 1.35, 0.10, 0.65],
		[Vector3(-24.5, 35.5, -60.5), 1.42, 0.24, 0.60],
		[Vector3(24.5, 35.5, -60.5), 1.42, 0.30, 0.60],
		[Vector3(-34.0, 29.0, -58.5), 1.24, 0.44, 0.70],
		[Vector3(34.0, 29.0, -58.5), 1.24, 0.50, 0.70],

		# 2 East & West Outer Wing-End Sentinel Bells (|x| = 58.5)
		[Vector3(-58.5, 26.5, 0.0), 1.36, 0.32, 0.68],
		[Vector3(58.5, 26.5, 0.0), 1.36, 0.38, 0.68],
	]

	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []
	for idx in specs.size():
		var sp := specs[idx]
		var pos: Vector3 = sp[0]
		var sc: float = float(sp[1])
		var ph: float = float(sp[2])
		var sw: float = float(sp[3])
		var yaw := float(idx) * 0.73
		var xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3.ONE * sc), pos)
		frames.append(xf)
		colors.append(Color(1.0, 0.98, 0.95, 1.0))
		customs.append(Color(ph, sw, 1.0, fmod(float(idx) * 0.37, 1.0)))

	_spawn_multimesh(parent, "hanging_cardiac_bells", _cardiac_bell_mesh, bells_mat, frames, colors, customs, false, Vector3(3.0, 9.0, 3.0))


# ---------------------------------------------------------------------------
# 10. Volumetric Luminous Breath-Shafts & High Cavern Oculus Mist
# ---------------------------------------------------------------------------

static func _build_breath_shafts(parent: Node3D, shafts_mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_teal := Color(0.24, 0.88, 0.78, 0.15)
	var col_pearl := Color(0.72, 0.88, 0.84, 0.15)
	var col_canopy := Color(0.32, 0.86, 0.80, 0.90)

	# 1. Central Oculus Breath-Shaft bathing the Great Beating Organ from above!
	_st_shaft_cone(st, Vector3(0.0, 59.0, -3.5), Vector3(0.0, 12.0, -3.5), 10.5, 16.5, 18, col_pearl)
	_st_shaft_cone(st, Vector3(0.0, 56.0, -3.5), Vector3(0.0, 6.0, -2.5), 5.2, 9.5, 16, col_teal)

	# 2. North Apse Rose-Valve diagonal volumetric radiance shafts
	_st_shaft_cone(st, APSE_ROSE_CENTER + Vector3(0.0, 2.0, 2.0), Vector3(0.0, 6.0, -38.0), 9.5, 16.0, 16, col_teal)

	# 3. South Approach Side-Vista vertical luminous canal breath-shafts (|x| = 21..26, z = 23..35)
	for side: float in [-1.0, 1.0]:
		_st_shaft_cone(st, Vector3(side * 22.5, 38.0, 23.0), Vector3(side * 20.5, -5.0, 23.0), 3.6, 7.2, 12, col_teal)
		_st_shaft_cone(st, Vector3(side * 24.5, 36.0, 34.0), Vector3(side * 22.0, -5.0, 34.0), 3.2, 6.8, 12, col_pearl)
		# NW & NE Cloister shafts
		_st_shaft_cone(st, Vector3(side * 30.0, 44.0, -32.0), Vector3(side * 28.0, -6.0, -32.0), 4.5, 9.2, 12, col_teal)
		# East & West Outer Bellows Rose beams
		_st_shaft_cone(st, Vector3(side * 65.0, 22.0, 0.0), Vector3(side * 42.0, 8.0, 0.0), 7.5, 12.0, 14, col_teal)

	# 4. High Cavern Oculus Mist Canopy sheet at y = 63.0 (COLOR.a >= 0.50)
	var canopy_y := 63.0
	var s := 86.0
	var v0 := Vector3(-s, canopy_y, -s - 10.0)
	var v1 := Vector3(s, canopy_y, -s - 10.0)
	var v2 := Vector3(s, canopy_y, s - 10.0)
	var v3 := Vector3(-s, canopy_y, s - 10.0)
	_st_tri_uv_col(st, v0, v1, v2, Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), col_canopy)
	_st_tri_uv_col(st, v0, v2, v3, Vector2(0, 0), Vector2(1, 1), Vector2(0, 1), col_canopy)

	st.generate_normals()
	var mesh := st.commit()
	var mi := _attach_mesh(parent, "volumetric_breath_shafts", mesh, shafts_mat)
	mi.custom_aabb = AABB(Vector3(-92.0, -10.0, -98.0), Vector3(184.0, 78.0, 180.0))


# ---------------------------------------------------------------------------
# 11. 520 GPU-Animated Drifting Bioluminescent Spores, Brass Motes & Embers
# ---------------------------------------------------------------------------

static func _build_cavern_motes(parent: Node3D, motes_mat: Material, rng: RandomNumberGenerator) -> void:
	const COUNT := 520
	var frames: Array[Transform3D] = []
	var colors: Array[Color] = []
	var customs: Array[Color] = []
	frames.resize(COUNT)
	customs.resize(COUNT)

	for i in COUNT:
		frames[i] = Transform3D.IDENTITY
		customs[i] = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())

	var mm := _spawn_multimesh(parent, "bioluminescent_motes", _unit_quad, motes_mat, frames, colors, customs, false)
	mm.custom_aabb = AABB(Vector3(-110.0, -24.0, -110.0), Vector3(220.0, 110.0, 200.0))


# ---------------------------------------------------------------------------
# 12. Non-Colliding Transparent Canal Glass Balustrades
# ---------------------------------------------------------------------------

static func _build_vista_glass(parent: Node3D, glass_mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(1.0, 1.0, 1.0, 1.0)
	for side: float in [-1.0, 1.0]:
		var gx := side * 14.2
		var v0 := Vector3(gx, -3.10, 18.4)
		var v1 := Vector3(gx, -1.08, 18.4)
		var v2 := Vector3(gx, -1.08, 41.2)
		var v3 := Vector3(gx, -3.10, 41.2)
		_st_tri_uv_col(st, v0, v1, v2, Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), col)
		_st_tri_uv_col(st, v0, v2, v3, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0), col)
	st.generate_normals()
	var mi := _attach_mesh(parent, "canal_glass_balustrades", st.commit(), glass_mat)
	mi.custom_aabb = AABB(Vector3(-15.0, -4.0, 17.5), Vector3(30.0, 4.0, 25.0))


# ---------------------------------------------------------------------------
# 13. Non-Colliding Animated Floor Signal (st.lung_done / st.loom_done)
# ---------------------------------------------------------------------------

static func _build_floor_signal(parent: Node3D, signal_mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.018

	# A. Crossing Dial Dual-Lobe Signal (COLOR.a = 0.0 -> dial lobe mode)
	var c_dial := Color(1.0, 1.0, 1.0, 0.0)
	var r := 2.82
	var d0 := Vector3(-r, y, -r)
	var d1 := Vector3(r, y, -r)
	var d2 := Vector3(r, y, r)
	var d3 := Vector3(-r, y, r)
	_st_tri_uv_col(st, d0, d1, d2, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), c_dial)
	_st_tri_uv_col(st, d0, d2, d3, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), c_dial)

	# B. South Approach Twin Arterial Floor Conduits (COLOR.a = 1.0 -> conduit mode)
	var c_strip := Color(1.0, 1.0, 1.0, 1.0)
	var w := 1.95
	var s0 := Vector3(-w, y, 3.8)
	var s1 := Vector3(w, y, 3.8)
	var s2 := Vector3(w, y, 33.8)
	var s3 := Vector3(-w, y, 33.8)
	_st_tri_uv_col(st, s0, s1, s2, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), c_strip)
	_st_tri_uv_col(st, s0, s2, s3, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), c_strip)

	st.generate_normals()
	var mi := _attach_mesh(parent, "floor_wing_signal", st.commit(), signal_mat)
	mi.custom_aabb = AABB(Vector3(-3.2, -0.1, -3.2), Vector3(6.4, 0.5, 38.0))


# ---------------------------------------------------------------------------
# Cached Procedural Hero Meshes (Great Beating Organ & Hanging Cardiac Bell)
# ---------------------------------------------------------------------------

static func _ensure_cached_meshes() -> void:
	if _unit_quad == null:
		_unit_quad = QuadMesh.new()
		_unit_quad.size = Vector2(1.0, 1.0)
	if _cardiac_bell_mesh == null:
		_cardiac_bell_mesh = _build_cardiac_bell_mesh()
	if _organ_core_mesh == null:
		_organ_core_mesh = _build_organ_core_mesh()
	if _organ_pipes_mesh == null:
		_organ_pipes_mesh = _build_organ_pipes_mesh()
	if _organ_ring_outer_mesh == null:
		_organ_ring_outer_mesh = _build_organ_gimbal_ring_mesh(9.4, 0.44, 12)
	if _organ_ring_inner_mesh == null:
		_organ_ring_inner_mesh = _build_organ_gimbal_ring_mesh(8.1, 0.36, 8)
	if _organ_clapper_mesh == null:
		_organ_clapper_mesh = _build_organ_clapper_mesh()
	if _organ_piston_mesh == null:
		_organ_piston_mesh = _build_organ_piston_mesh()


static func _build_cardiac_bell_mesh() -> ArrayMesh:
	# Sculpted hanging cardiac bell hanging downward from pivot (0, 0, 0) to tip (0, -6.5, 0).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Brass suspension bail & crown collar at top (y = 0..-1.1)
	_organ_lathe(st, [
		Vector2(0.02, 0.00),
		Vector2(0.42, -0.25),
		Vector2(0.32, -0.58),
		Vector2(0.88, -0.82),
		Vector2(0.96, -1.12),
	], 12, OMAT_BRASS, 0.0, 0.05, Color(1.0, 0.94, 0.80, 0.05), false)

	# 2. Inner pulsing translucent backlit alabaster-vellum cardiac body (y = -1.1..-5.1)
	_organ_lathe(st, [
		Vector2(0.88, -1.10),
		Vector2(1.48, -1.72),
		Vector2(1.76, -2.65),
		Vector2(1.62, -3.65),
		Vector2(1.88, -4.55),
		Vector2(2.24, -5.25),
	], 16, OMAT_VELLUM, 0.65, 0.92, Color(0.95, 0.86, 0.86, 0.92), false)

	# 3. Glowing luminous teal interior bell cavity lining (wound inward so looking up reveals glowing interior!)
	_organ_lathe(st, [
		Vector2(2.12, -5.25),
		Vector2(1.62, -4.35),
		Vector2(1.18, -3.15),
		Vector2(0.55, -2.15),
		Vector2(0.04, -1.75),
	], 14, OMAT_CORE, 1.0, 0.45, Color(0.74, 0.99, 0.94, 0.45), true)

	# 4. 8 Sculpted external carved bone-ivory meridian ribs embracing the cardiac bell!
	for k in 8:
		var ang := TAU * float(k) / 8.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var pts: Array[Vector3] = [
			dir * 0.92 + Vector3(0.0, -1.05, 0.0),
			dir * 1.66 + Vector3(0.0, -1.85, 0.0),
			dir * 1.98 + Vector3(0.0, -2.85, 0.0),
			dir * 1.80 + Vector3(0.0, -3.85, 0.0),
			dir * 2.38 + Vector3(0.0, -5.28, 0.0),
		]
		var rads: Array[float] = [0.16, 0.24, 0.28, 0.24, 0.22]
		_organ_rib_chain(st, pts, rads, 6, OMAT_IVORY, 0.0, 0.82, Color(0.98, 0.94, 0.88, 0.82))

	# 5. Triple riveted burnished brass containment hoops & scalloped bell-lip
	for hoop: Array in [[1.58, -1.75, 0.14], [1.92, -3.10, 0.16], [2.30, -5.22, 0.22]]:
		_organ_torus_y(st, Vector3(0.0, float(hoop[1]), 0.0), float(hoop[0]), float(hoop[2]), 18, 7, OMAT_BRASS, 0.0, 0.45, Color(1.0, 0.92, 0.72, 0.45))

	# 6. Hanging luminous teal-and-brass bell clapper descending to y = -6.45
	_organ_lathe(st, [
		Vector2(0.10, -2.40),
		Vector2(0.10, -5.10),
		Vector2(0.56, -5.65),
		Vector2(0.46, -6.10),
		Vector2(0.04, -6.50),
	], 10, OMAT_CORE, 0.95, 0.35, Color(0.75, 0.99, 0.94, 0.35), false)

	st.generate_normals()
	return st.commit()


static func _build_organ_core_mesh() -> ArrayMesh:
	# Monumental central heart-bell of The Great Beating Organ (local y in [-7.8..+10.5], radius ~7.2m).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Inner pulsing translucent alabaster-vellum central ventricle vessel
	_organ_lathe(st, [
		Vector2(0.05, 9.8),
		Vector2(2.4, 9.0),
		Vector2(4.6, 7.2),
		Vector2(5.6, 4.4),
		Vector2(5.2, 1.2),
		Vector2(4.4, -2.4),
		Vector2(5.4, -5.0),
		Vector2(6.8, -7.4),
	], 24, OMAT_VELLUM, 0.75, 0.96, Color(0.96, 0.86, 0.86, 0.96), false)

	# 2. Glowing luminous teal spiral resonance cavity lining inside the lower bell-mouth (visible looking UP from z=5!)
	_organ_lathe(st, [
		Vector2(6.55, -7.45),
		Vector2(5.25, -5.50),
		Vector2(3.85, -3.20),
		Vector2(2.45, -1.00),
		Vector2(0.95, 1.20),
		Vector2(0.05, 2.00),
	], 22, OMAT_CORE, 1.0, 0.55, Color(0.76, 0.99, 0.95, 0.55), true)

	# 3. 4 Monumental Sculpted Ventricular Lobes protruding symmetrically at ±45°, ±135° (strictly exterior to inner bell cavity!)
	for k in 4:
		var ang := float(k) * PI * 0.5 + PI * 0.25
		var lobe_dir := Vector3(cos(ang), 0.0, sin(ang))
		var lobe_pts: Array[Vector3] = [
			lobe_dir * 2.5 + Vector3(0.0, 8.2, 0.0),
			lobe_dir * 5.2 + Vector3(0.0, 5.4, 0.0),
			lobe_dir * 6.1 + Vector3(0.0, 1.8, 0.0),
			lobe_dir * 5.5 + Vector3(0.0, -2.0, 0.0),
			lobe_dir * 6.4 + Vector3(0.0, -4.8, 0.0),
			lobe_dir * 7.2 + Vector3(0.0, -6.5, 0.0),
		]
		var lobe_rads: Array[float] = [1.05, 2.05, 2.35, 1.72, 1.05, 0.42]
		_organ_rib_chain(st, lobe_pts, lobe_rads, 10, OMAT_VELLUM, 0.72, 1.0, Color(0.98, 0.90, 0.88, 1.0))

		# Glowing luminous teal arterial cleft flute running vertically along the crease beside each lobe!
		var cleft_ang := ang + PI * 0.25
		var cdir := Vector3(cos(cleft_ang), 0.0, sin(cleft_ang))
		var cleft_pts: Array[Vector3] = [
			cdir * 2.8 + Vector3(0.0, 8.6, 0.0),
			cdir * 5.5 + Vector3(0.0, 4.6, 0.0),
			cdir * 5.4 + Vector3(0.0, 0.5, 0.0),
			cdir * 4.8 + Vector3(0.0, -3.5, 0.0),
			cdir * 6.4 + Vector3(0.0, -7.2, 0.0),
		]
		_organ_rib_chain(st, cleft_pts, [0.35, 0.52, 0.56, 0.48, 0.42], 8, OMAT_CORE, 1.0, 0.88, Color(0.76, 0.99, 0.95, 0.88))

	# 4. 12 Carved Bone-Ivory Cathedral Exoskeleton Meridian Ribs curving from top crown to scalloped bell-skirt!
	for k in 12:
		var ang := TAU * float(k) / 12.0
		var rdir := Vector3(cos(ang), 0.0, sin(ang))
		var rpts: Array[Vector3] = [
			rdir * 2.1 + Vector3(0.0, 9.6, 0.0),
			rdir * 5.4 + Vector3(0.0, 6.6, 0.0),
			rdir * 6.9 + Vector3(0.0, 2.6, 0.0),
			rdir * 6.2 + Vector3(0.0, -1.8, 0.0),
			rdir * 6.5 + Vector3(0.0, -5.2, 0.0),
			rdir * 7.6 + Vector3(0.0, -7.5, 0.0),
		]
		var rrads: Array[float] = [0.34, 0.54, 0.64, 0.56, 0.52, 0.46]
		_organ_rib_chain(st, rpts, rrads, 7, OMAT_IVORY, 0.0, 0.78, Color(0.98, 0.95, 0.88, 0.78))

	# 5. Ornate Burnished Brass Collar Rings, Upper Atrial Crown & Scalloped Bell-Mouth Lip
	_organ_torus_y(st, Vector3(0.0, 9.2, 0.0), 3.2, 0.55, 24, 10, OMAT_BRASS, 0.0, 0.25, Color(1.0, 0.92, 0.72, 0.25))
	_organ_torus_y(st, Vector3(0.0, 5.2, 0.0), 6.2, 0.46, 28, 10, OMAT_BRASS, 0.0, 0.58, Color(1.0, 0.92, 0.72, 0.58))
	_organ_torus_y(st, Vector3(0.0, -2.6, 0.0), 5.6, 0.44, 28, 10, OMAT_BRASS, 0.0, 0.55, Color(1.0, 0.92, 0.72, 0.55))
	_organ_torus_y(st, Vector3(0.0, -7.45, 0.0), 7.25, 0.68, 32, 10, OMAT_BRASS, 0.0, 0.45, Color(1.0, 0.92, 0.72, 0.45))
	# Glowing teal resonance ring inset right inside the brass bell-mouth lip (stunning from z=5 looking up!)
	_organ_torus_y(st, Vector3(0.0, -7.05, 0.0), 6.55, 0.28, 32, 8, OMAT_CORE, 1.0, 0.52, Color(0.75, 0.99, 0.94, 0.52))

	st.generate_normals()
	return st.commit()


static func _build_organ_pipes_mesh() -> ArrayMesh:
	# 16 sweeping fluted brass & ivory bronchial organ pipes fanning upward from y = +8 to y = +27 (world y = 31..50).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for k in 16:
		var ang := TAU * float(k) / 16.0
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var tall := 15.5 + sin(float(k) * 2.0) * 3.8 + (2.5 if k % 4 == 0 else 0.0)
		var r_base := 2.4 + (0.6 if k % 2 == 0 else 0.0)
		var r_flare := 6.2 + (1.8 if k % 2 == 0 else 0.0)
		var pts: Array[Vector3] = [
			dir * r_base + Vector3(0.0, 8.2, 0.0),
			dir * (r_base + 1.8) + Vector3(0.0, 8.2 + tall * 0.34, 0.0),
			dir * (r_flare * 0.88) + Vector3(0.0, 8.2 + tall * 0.72, 0.0),
			dir * r_flare + Vector3(0.0, 8.2 + tall, 0.0),
		]
		var mat_id := OMAT_BRASS if k % 2 == 0 else OMAT_IVORY
		var col := Color(1.0, 0.92, 0.72, 0.25) if k % 2 == 0 else Color(0.98, 0.94, 0.88, 0.35)
		_organ_rib_chain(st, pts, [0.42, 0.48, 0.54, 0.62], 8, mat_id, 0.0, 0.28, col)
		# Luminous teal acoustic bevel crown at the top of every pipe!
		var tip_p := pts[3]
		_organ_torus_y(st, tip_p, 0.64, 0.16, 10, 6, OMAT_CORE, 0.95, 0.25, Color(0.75, 0.99, 0.94, 0.25))

	# Upper unifying brass manifold ring clasping the bronchial pipes at y = +14.5
	_organ_torus_y(st, Vector3(0.0, 14.5, 0.0), 5.2, 0.45, 28, 8, OMAT_BRASS, 0.0, 0.18, Color(1.0, 0.92, 0.72, 0.18))

	st.generate_normals()
	return st.commit()


static func _build_organ_gimbal_ring_mesh(radius: float, tube_r: float, finials: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_organ_torus_y(st, Vector3.ZERO, radius, tube_r, 36, 10, OMAT_BRASS, 0.0, 0.0, Color(1.0, 0.92, 0.72, 0.0))
	# Secondary delicate inner luminous teal rim thread
	_organ_torus_y(st, Vector3.ZERO, radius - tube_r * 1.15, tube_r * 0.32, 36, 6, OMAT_CORE, 0.92, 0.0, Color(0.75, 0.99, 0.94, 0.0))

	# Decorative riveted brass caliper finials around the ring perimeter
	for k in finials:
		var ang := TAU * float(k) / float(finials)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var p_in := dir * (radius - tube_r * 1.3)
		var p_out := dir * (radius + tube_r * 2.4)
		_organ_rib_chain(st, [p_in, p_out], [tube_r * 0.65, tube_r * 0.28], 6, OMAT_BRASS, 0.0, 0.0, Color(1.0, 0.92, 0.72, 0.0))

	st.generate_normals()
	return st.commit()


static func _build_organ_clapper_mesh() -> ArrayMesh:
	# Hanging central brass-and-teal resonance clapper extending downward from pivot (y = 0) to y = -7.2 (world y = 13.8!).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Heavy brass suspension shaft & ornate ribbed bell-striker crown
	_organ_lathe(st, [
		Vector2(0.05, 0.0),
		Vector2(0.58, -0.45),
		Vector2(0.32, -0.95),
		Vector2(0.30, -4.35),
		Vector2(1.05, -4.90),
		Vector2(0.76, -5.25),
	], 12, OMAT_BRASS, 0.0, 0.0, Color(1.0, 0.90, 0.65, 0.0), false)

	# Faceted luminous teal resonance crystal/fluid-lens core framed by bold dark brass meridian ribs
	_organ_lathe(st, [
		Vector2(0.76, -5.20),
		Vector2(1.52, -5.75),
		Vector2(1.26, -6.48),
		Vector2(0.62, -6.96),
		Vector2(0.04, -7.25),
	], 12, OMAT_CORE, 0.85, 0.45, Color(0.65, 0.96, 0.90, 0.45), false)

	# Double brass meridian rings & 4 sculpted brass cage ribs around the clapper so it pops cleanly from below!
	_organ_torus_y(st, Vector3(0.0, -5.72, 0.0), 1.66, 0.22, 18, 7, OMAT_BRASS, 0.0, 0.15, Color(1.0, 0.90, 0.65, 0.15))
	_organ_torus_y(st, Vector3(0.0, -6.50, 0.0), 1.24, 0.16, 16, 6, OMAT_BRASS, 0.0, 0.15, Color(1.0, 0.90, 0.65, 0.15))
	for k in 4:
		var ang := float(k) * PI * 0.5
		var d := Vector3(cos(ang), 0.0, sin(ang))
		_organ_rib_chain(st, [
			d * 0.95 + Vector3(0.0, -4.95, 0.0),
			d * 1.72 + Vector3(0.0, -5.75, 0.0),
			d * 1.30 + Vector3(0.0, -6.52, 0.0),
			Vector3(0.0, -7.28, 0.0),
		], [0.16, 0.20, 0.16, 0.12], 6, OMAT_BRASS, 0.0, 0.15, Color(1.0, 0.90, 0.65, 0.15))

	st.generate_normals()
	return st.commit()


static func _build_organ_piston_mesh() -> ArrayMesh:
	# Sculpted radial ivory-and-brass breathing bellows/valve arm (oriented along local +X).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var pts: Array[Vector3] = [
		Vector3(-1.4, 0.0, 0.0),
		Vector3(-0.3, 0.35, 0.0),
		Vector3(0.9, 0.25, 0.0),
		Vector3(1.9, -0.35, 0.0),
	]
	_organ_rib_chain(st, pts, [0.58, 0.88, 0.74, 0.42], 8, OMAT_IVORY, 0.0, 0.45, Color(0.98, 0.94, 0.88, 0.45))
	_organ_rib_chain(st, [Vector3(-0.5, 0.32, 0.0), Vector3(1.1, 0.22, 0.0)], [0.96, 0.84], 8, OMAT_BRASS, 0.0, 0.2, Color(1.0, 0.92, 0.72, 0.2))
	_organ_rib_chain(st, [Vector3(1.5, -0.15, 0.0), Vector3(2.2, -0.55, 0.0)], [0.46, 0.16], 8, OMAT_CORE, 0.95, 0.4, Color(0.75, 0.99, 0.94, 0.4))

	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# Sector & Geometry Primitives (Strictly CW Outward Winding for Godot 4!)
# ---------------------------------------------------------------------------

static func _new_sector() -> Dictionary:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return {"st": st, "has_geo": false}


static func _commit_sector(parent: Node3D, sname: String, sec: Dictionary, mat: Material) -> void:
	if not bool(sec.has_geo):
		return
	var st: SurfaceTool = sec.st
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "sector_%s" % sname
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _attach_mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _is_point_forbidden(p: Vector3, pad: float = 0.0) -> bool:
	if p.y >= 12.8 - pad or p.y <= -2.2 + pad:
		return false
	var ax := absf(p.x)
	var az := absf(p.z)
	# Central Hall (x +-12, z -16..38)
	if ax <= 12.6 + pad and p.z >= -16.6 - pad and p.z <= 38.6 + pad:
		return true
	# North Finale (x +-16, z -54..-16)
	if ax <= 16.6 + pad and p.z >= -54.6 - pad and p.z <= -15.4 + pad:
		return true
	# East & West Wings (|x| 12..52, z +-16)
	if ax <= 52.8 + pad and az <= 16.6 + pad:
		return true
	return false


static func _sec_box(
	sec: Dictionary,
	center: Vector3,
	size: Vector3,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var b := Basis.from_euler(rot_euler)
	var h := size * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var v000 := center + b * Vector3(-h.x, -h.y, -h.z)
	var v100 := center + b * Vector3(h.x, -h.y, -h.z)
	var v110 := center + b * Vector3(h.x, h.y, -h.z)
	var v010 := center + b * Vector3(-h.x, h.y, -h.z)
	var v001 := center + b * Vector3(-h.x, -h.y, h.z)
	var v101 := center + b * Vector3(h.x, -h.y, h.z)
	var v111 := center + b * Vector3(h.x, h.y, h.z)
	var v011 := center + b * Vector3(-h.x, h.y, h.z)
	# Strictly CW outward winding for Godot 4 SurfaceTool!
	_st_quad_out(st, v001, v011, v111, v101, col, uv2) # +Z
	_st_quad_out(st, v100, v110, v010, v000, col, uv2) # -Z
	_st_quad_out(st, v101, v111, v110, v100, col, uv2) # +X
	_st_quad_out(st, v000, v010, v011, v001, col, uv2) # -X
	_st_quad_out(st, v011, v010, v110, v111, col, uv2) # +Y
	_st_quad_out(st, v000, v001, v101, v100, col, uv2) # -Y


static func _sec_cyl(
	sec: Dictionary,
	center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	rot_euler: Vector3,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var b := Basis.from_euler(rot_euler)
	var hh := height * 0.5
	var uv2 := Vector2(mat_type, em_mode)
	var top_c := center + b * Vector3(0.0, hh, 0.0)
	var bot_c := center + b * Vector3(0.0, -hh, 0.0)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var b0 := center + b * Vector3(cos(a0) * r_bot, -hh, sin(a0) * r_bot)
		var b1 := center + b * Vector3(cos(a1) * r_bot, -hh, sin(a1) * r_bot)
		var t0 := center + b * Vector3(cos(a0) * r_top, hh, sin(a0) * r_top)
		var t1 := center + b * Vector3(cos(a1) * r_top, hh, sin(a1) * r_top)
		_st_tri_out(st, b1, t1, t0, col, uv2)
		_st_tri_out(st, b1, t0, b0, col, uv2)
		if r_top > 0.001:
			_st_tri_out(st, top_c, t0, t1, col, uv2)
		if r_bot > 0.001:
			_st_tri_out(st, bot_c, b1, b0, col, uv2)


static func _sec_fluted_pillar(
	sec: Dictionary,
	center: Vector3,
	r_bot: float,
	r_top: float,
	height: float,
	segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	# Tapered organically waisted cathedral bone-ivory pier (3 vertical tiers with subtle architectural entasis).
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var y_bot := center.y - height * 0.5
	var rings_y: Array[float] = [0.0, 0.14, 0.52, 0.86, 1.0]
	var rings_r: Array[float] = [r_bot * 1.18, r_bot * 0.96, lerpf(r_bot, r_top, 0.45) * 0.92, r_top * 1.04, r_top * 1.12]
	var ring_pts: Array[Array] = []
	for r_i in rings_y.size():
		var ry := y_bot + rings_y[r_i] * height
		var rr := rings_r[r_i]
		var pts: Array[Vector3] = []
		for i in segs:
			var a := TAU * float(i) / float(segs)
			var flute := 1.0 + (0.09 if i % 2 == 0 else -0.06)
			pts.append(Vector3(center.x + cos(a) * rr * flute, ry, center.z + sin(a) * rr * flute))
		ring_pts.append(pts)

	for r_i in rings_y.size() - 1:
		var row0: Array = ring_pts[r_i]
		var row1: Array = ring_pts[r_i + 1]
		for i in segs:
			var ni := (i + 1) % segs
			_st_tri_out(st, row0[ni], row1[ni], row1[i], col, uv2)
			_st_tri_out(st, row0[ni], row1[i], row0[i], col, uv2)


static func _sec_swept_arch(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	r_start: float,
	r_end: float,
	steps: int,
	sides: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	var pts: Array[Vector3] = []
	var rads: Array[float] = []
	for i in steps + 1:
		var u := float(i) / float(steps)
		var inv := 1.0 - u
		pts.append(p0 * (inv * inv) + p1 * (2.0 * inv * u) + p2 * (u * u))
		rads.append(lerpf(r_start, r_end, u))
	_sec_tube_chain(sec, pts, rads, sides, col, mat_type, em_mode)


static func _sec_catenary(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	sag: float,
	radius: float,
	steps: int,
	col: Color,
	mat_type: float,
	em_mode: float,
	sway_max: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var pts: Array[Vector3] = []
	var sways: Array[float] = []
	for i in steps + 1:
		var u := float(i) / float(steps)
		var p := p0.lerp(p1, u)
		var sag_w := 4.0 * u * (1.0 - u)
		p.y -= sag * sag_w
		pts.append(p)
		sways.append(clampf(sag_w * sway_max, 0.0, 1.0))

	var sides := 6
	var rings: Array[Array] = []
	var u_ax := Vector3.ZERO
	var v_ax := Vector3.ZERO
	for i in pts.size():
		var tang := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.UP
		if i == 0:
			var ref := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
			u_ax = ref.cross(tang).normalized()
		else:
			u_ax = u_ax - tang * u_ax.dot(tang)
			if u_ax.length_squared() < 0.0001:
				var ref := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
				u_ax = ref.cross(tang)
			u_ax = u_ax.normalized()
		v_ax = tang.cross(u_ax).normalized()
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			ring.append(pts[i] + (u_ax * cos(a) + v_ax * sin(a)) * radius)
		rings.append(ring)

	for i in pts.size() - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var c0 := Color(col.r, col.g, col.b, sways[i])
		var c1 := Color(col.r, col.g, col.b, sways[i + 1])
		for s in sides:
			var ns := (s + 1) % sides
			# Outward CW winding where u.cross(v) == tang: (r0[s], r1[s], r1[ns]) & (r0[s], r1[ns], r0[ns])
			_st_tri_out_c(st, r0[s], r1[s], r1[ns], c0, c1, c1, uv2)
			_st_tri_out_c(st, r0[s], r1[ns], r0[ns], c0, c1, c0, uv2)


static func _sec_tube_segment(
	sec: Dictionary,
	p0: Vector3,
	p1: Vector3,
	r0: float,
	r1: float,
	sides: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	_sec_tube_chain(sec, [p0, p1], [r0, r1], sides, col, mat_type, em_mode)


static func _sec_tube_chain(
	sec: Dictionary,
	pts: Array[Vector3],
	rads: Array[float],
	sides: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	if pts.size() < 2:
		return
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var rings: Array[Array] = []
	var u_ax := Vector3.ZERO
	var v_ax := Vector3.ZERO
	for i in pts.size():
		var tang := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.UP
		if i == 0:
			var ref := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
			u_ax = ref.cross(tang).normalized()
		else:
			u_ax = u_ax - tang * u_ax.dot(tang)
			if u_ax.length_squared() < 0.0001:
				var ref := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
				u_ax = ref.cross(tang)
			u_ax = u_ax.normalized()
		v_ax = tang.cross(u_ax).normalized()
		var r := rads[i]
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			ring.append(pts[i] + (u_ax * cos(a) + v_ax * sin(a)) * r)
		rings.append(ring)

	for i in pts.size() - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		for s in sides:
			var ns := (s + 1) % sides
			_st_tri_out(st, r0[s], r1[s], r1[ns], col, uv2)
			_st_tri_out(st, r0[s], r1[ns], r0[ns], col, uv2)


static func _sec_torus_y(
	sec: Dictionary,
	center: Vector3,
	major_r: float,
	minor_r: float,
	maj_segs: int,
	min_segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var rings: Array[Array] = []
	for i in maj_segs:
		var a := TAU * float(i) / float(maj_segs)
		var rad_dir := Vector3(cos(a), 0.0, sin(a))
		var rc := center + rad_dir * major_r
		var ring: Array[Vector3] = []
		for j in min_segs:
			var b := TAU * float(j) / float(min_segs)
			ring.append(rc + rad_dir * (cos(b) * minor_r) + Vector3(0.0, sin(b) * minor_r, 0.0))
		rings.append(ring)
	for i in maj_segs:
		var ni := (i + 1) % maj_segs
		var r0: Array = rings[i]
		var r1: Array = rings[ni]
		for j in min_segs:
			var nj := (j + 1) % min_segs
			_st_tri_out(st, r0[j], r0[nj], r1[nj], col, uv2)
			_st_tri_out(st, r0[j], r1[nj], r1[j], col, uv2)


static func _sec_torus_z(
	sec: Dictionary,
	center: Vector3,
	major_r: float,
	minor_r: float,
	maj_segs: int,
	min_segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var rings: Array[Array] = []
	for i in maj_segs:
		var a := TAU * float(i) / float(maj_segs)
		var rad_dir := Vector3(cos(a), sin(a), 0.0)
		var rc := center + rad_dir * major_r
		var ring: Array[Vector3] = []
		for j in min_segs:
			var b := TAU * float(j) / float(min_segs)
			ring.append(rc + rad_dir * (cos(b) * minor_r) + Vector3(0.0, 0.0, sin(b) * minor_r))
		rings.append(ring)
	for i in maj_segs:
		var ni := (i + 1) % maj_segs
		var r0: Array = rings[i]
		var r1: Array = rings[ni]
		for j in min_segs:
			var nj := (j + 1) % min_segs
			_st_tri_out(st, r0[j], r1[j], r1[nj], col, uv2)
			_st_tri_out(st, r0[j], r1[nj], r0[nj], col, uv2)


static func _sec_torus_x(
	sec: Dictionary,
	center: Vector3,
	major_r: float,
	minor_r: float,
	maj_segs: int,
	min_segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var rings: Array[Array] = []
	for i in maj_segs:
		var a := TAU * float(i) / float(maj_segs)
		var rad_dir := Vector3(0.0, sin(a), cos(a))
		var rc := center + rad_dir * major_r
		var ring: Array[Vector3] = []
		for j in min_segs:
			var b := TAU * float(j) / float(min_segs)
			ring.append(rc + rad_dir * (cos(b) * minor_r) + Vector3(sin(b) * minor_r, 0.0, 0.0))
		rings.append(ring)
	for i in maj_segs:
		var ni := (i + 1) % maj_segs
		var r0: Array = rings[i]
		var r1: Array = rings[ni]
		for j in min_segs:
			var nj := (j + 1) % min_segs
			_st_tri_out(st, r0[j], r0[nj], r1[nj], col, uv2)
			_st_tri_out(st, r0[j], r1[nj], r1[j], col, uv2)


static func _sec_disc_facing_z(
	sec: Dictionary,
	center: Vector3,
	radius: float,
	segs: int,
	col: Color,
	mat_type: float,
	em_mode: float,
	dir_sign: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + Vector3(cos(a0) * radius, sin(a0) * radius, 0.0)
		var p1 := center + Vector3(cos(a1) * radius, sin(a1) * radius, 0.0)
		if dir_sign > 0.0:
			_st_tri_out(st, center, p1, p0, col, uv2)
		else:
			_st_tri_out(st, center, p0, p1, col, uv2)


static func _sec_disc_facing_x(
	sec: Dictionary,
	center: Vector3,
	radius: float,
	segs: int,
	col: Color,
	mat_type: float,
	em_mode: float,
	dir_sign: float
) -> void:
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := center + Vector3(0.0, sin(a0) * radius, cos(a0) * radius)
		var p1 := center + Vector3(0.0, sin(a1) * radius, cos(a1) * radius)
		if dir_sign > 0.0:
			_st_tri_out(st, center, p0, p1, col, uv2)
		else:
			_st_tri_out(st, center, p1, p0, col, uv2)


static func _sec_vault_dome(
	sec: Dictionary,
	center: Vector3,
	radius: float,
	rise: float,
	rad_segs: int,
	ring_segs: int,
	col: Color,
	mat_type: float,
	em_mode: float
) -> void:
	# Downward-facing vaulted ceiling dome shell enclosing the upper cavern abyss!
	sec.has_geo = true
	var st: SurfaceTool = sec.st
	var uv2 := Vector2(mat_type, em_mode)
	var rows: Array[Array] = []
	for r_i in ring_segs + 1:
		var u := float(r_i) / float(ring_segs)
		var rr := lerpf(4.0, radius, u)
		var ry := center.y + rise * cos(u * PI * 0.5)
		var row: Array[Vector3] = []
		for s in rad_segs:
			var a := TAU * float(s) / float(rad_segs)
			row.append(Vector3(center.x + cos(a) * rr, ry, center.z + sin(a) * rr))
		rows.append(row)
	for r_i in ring_segs:
		var row0: Array = rows[r_i]
		var row1: Array = rows[r_i + 1]
		for s in rad_segs:
			var ns := (s + 1) % rad_segs
			# Wound inward/downward so players looking UP see the cavern vault ceiling!
			_st_tri_out(st, row0[s], row1[s], row1[ns], col, uv2)
			_st_tri_out(st, row0[s], row1[ns], row0[ns], col, uv2)


# ---------------------------------------------------------------------------
# Organ-Specific SurfaceTool Helpers (With UV.y height & UV2 material/emissive)
# ---------------------------------------------------------------------------

static func _organ_lathe(
	st: SurfaceTool,
	profile: Array[Vector2],
	segs: int,
	mat_band: float,
	em_w: float,
	expand_w: float,
	col: Color,
	invert_winding: bool
) -> void:
	var n := profile.size()
	if n < 2:
		return
	var y_min := profile[0].y
	var y_max := profile[0].y
	for pt in profile:
		y_min = minf(y_min, pt.y)
		y_max = maxf(y_max, pt.y)
	var y_span := maxf(y_max - y_min, 0.001)

	var uv2 := Vector2(mat_band, em_w)
	var c := Color(col.r, col.g, col.b, clampf(expand_w, 0.0, 1.0))

	for r_i in n - 1:
		var r0 := profile[r_i].x
		var y0 := profile[r_i].y
		var r1 := profile[r_i + 1].x
		var y1 := profile[r_i + 1].y
		var v0 := clampf((y0 - y_min) / y_span, 0.0, 1.0)
		var v1 := clampf((y1 - y_min) / y_span, 0.0, 1.0)
		var flip_y := y1 < y0
		for i in segs:
			var u0 := float(i) / float(segs)
			var u1 := float(i + 1) / float(segs)
			var a0 := TAU * u0
			var a1 := TAU * u1
			var p00 := Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p01 := Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p10 := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var uv00 := Vector2(u0, v0)
			var uv01 := Vector2(u1, v0)
			var uv10 := Vector2(u0, v1)
			var uv11 := Vector2(u1, v1)
			var inward := invert_winding != flip_y
			if not inward:
				_st_tri_organ(st, p01, p11, p10, uv01, uv11, uv10, c, uv2)
				_st_tri_organ(st, p01, p10, p00, uv01, uv10, uv00, c, uv2)
			else:
				_st_tri_organ(st, p01, p10, p11, uv01, uv10, uv11, c, uv2)
				_st_tri_organ(st, p01, p00, p10, uv01, uv00, uv10, c, uv2)


static func _organ_rib_chain(
	st: SurfaceTool,
	pts: Array[Vector3],
	rads: Array[float],
	sides: int,
	mat_band: float,
	em_w: float,
	expand_w: float,
	col: Color
) -> void:
	if pts.size() < 2:
		return
	var uv2 := Vector2(mat_band, em_w)
	var c := Color(col.r, col.g, col.b, clampf(expand_w, 0.0, 1.0))
	var rings: Array[Array] = []
	var u_ax := Vector3.ZERO
	var v_ax := Vector3.ZERO
	for i in pts.size():
		var tang := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if tang.length_squared() < 0.0001:
			tang = Vector3.UP
		if i == 0:
			var ref := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
			u_ax = ref.cross(tang).normalized()
		else:
			u_ax = u_ax - tang * u_ax.dot(tang)
			if u_ax.length_squared() < 0.0001:
				var ref := Vector3.UP if absf(tang.dot(Vector3.UP)) < 0.92 else Vector3.RIGHT
				u_ax = ref.cross(tang)
			u_ax = u_ax.normalized()
		v_ax = tang.cross(u_ax).normalized()
		var r := rads[i]
		var ring: Array[Vector3] = []
		for s in sides:
			var a := TAU * float(s) / float(sides)
			ring.append(pts[i] + (u_ax * cos(a) + v_ax * sin(a)) * r)
		rings.append(ring)

	for i in pts.size() - 1:
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0 := 1.0 - float(i) / float(pts.size() - 1)
		var v1 := 1.0 - float(i + 1) / float(pts.size() - 1)
		for s in sides:
			var ns := (s + 1) % sides
			var u0 := float(s) / float(sides)
			var u1 := float(s + 1) / float(sides)
			_st_tri_organ(st, r0[s], r1[s], r1[ns], Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), c, uv2)
			_st_tri_organ(st, r0[s], r1[ns], r0[ns], Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0), c, uv2)


static func _organ_torus_y(
	st: SurfaceTool,
	center: Vector3,
	major_r: float,
	minor_r: float,
	maj_segs: int,
	min_segs: int,
	mat_band: float,
	em_w: float,
	expand_w: float,
	col: Color
) -> void:
	var uv2 := Vector2(mat_band, em_w)
	var c := Color(col.r, col.g, col.b, clampf(expand_w, 0.0, 1.0))
	var rings: Array[Array] = []
	for i in maj_segs:
		var a := TAU * float(i) / float(maj_segs)
		var rad_dir := Vector3(cos(a), 0.0, sin(a))
		var rc := center + rad_dir * major_r
		var ring: Array[Vector3] = []
		for j in min_segs:
			var b := TAU * float(j) / float(min_segs)
			ring.append(rc + rad_dir * (cos(b) * minor_r) + Vector3(0.0, sin(b) * minor_r, 0.0))
		rings.append(ring)
	for i in maj_segs:
		var ni := (i + 1) % maj_segs
		var r0: Array = rings[i]
		var r1: Array = rings[ni]
		for j in min_segs:
			var nj := (j + 1) % min_segs
			_st_tri_organ(st, r0[j], r0[nj], r1[nj], Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), c, uv2)
			_st_tri_organ(st, r0[j], r1[nj], r1[j], Vector2(0.5, 0.5), Vector2(0.5, 0.5), Vector2(0.5, 0.5), c, uv2)


static func _st_fluid_grid(st: SurfaceTool, p_min: Vector3, p_max: Vector3, nx: int, nz: int, col: Color) -> void:
	var y := p_min.y
	for ix in nx:
		var u0 := float(ix) / float(nx)
		var u1 := float(ix + 1) / float(nx)
		var x0 := lerpf(p_min.x, p_max.x, u0)
		var x1 := lerpf(p_min.x, p_max.x, u1)
		for iz in nz:
			var v0 := float(iz) / float(nz)
			var v1 := float(iz + 1) / float(nz)
			var z0 := lerpf(p_min.z, p_max.z, v0)
			var z1 := lerpf(p_min.z, p_max.z, v1)
			var a := Vector3(x0, y, z0)
			var b := Vector3(x1, y, z0)
			var c := Vector3(x1, y, z1)
			var d := Vector3(x0, y, z1)
			_st_tri_uv_col(st, a, b, c, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), col)
			_st_tri_uv_col(st, a, c, d, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), col)


static func _st_fluid_cascade(
	st: SurfaceTool,
	top_c: Vector3,
	bot_c: Vector3,
	width_dir: Vector3,
	width: float,
	col: Color
) -> void:
	var hw := width * 0.5
	var t0 := top_c - width_dir * hw
	var t1 := top_c + width_dir * hw
	var b0 := bot_c - width_dir * hw
	var b1 := bot_c + width_dir * hw
	_st_tri_uv_col(st, t0, t1, b1, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), col)
	_st_tri_uv_col(st, t0, b1, b0, Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), col)


static func _st_shaft_cone(
	st: SurfaceTool,
	top_pos: Vector3,
	bot_pos: Vector3,
	r_top: float,
	r_bot: float,
	segs: int,
	col: Color
) -> void:
	var axis := bot_pos - top_pos
	if axis.length_squared() < 0.01:
		return
	var dir := axis.normalized()
	var ref_v := Vector3.RIGHT if absf(dir.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u_ax := dir.cross(ref_v).normalized()
	var v_ax := dir.cross(u_ax).normalized()

	for i in segs:
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := TAU * u0
		var a1 := TAU * u1
		var d0 := u_ax * cos(a0) + v_ax * sin(a0)
		var d1 := u_ax * cos(a1) + v_ax * sin(a1)
		var t0 := top_pos + d0 * r_top
		var t1 := top_pos + d1 * r_top
		var b0 := bot_pos + d0 * r_bot
		var b1 := bot_pos + d1 * r_bot
		_st_tri_uv_col(st, t0, b0, b1, Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), col)
		_st_tri_uv_col(st, t0, b1, t1, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u1, 0.0), col)


static func _st_quad_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, uv2: Vector2) -> void:
	_st_tri_out(st, a, b, c, col, uv2)
	_st_tri_out(st, a, c, d, col, uv2)


static func _st_tri_out(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color, uv2: Vector2) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_color(col)
		st.set_uv2(uv2)
		st.add_vertex(p)


static func _st_tri_out_c(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, uv2: Vector2) -> void:
	st.set_color(ca)
	st.set_uv2(uv2)
	st.add_vertex(a)
	st.set_color(cb)
	st.set_uv2(uv2)
	st.add_vertex(b)
	st.set_color(cc)
	st.set_uv2(uv2)
	st.add_vertex(c)


static func _st_tri_organ(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	col: Color,
	uv2: Vector2
) -> void:
	st.set_color(col)
	st.set_uv(uva)
	st.set_uv2(uv2)
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(uvb)
	st.set_uv2(uv2)
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(uvc)
	st.set_uv2(uv2)
	st.add_vertex(c)


static func _st_tri_uv_col(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	uva: Vector2,
	uvb: Vector2,
	uvc: Vector2,
	col: Color
) -> void:
	st.set_color(col)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_color(col)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_color(col)
	st.set_uv(uvc)
	st.add_vertex(c)


static func _spawn_multimesh(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	frames: Array[Transform3D],
	colors: Array[Color],
	customs: Array[Color],
	cast_shadows: bool,
	aabb_pad: Vector3 = Vector3(0.4, 0.4, 0.4)
) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = colors.size() == frames.size() and not colors.is_empty()
	batch.use_custom_data = customs.size() == frames.size() and not customs.is_empty()
	batch.mesh = mesh
	batch.instance_count = frames.size()
	var laabb := mesh.get_aabb()
	var corners: Array[Vector3] = [
		laabb.position,
		laabb.position + Vector3(laabb.size.x, 0.0, 0.0),
		laabb.position + Vector3(0.0, laabb.size.y, 0.0),
		laabb.position + Vector3(0.0, 0.0, laabb.size.z),
		laabb.position + Vector3(laabb.size.x, laabb.size.y, 0.0),
		laabb.position + Vector3(laabb.size.x, 0.0, laabb.size.z),
		laabb.position + Vector3(0.0, laabb.size.y, laabb.size.z),
		laabb.position + laabb.size,
	]
	var bounds := AABB()
	var has_bounds := false
	for i in frames.size():
		var xf := frames[i]
		batch.set_instance_transform(i, xf)
		if batch.use_colors:
			batch.set_instance_color(i, colors[i])
		if batch.use_custom_data:
			batch.set_instance_custom_data(i, customs[i])
		for c in corners:
			var wp := xf * c
			if not has_bounds:
				bounds = AABB(wp, Vector3.ZERO)
				has_bounds = true
			else:
				bounds = bounds.expand(wp)
	var visual := MultiMeshInstance3D.new()
	visual.name = node_name
	visual.material_override = mat
	visual.multimesh = batch
	if has_bounds:
		bounds.position -= aabb_pad
		bounds.size += aabb_pad * 2.0
		visual.custom_aabb = bounds
	if not cast_shadows:
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.00001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _resolve_runtime(game) -> Dictionary:
	if game != null:
		if game is Node3D and is_instance_valid(game) and game.has_meta(META):
			return game.get_meta(META)
		if game is Object:
			var lr = game.get("level_root")
			if lr is Node3D and is_instance_valid(lr) and lr.has_meta(META):
				return lr.get_meta(META)
	return {}
