class_name TableView
extends Node3D
## The machine is drawn in the simulation's own table units. Static hardware is
## combined by material at assembly time so hundreds of fittings share draws.
## Rails, walls and rubbers follow the same spline samples as the ball contacts.
## Lamps fade like filaments and spill colored light onto everything nearby.

const Layout := preload("res://scripts/table_layout.gd")
const Kit := preload("res://scripts/mesh_kit.gd")
const Field := preload("res://scripts/lamp_field.gd")
const Sim := preload("res://scripts/table_sim.gd")
const FIELD_ART := preload("res://art/playfield.webp")
const BUMPER_ART := preload("res://art/bumper_badge.webp")
const APRON_CARDS: Array[Texture2D] = [preload("res://art/apron_card_left.webp"), preload("res://art/apron_card_right.webp")]
const CONTACT := preload("res://art/contact_shadow.png")
const ROOM := preload("res://art/cabinet_environment.exr")
const HARDWARE := preload("res://art/shaders/hardware.gdshader")
const PLAYFIELD := preload("res://art/shaders/playfield.gdshader")
const INSERT := preload("res://art/shaders/insert.gdshader")
const LENS := preload("res://art/shaders/lens.gdshader")
const BALL := preload("res://art/shaders/steel_ball.gdshader")
const CLEAR := preload("res://art/shaders/plastic_clear.gdshader")
const GLASS := preload("res://art/shaders/cabinet_glass.gdshader")
const TRAIL_SEGMENTS := 16
const TRAIL_REACH := 111.0
const CAMERA_DISTANCE := 2140.0
const GI_COLOR := Color(1.0, 0.74, 0.46)
const NO_SHADOW := ["field", "decal", "print", "brass_print", "card", "card_print_0", "card_print_1"]

var _camera := Camera3D.new()
var _field := Field.new()
var _materials := {}
var _surfaces := {}
var _mesh_cache := {}
var _plane := PlaneMesh.new()
var _box := BoxMesh.new()
var _built := false
var _bats: Array[Node3D] = []
var _pop_rings: Array[Node3D] = []
var _sling_bands: Array[Dictionary] = []
var _target_heads: Array[Node3D] = []
var _switch_wires: Array[Node3D] = []
var _ball_models: Array[Dictionary] = []
var _buffer_ball := MeshInstance3D.new()
var _buffer_spring := Node3D.new()
var _buffer_spec := Layout.buffer()
var _spinner := Node3D.new()
var _plunger := Node3D.new()
var _plunger_spring := Node3D.new()
var _lamps := {}
var _key_light := DirectionalLight3D.new()
var _trail := MultiMesh.new()
var _ball_mesh := SphereMesh.new()
var _previous_size := Vector2.ZERO
var _safe_insets := Vector2.ZERO
var _camera_center := Vector3(280,0,500)
var _camera_back := Vector3(0,cos(deg_to_rad(38)),sin(deg_to_rad(38)))
var _camera_up := Vector3(0,sin(deg_to_rad(38)),-cos(deg_to_rad(38)))
var _base_focal := 1.0
var _base_up := 0.0
var _tracking_offset := Vector2.ZERO
var _tracking_zoom := 1.0
var _screen_top := 0.0
var _screen_bottom := 0.0


func setup() -> void:
	if _built:
		return
	_built = true
	_plane.size = Vector2.ONE
	_ball_mesh.radius = Layout.BALL_RADIUS * 1.03
	_ball_mesh.height = Layout.BALL_RADIUS * 2.06
	_ball_mesh.radial_segments = 40
	_ball_mesh.rings = 20
	add_child(_field)
	_field.setup()
	_make_materials()
	_make_environment()
	_cabinet()
	_apron()
	_guides()
	_slingshots()
	_bumpers()
	_targets_and_inserts()
	_crossing_switches()
	_buffer_stop()
	_ramp_and_return()
	_spinner_and_shooter()
	_signal_gantry()
	_flashers()
	_general_illumination()
	_flush(self)
	_bats.append(_make_bat())
	_bats.append(_make_bat())
	_make_trails()
	_glass()
	_frame_camera()


# --- Materials -----------------------------------------------------------------

func _make_materials() -> void:
	_hardware("midnight", "12343a", 0.0, 0.3, {"specular": 0.55})
	_hardware("lacquer", "0d1f24", 0.0, 0.22, {"specular": 0.6})
	_hardware("wood", "2a1512", 0.0, 0.42)
	_hardware("black", "15191c", 0.0, 0.42)
	_hardware("rubber", "b0301f", 0.0, 0.66, {"specular": 0.28})
	_hardware("brass", "d9a85e", 1.0, 0.24, {"brushed": 0.35, "floor_mirror": 0.45})
	_hardware("steel", "d3dadd", 0.82, 0.36, {"brushed": 0.35, "floor_mirror": 0.55, "specular": 0.6})
	_hardware("wire", "e9eef0", 0.9, 0.2, {"floor_mirror": 0.6})
	_hardware("cabinet", "10262b", 0.0, 0.55, {"specular": 0.3})
	_hardware("chrome", "f2f4f6", 1.0, 0.08, {"floor_mirror": 0.95})
	_hardware("rail", "b9c1c4", 1.0, 0.27, {"floor_mirror": 0.5})
	_hardware("metal_dark", "4d5c61", 0.85, 0.34, {"brushed": 0.4, "floor_mirror": 0.2})
	_hardware("cream", "f3dfbc", 0.0, 0.28, {"specular": 0.55})
	_hardware("enamel", "1f7f79", 0.0, 0.2, {"specular": 0.6, "edge_glow": 0.55})
	_hardware("red", "b8382a", 0.0, 0.22, {"specular": 0.6})
	_hardware("apron", "102a30", 0.35, 0.3, {"brushed": 0.2, "floor_mirror": 0.12})
	_hardware("card", "8f7a58", 0.0, 0.55, {"specular": 0.3, "contact": 0.0, "lamp_gain": 0.25})
	for side in 2:
		_hardware("card_print_%d" % side, "d6cfc2", 0.0, 0.5, {"specular": 0.25, "contact": 0.0, "lamp_gain": 0.3, "use_map": true, "albedo_map": APRON_CARDS[side]})
	_hardware("decal", "0b0f11", 0.0, 0.5, {"contact": 0.0})
	_hardware("print", "d9a85e", 0.3, 0.38, {"contact": 0.0})
	_hardware("brass_print", "c99a52", 0.6, 0.32, {"contact": 0.0})
	for side in 2:
		var band := _hardware("sling_rubber_%d" % side, "b0301f", 0.0, 0.66, {"specular": 0.28})
		band.set_shader_parameter("kick", Vector3.ZERO)
	var field := ShaderMaterial.new()
	field.shader = PLAYFIELD
	field.set_shader_parameter("print", FIELD_ART)
	_bind_fields(field)
	_materials["field"] = field
	var steel_ball := ShaderMaterial.new()
	steel_ball.shader = BALL
	_bind_fields(steel_ball)
	_materials["ball"] = steel_ball
	var ramp := ShaderMaterial.new()
	ramp.shader = CLEAR
	ramp.render_priority = 1
	_bind_fields(ramp)
	_materials["ramp_plastic"] = ramp
	var shadow := StandardMaterial3D.new()
	shadow.albedo_texture = CONTACT
	shadow.albedo_color = Color(1, 1, 1, 0.92)
	shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_materials["shadow"] = shadow
	var tracer := StandardMaterial3D.new()
	tracer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	tracer.vertex_color_use_as_albedo = true
	tracer.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["tracer"] = tracer


func _hardware(key: String, color: String, metal: float, rough: float, extra := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HARDWARE
	material.set_shader_parameter("albedo", Color(color))
	material.set_shader_parameter("metallic", metal)
	material.set_shader_parameter("roughness", rough)
	for key_name in extra:
		material.set_shader_parameter(key_name, extra[key_name])
	_bind_fields(material)
	_materials[key] = material
	return material


func _bind_fields(material: ShaderMaterial) -> void:
	material.set_shader_parameter("lamp_field", _field.light_texture())
	material.set_shader_parameter("shade_field", _field.shade_texture())
	material.set_shader_parameter("art", FIELD_ART)


func _insert_material(color: String, energy := 3.2, idle := 0.07) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = INSERT
	material.set_shader_parameter("color", Color(color))
	material.set_shader_parameter("energy", energy)
	material.set_shader_parameter("idle", idle)
	return material


func _lens_material(color: String, energy := 3.0, idle := 0.05, decal: Texture2D = null) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = LENS
	material.set_shader_parameter("color", Color(color))
	material.set_shader_parameter("energy", energy)
	material.set_shader_parameter("idle", idle)
	if decal != null:
		material.set_shader_parameter("decal", decal)
		material.set_shader_parameter("use_decal", 1.0)
	return material


func _make_environment() -> void:
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = ROOM
	panorama.energy_multiplier = 1.7
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	sky.sky_material = panorama
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	# Compatibility glow lifts dark blue-greens hard; this lands near 10191b.
	env.background_color = Color(0.036, 0.042, 0.043)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aebfc4")
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.6
	env.glow_hdr_scale = 1.4
	for level in 7:
		env.set_glow_level(level, [0.0, 0.4, 0.7, 0.45, 0.2, 0.0, 0.0][level])
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var surround := WorldEnvironment.new()
	surround.environment = env
	add_child(surround)
	# The backbox strip light washes the field from the far end, so post and
	# rail shadows fall toward the player. A faint cool fill comes off the room.
	_key_light.light_color = Color("fff0dc")
	_key_light.light_energy = 1.18
	# The strip is a broad source; a full-strength point highlight glares the apron.
	_key_light.light_specular = 0.4
	_key_light.shadow_enabled = true
	_key_light.shadow_blur = 1.6
	_key_light.shadow_bias = 0.04
	_key_light.shadow_normal_bias = 1.2
	_key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_key_light.directional_shadow_max_distance = 3200.0
	_key_light.transform = Transform3D(Basis.looking_at(Vector3(0.2, -0.86, 0.47), Vector3.UP), Vector3.ZERO)
	add_child(_key_light)
	var fill := DirectionalLight3D.new()
	fill.light_color = Color("b8d3dd")
	fill.light_energy = 0.26
	fill.light_specular = 0.4
	fill.transform = Transform3D(Basis.looking_at(Vector3(-0.3, -0.62, -0.72), Vector3.UP), Vector3.ZERO)
	add_child(fill)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.near = 600.0
	_camera.far = 4200.0
	add_child(_camera)
	_camera.current = true


# --- Camera --------------------------------------------------------------------

func set_safe_insets(top: float, bottom: float) -> void:
	var insets := Vector2(maxf(0,top),maxf(0,bottom))
	if _safe_insets.is_equal_approx(insets):
		return
	_safe_insets = insets
	_previous_size = Vector2.ZERO
	if _built and is_inside_tree():
		_frame_camera()


func _frame_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	if size == _previous_size or size.y < 2 or size.x < 2:
		return
	_previous_size = size
	var unit := minf(size.x / 540.0, size.y / 820.0)
	# Keep the full machine on screen during attract, the plunge and the match.
	var view_top := _safe_insets.x + 127.0 * unit
	var view_bottom := maxf(view_top + 1.0, size.y - _safe_insets.y - 49.0 * unit)
	_screen_top = view_top
	_screen_bottom = view_bottom
	var distance := CAMERA_DISTANCE
	var backward := _camera_back
	var up := _camera_up
	var center := _camera_center
	# The clock crown and the bottom of the lockdown rail lie at different
	# perspective depths. Fit both in screen pixels, then center that projection.
	var crown := Vector3(275,113,-5) - center
	var apron := Vector3(280,-50,1009) - center
	var crown_depth := distance - crown.dot(backward)
	var apron_depth := distance - apron.dot(backward)
	var crown_up := crown.dot(up)
	var apron_up := apron.dot(up)
	var middle_y := size.y * 0.5
	var focal_y := (crown_depth*(middle_y-view_top) + apron_depth*(view_bottom-middle_y)) / (crown_up-apron_up)
	var near_corner := Vector3(568,15,1008) - center
	var focal_x := (size.x*.5 - 6.0*unit) * (distance-near_corner.dot(backward)) / near_corner.x
	var focal := maxf(1.0,minf(focal_x,focal_y))
	var offset_up := ((view_top+view_bottom-size.y)/focal + crown_up/crown_depth + apron_up/apron_depth) / (1.0/crown_depth+1.0/apron_depth)
	_base_up = offset_up
	_base_focal = focal
	_apply_camera()


func _apply_camera() -> void:
	var aim := _camera_center + Vector3.RIGHT * _tracking_offset.x + _camera_up * (_base_up + _tracking_offset.y)
	_camera.fov = rad_to_deg(2.0 * atan(_previous_size.y * .5 / (_base_focal * _tracking_zoom)))
	_camera.look_at_from_position(aim + _camera_back * CAMERA_DISTANCE, aim, Vector3.UP)


func _track_balls(balls: Array, live: bool, dt: float) -> void:
	if dt <= 0.0 or _previous_size.y < 2.0:
		return
	var focus := Vector2.ZERO
	var zoom := 1.0
	if live and not balls.is_empty():
		var middle := Vector2.ZERO
		for ball in balls:
			middle += Vector2(ball.pos)
		middle /= balls.size()
		var weight := 1.0 if balls.size() == 1 else .37
		focus.x = clampf((middle.x - 280.0) * .10, -18.0, 18.0) * weight
		# Lead a descending ball down the field. The camera only pans a fraction
		# of ball travel so the flippers stay stable enough to time a return.
		focus.y = lerpf(9.0, -51.0, smoothstep(100, 810, middle.y)) * weight
		zoom = 1.0 + .11 * weight
	var fade := 1.0 - exp(-minf(dt,.08) * 3.8)
	var old_offset := _tracking_offset
	var old_zoom := _tracking_zoom
	_tracking_offset = _tracking_offset.lerp(focus,fade)
	_tracking_zoom = lerpf(_tracking_zoom,zoom,fade)
	if live and not balls.is_empty():
		var f := _base_focal * _tracking_zoom
		var half := _previous_size * .5
		var lo := Vector2(-50,-100)
		var hi := Vector2(50,100)
		# Include every ball, both bat tips and a little room below the bats.
		# Bounds use perspective depth, including height on the flyover.
		for index in range(-2,balls.size()):
			var pos: Vector3
			if index < 0:
				pos = Vector3(115 if index == -2 else 401, 0, 902)
			else:
				var b: Dictionary = balls[index]
				pos = _p(b.pos,float(b.height)+Layout.BALL_RADIUS)
			var local := pos-_camera_center
			var depth := CAMERA_DISTANCE-local.dot(_camera_back)
			var margin := 14.0 * minf(_previous_size.x/540.0,_previous_size.y/820.0)
			var world_half := maxf(1.0,half.x-margin) * depth/f
			lo.x = maxf(lo.x, local.x-world_half)
			hi.x = minf(hi.x, local.x+world_half)
			var vertical := local.dot(_camera_up)-_base_up
			lo.y = maxf(lo.y,vertical+(_screen_top+margin-half.y)*depth/f)
			hi.y = minf(hi.y,vertical+(_screen_bottom-margin-half.y)*depth/f)
		_tracking_offset = _tracking_offset.clamp(lo.min(hi),hi.max(lo))
	if not old_offset.is_equal_approx(_tracking_offset) or not is_equal_approx(old_zoom,_tracking_zoom):
		_apply_camera()


func screen_to_table(pos: Vector2) -> Vector2:
	var ray := _camera.project_ray_normal(pos)
	var start := _camera.project_ray_origin(pos)
	var spot := start - ray * (start.y / ray.y)
	return Vector2(spot.x, spot.z)


# --- Assembly helpers ------------------------------------------------------------

func _p(v: Vector2, elevation: float) -> Vector3:
	return Vector3(v.x, elevation, v.y)


func _append(mesh: Mesh, material: String, tx := Transform3D.IDENTITY) -> void:
	if mesh == null or mesh.get_surface_count() == 0:
		return
	if !_surfaces.has(material):
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[material] = builder
	_surfaces[material].append_from(mesh, 0, tx)


func _flush(parent: Node3D) -> void:
	for key in _surfaces:
		var builder: SurfaceTool = _surfaces[key]
		var mesh: ArrayMesh = builder.commit()
		var model := MeshInstance3D.new()
		model.mesh = mesh
		model.material_override = _materials[key]
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if key in NO_SHADOW else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(model)
	_surfaces.clear()


# Articulated parts get their own draw surfaces. Park the unfinished static
# geometry while building a part so the entire cabinet can still batch by ink.
func _begin_part() -> Dictionary:
	var cabinet_surfaces := _surfaces
	_surfaces = {}
	return cabinet_surfaces


func _finish_part(part: Node3D, cabinet_surfaces: Dictionary) -> void:
	_flush(part)
	_surfaces = cabinet_surfaces


func _instance(mesh: Mesh, material: Material, tx := Transform3D.IDENTITY, parent: Node3D = null, shadow := false) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = material
	model.transform = tx
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(model)
	return model


func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = build.call()
	return _mesh_cache[key]


func _box_at(center: Vector3, size: Vector3, material: String) -> void:
	_append(_box, material, Transform3D(Basis.from_scale(size), center))


func _wire(points: PackedVector3Array, radius: float, material: String, sides := 8) -> void:
	_append(Kit.tube(points, radius, sides), material)


## A rounded quarter or half arc for building profiles.
func _arc(center: Vector2, radius: float, from_deg: float, to_deg: float, steps := 6) -> PackedVector2Array:
	var points := PackedVector2Array()
	for s in steps + 1:
		var a := deg_to_rad(lerpf(from_deg, to_deg, float(s) / steps))
		points.append(center + Vector2(cos(a), sin(a)) * radius)
	return points


## A drawn-steel guide band of half-width w with a rolled top edge, centered
## on the path at side shift. Thin bands read as sheet steel rather than pipe.
func _wall_profile(w: float, height: float, shift := 0.0) -> PackedVector2Array:
	var profile := PackedVector2Array([Vector2(shift + w, -1.0)])
	profile.append_array(_arc(Vector2(shift, height - w), w, 0, 180, 8))
	profile.append(Vector2(shift - w, -1.0))
	return profile


func _band(r: float, height: float) -> PackedVector2Array:
	return _wall_profile(maxf(1.2, r * 0.42), height)


## Lathed metal post with a red rubber ring at ball height and a domed nut.
func _post(at: Vector2, r: float, ring := true, height := 18.0) -> void:
	var tx := Transform3D(Basis.IDENTITY, _p(at, 0))
	_append(_cached("post_base", func() -> ArrayMesh:
		return Kit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(5.4, 0), Vector2(5.4, 0), Vector2(5.4, 0.7), Vector2(4.6, 1.5), Vector2(2.6, 1.9), Vector2(0, 1.9)]), 24)
	), "brass", tx)
	_append(_cached("post_shaft_%d" % roundi(height), func() -> ArrayMesh:
		return Kit.lathe(PackedVector2Array([Vector2(0, 1.5), Vector2(2.3, 1.5), Vector2(2.3, 1.5), Vector2(2.3, height), Vector2(2.3, height), Vector2(0, height)]), 16)
	), "steel", tx)
	if ring:
		var minor := 1.55
		var major := maxf(2.3 + minor * 0.6, r + 0.9 - minor)
		_append(_cached("post_ring_%.1f" % major, func() -> ArrayMesh:
			return Kit.torus(major, minor, 24, 10)
		), "rubber", Transform3D(Basis.from_scale(Vector3(1, 1.35, 1)), _p(at, 9.0)))
	_append(_cached("post_nut_%d" % roundi(height), func() -> ArrayMesh:
		var nut := PackedVector2Array([Vector2(0, height - 0.5), Vector2(3.3, height - 0.5), Vector2(3.3, height - 0.5)])
		nut.append_array(_arc(Vector2(0, height + 0.6), 3.3, 0, 90, 7))
		return Kit.lathe(nut, 20)
	), "chrome", tx)
	_field.add_shade(at, 11.0, 0.32)


# --- Cabinet ---------------------------------------------------------------------

func _cabinet() -> void:
	# Plywood body under the playfield.
	_box_at(Vector3(280, -28, 503), Vector3(590, 52, 1036), "wood")
	_append(_plane, "field", Transform3D(Basis.from_scale(Vector3(560, 1, 1000)), Vector3(280, 0.05, 500)))
	# A continuous lacquered rim with a rolled top, capped by drawn steel side rails.
	var outline := Kit.rounded_rect(Vector2(560, 1012), 7.0, 4)
	for i in outline.size():
		outline[i] += Vector2(280, 506)
	outline = Kit._outward(outline)
	var rim := PackedVector2Array([Vector2(17, -36), Vector2(17, 21)])
	rim.append_array(_arc(Vector2(14, 21), 3, 0, 90, 4))
	rim.append_array(_arc(Vector2(3, 21), 3, 90, 180, 4))
	rim.append(Vector2(0, -2))
	_append(Kit.sweep(Kit.lift(outline, 0), rim, true), "lacquer")
	var rail := PackedVector2Array([Vector2(16, 23.5)])
	rail.append_array(_arc(Vector2(12.5, 27), 3.5, 0, 90, 5))
	rail.append_array(_arc(Vector2(4.5, 27), 3.5, 90, 180, 5))
	rail.append(Vector2(1, 23.5))
	_append(Kit.sweep(Kit.lift(outline, 0), rail, true), "rail")
	# A brass pinstripe inlaid along the inner face of the rim.
	var stripe := Kit.offset(outline, -0.4)
	_append(Kit.tube(Kit.lift(stripe, 15.5), 0.6, 6, true), "brass")
	# Lockdown bar across the front with a rolled top.
	var lock := PackedVector2Array([Vector2(5, -52), Vector2(5, 20)])
	lock.append_array(_arc(Vector2(0, 20), 5, 0, 90, 6))
	lock.append_array(_arc(Vector2(-4, 22), 3, 90, 180, 5))
	lock.append(Vector2(-7, -52))
	_append(Kit.sweep(PackedVector3Array([Vector3(-22, 0, 1006), Vector3(582, 0, 1006)]), lock, false, true), "rail")
	for x: float in [44.0, 516.0]:
		_append(_cached("lock_cap", func() -> ArrayMesh:
			var cap := PackedVector2Array([Vector2(0, 0), Vector2(6, 0), Vector2(6, 0)])
			cap.append_array(_arc(Vector2(0, 1.5), 6, 0, 90, 6))
			return Kit.lathe(cap, 20)
		), "chrome", Transform3D(Basis.IDENTITY, Vector3(x, 24.6, 1007)))
	# The trough below the drain notch.
	_box_at(Vector3(256, -9, 994), Vector3(70, 16, 22), "black")
	for side: float in [-1.0, 1.0]:
		_shade_strip(Vector2(280 + side * 280, 0), Vector2(280 + side * 280, 1000), 26, 0.45)
	_shade_strip(Vector2(0, -2), Vector2(560, -2), 30, 0.5)


func _shade_strip(a: Vector2, b: Vector2, radius: float, strength: float) -> void:
	_field.shade_path(PackedVector2Array([a, b]), radius, strength, radius * 0.4)


func _apron() -> void:
	# Two molded apron halves meet the outlane walls, leaving the drain open.
	var halves := [
		PackedVector2Array([Vector2(-2, 957), Vector2(172, 957), Vector2(224, 982), Vector2(224, 1003), Vector2(-2, 1003)]),
		PackedVector2Array([Vector2(340, 957), Vector2(562, 957), Vector2(562, 1003), Vector2(288, 1003), Vector2(288, 982)])
	]
	for side in 2:
		var shape: PackedVector2Array = Kit.fillet(halves[side], 5.0)
		_append(Kit.slab(shape, 0.0, 15.0, 3.5, 5), "apron")
		_field.shade_path(shape, 12.0, 0.3, 4.0)
		# A parchment instruction card with brass rules, inset in each half.
		var x := 78.0 if side == 0 else 434.0
		var card := Kit.rounded_rect(Vector2(116, 24), 4.0, 4)
		for i in card.size():
			card[i] += Vector2(x, 983)
		_append(Kit.slab(Kit.offset(card, 2.2), 14.8, 15.6, 0.6, 2), "brass")
		_append(Kit.slab(card, 15.0, 15.9, 0.4, 2), "card")
		_append(Kit.decal(card, 15.95), "card_print_%d" % side)
		for j: float in [-1.0, 1.0]:
			_append(_cached("apron_screw", func() -> ArrayMesh:
				var head := PackedVector2Array([Vector2(0, 0), Vector2(2.2, 0), Vector2(2.2, 0)])
				head.append_array(_arc(Vector2(0, 0.2), 2.2, 0, 90, 5))
				return Kit.lathe(head, 14)
			), "chrome", Transform3D(Basis.IDENTITY, Vector3(x + j * 68.0, 15.0, 983)))
	# Embossed locomotive pilot vanes either side of the drain.
	for i in 6:
		var spread := 40.0 + i * 6.5
		for side: float in [-1.0, 1.0]:
			var a := Vector2(256 + side * spread, 990)
			var b := Vector2(256 + side * (spread + 4.5), 1000)
			_append(Kit.tube(PackedVector3Array([_p(a, 15.6), _p(b, 15.6)]), 1.1, 6), "brass")


func _cabinet_wall(points: PackedVector2Array, r: float) -> void:
	# The polished ball guide sits proud of a lacquered wall that faces away from play.
	var main := PackedVector2Array()
	var tail := PackedVector2Array()
	var shooter_corner := points.size()
	for i in points.size():
		if points[i].is_equal_approx(Vector2(548, 938)):
			shooter_corner = i
	for i in points.size():
		if i <= shooter_corner:
			main.append(points[i])
		if i >= shooter_corner:
			tail.append(points[i])
	# A drawn steel band on the contact face, standing in front of the painted
	# cabinet side, which rises a little higher and carries a small rounded cap.
	_append(Kit.sweep(Kit.lift(main, 0), _wall_profile(1.1, 22.0, -r + 1.1), false, true), "steel")
	var back := PackedVector2Array([Vector2(r + 13, -1), Vector2(r + 13, 27)])
	back.append_array(_arc(Vector2(r + 11, 27), 2, 0, 90, 3))
	back.append_array(_arc(Vector2(-r + 4.2, 27), 2, 90, 180, 3))
	back.append(Vector2(-r + 2.2, -1))
	_append(Kit.sweep(Kit.lift(main, 0), back, false, true), "cabinet")
	_field.shade_path(main, 16.0, 0.3, 4.0)
	if tail.size() > 1:
		_append(Kit.sweep(Kit.lift(tail, 0), _band(r, 21.0), false, true), "steel")


func _guides() -> void:
	var posts := {}
	for guide in Layout.guides():
		var style: String = guide.style
		var points: PackedVector2Array = guide.visual
		var r: float = guide.r
		match style:
			"cabinet":
				_cabinet_wall(points, r)
			"shooter_wall":
				_append(Kit.sweep(Kit.lift(points, 0), _band(r, 22.0), false, true), "steel")
				_field.shade_path(points, 13.0, 0.22, 4.0)
			"gate":
				_shooter_gate(points[0], points[1])
			"inlane", "orbit", "buffer", "ramp", "lane_guide":
				var height: float = {"inlane": 16.0, "orbit": 15.0, "buffer": 11.0, "ramp": 12.0, "lane_guide": 13.0}[style]
				_append(Kit.sweep(Kit.lift(points, 0), _band(r, height), false, true), "steel")
				_field.shade_path(points, 11.0, 0.2, 4.0)
				var ends: Array = [points[0], points[-1]]
				if style == "inlane":
					ends = [points[0]]
				elif style == "lane_guide":
					ends = [points[-1]]
				elif style == "buffer":
					ends = []
				elif style == "ramp":
					ends = [points[0]]
				for end: Vector2 in ends:
					var key := Vector2i(roundi(end.x), roundi(end.y))
					if not posts.has(key):
						posts[key] = true
						_post(end, r)


func _shooter_gate(a: Vector2, b: Vector2) -> void:
	# A one-way wire gate hangs from a rod between two small brackets.
	var across := (b - a).normalized()
	for end in [a - across * 4.0, b + across * 4.0]:
		_post(end, 2.0, false, 22.0)
	_wire(PackedVector3Array([_p(a - across * 4.0, 20.0), _p(b + across * 4.0, 20.0)]), 0.9, "steel")
	var loop := PackedVector3Array()
	for s in 13:
		var f := float(s) / 12.0
		var spot := a.lerp(b, 0.12 + 0.76 * f)
		var drop := 20.0 - 16.5 * sin(PI * f)
		loop.append(_p(spot, drop))
	_wire(loop, 0.75, "steel")


# --- Slingshots --------------------------------------------------------------------

func _slingshots() -> void:
	for side in 2:
		var triangle := Layout.sling_triangle(side)
		for corner in triangle:
			_post(corner, 2.4, false, 18.5)
		# One continuous rubber ring wraps all three posts. Its outer face lies on
		# the contact capsule, so the kick reads exactly where the ball touches.
		var band_r := 2.0
		var wrap := Kit.offset(triangle, 5.0 - band_r)
		var band := Kit.tube(Kit.lift(wrap, 9.0), band_r, 10, true)
		var face_a := triangle[0]
		var face_b := triangle[2]
		var face := face_b - face_a
		var outward := face.orthogonal().normalized()
		if outward.dot(triangle[1] - face_a) > 0.0:
			outward = -outward
		var arrays := band.surface_get_arrays(0)
		var colors := PackedColorArray()
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			var flat := Vector2(v.x, v.z) - face_a
			var t := flat.dot(face) / face.length_squared()
			var d := flat.dot(outward)
			var weight := sin(PI * clampf(t, 0.0, 1.0)) * smoothstep(-1.0, 2.0, d)
			colors.append(Color(weight, 0, 0))
		arrays[Mesh.ARRAY_COLOR] = colors
		var flexing := ArrayMesh.new()
		flexing.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material: ShaderMaterial = _materials["sling_rubber_%d" % side]
		_instance(flexing, material, Transform3D.IDENTITY, null, true)
		_sling_bands.append({"material": material, "outward": Vector3(outward.x, 0, outward.y), "travel": 0.0})
		# Screen-printed translucent plastic over the posts, glowing at its edges.
		var plastic := Kit.offset(triangle, 7.5)
		_append(Kit.slab(plastic, 18.5, 21.6, 1.5, 4), "enamel")
		_append(Kit.tube(Kit.lift(Kit.offset(triangle, 5.4), 21.7), 0.55, 6, true), "print")
		var middle := (triangle[0] + triangle[1] + triangle[2]) / 3.0
		for i in 3:
			var start := middle.lerp(triangle[0], .2 + i * .17)
			var finish := start + Vector2(5 if side == 0 else -5, 5)
			_append(Kit.tube(PackedVector3Array([_p(start, 21.75), _p(finish, 21.75)]), 0.75, 6), "cream")
		for corner in triangle:
			_append(_cached("plastic_nut", func() -> ArrayMesh:
				var nut := PackedVector2Array([Vector2(0, 0), Vector2(3.4, 0), Vector2(3.4, 0)])
				nut.append_array(_arc(Vector2(0, 0.4), 3.4, 0, 90, 6))
				return Kit.lathe(nut, 18)
			), "chrome", Transform3D(Basis.IDENTITY, _p(corner, 21.6)))
		var jewel_at := middle + Vector2(-1 if side == 0 else 1, 6)
		_append(_cached("jewel_bezel", func() -> ArrayMesh:
			return Kit.torus(3.9, 0.9, 20, 8)
		), "brass", Transform3D(Basis.IDENTITY, _p(jewel_at, 22.0)))
		var jewel := _lens_material("ffcc74", 3.6, 0.08)
		_instance(_dome(3.4, 2.4), jewel, Transform3D(Basis.IDENTITY, _p(jewel_at, 21.7)))
		_lamp_def("sling_%d" % side, [jewel], [[middle, 70.0, Color("ffc46a"), 0.8]])
		_field.shade_path(PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]]), 9.0, 0.28, 3.0)


func _dome(radius: float, height: float, segments := 24) -> ArrayMesh:
	return _cached("dome_%.1f_%.1f" % [radius, height], func() -> ArrayMesh:
		var profile := PackedVector2Array([Vector2(0, 0), Vector2(radius, 0), Vector2(radius, 0)])
		for s in range(0, 9):
			var a := PI * 0.5 * s / 8.0
			profile.append(Vector2(cos(a) * radius, sin(a) * height))
		return Kit.lathe(profile, segments)
	)


# --- Pop bumpers --------------------------------------------------------------------

func _bumpers() -> void:
	var index := 0
	for item in Layout.bumpers():
		var at: Vector2 = item.pos
		var r: float = item.r
		var tx := Transform3D(Basis.IDENTITY, _p(at, 0))
		var base := PackedVector2Array([Vector2(0, 0), Vector2(r + 3.5, 0), Vector2(r + 3.5, 0), Vector2(r + 3.5, 1.0)])
		base.append_array(_arc(Vector2(r + 2.0, 1.0), 1.5, 0, 90, 4))
		base.append(Vector2(0, 2.5))
		_append(Kit.lathe(base, 40), "black", tx)
		# Thin conical skirt that the coil rocks on a hit.
		_append(Kit.lathe(PackedVector2Array([Vector2(r - 3.0, 6.9), Vector2(r + 2.0, 2.6), Vector2(r + 2.0, 2.6), Vector2(r + 2.0, 3.4), Vector2(r + 2.0, 3.4), Vector2(r - 3.0, 7.7)]), 40), "red", tx)
		for lug in 6:
			var angle := TAU * (lug + 0.5) / 6.0
			var spot := at + Vector2(cos(angle), sin(angle)) * (r - 2.2)
			_wire(PackedVector3Array([_p(spot, 7.0), _p(spot, 21.0)]), 1.1, "steel", 6)
		# A translucent body lit from inside, under a printed cap.
		var body_material := _lens_material("fff0d6", 2.6, 0.08)
		var body := PackedVector2Array([Vector2(0, 7), Vector2(r - 3.2, 7), Vector2(r - 3.2, 7), Vector2(r - 3.2, 21), Vector2(r - 3.2, 21), Vector2(0, 21)])
		_instance(Kit.lathe(body, 40), body_material, tx, null, true)
		var cap_material := _lens_material("f6b45e", 1.5, 0.03, BUMPER_ART)
		var cap := PackedVector2Array([Vector2(0, 21.8), Vector2(r + 0.6, 21.8), Vector2(r + 0.6, 21.8), Vector2(r + 0.6, 23.4)])
		cap.append_array(_arc(Vector2(r - 2.2, 23.4), 2.8, 0, 90, 5))
		cap.append(Vector2(0, 26.2))
		_instance(Kit.lathe(cap, 48), cap_material, tx, null, true)
		var cabinet_surfaces := _begin_part()
		var ring := Node3D.new()
		ring.position = _p(at, 0)
		add_child(ring)
		_pop_rings.append(ring)
		var washer := PackedVector2Array([Vector2(r - 6.5, 18.2), Vector2(r - 0.4, 18.2), Vector2(r - 0.4, 18.2)])
		washer.append_array(_arc(Vector2(r - 1.4, 19.9), 1.0, 0, 90, 3))
		washer.append(Vector2(r - 6.5, 20.9))
		_append(Kit.lathe(washer, 40), "chrome")
		_finish_part(ring, cabinet_surfaces)
		_lamp_def("pop_%d" % index, [body_material, cap_material], [[at, r + 62.0, Color("ffb45e"), 1.0]])
		_field.add_shade(at, r + 20.0, 0.55)
		index += 1


# --- Targets, inserts and arrows ---------------------------------------------------

func _targets_and_inserts() -> void:
	for t in Layout.targets():
		var a: Vector2 = t.a
		var b: Vector2 = t.b
		var middle := (a + b) * .5
		var along := (b - a).normalized()
		var toward_ball := -along.orthogonal()
		# Local +z faces the ball, +x runs along the target.
		var basis := Basis(Vector3(along.x, 0, along.y), Vector3.UP, Vector3(toward_ball.x, 0, toward_ball.y))
		var socket_tx := Transform3D(basis, _p(middle, 0))
		_append(Kit.slab(_local_rect(Vector2(27, 9), Vector2(0, -6.5), 2.0), 0.0, 12.0, 1.6), "black", socket_tx)
		_append(Kit.slab(_local_rect(Vector2(10, 6), Vector2(0, -1.5), 1.0), 0.0, 6.0, 0.8), "metal_dark", socket_tx)
		var socket := Node3D.new()
		socket.transform = socket_tx
		add_child(socket)
		var head := Node3D.new()
		head.position = Vector3(0, 0, -1.0)
		socket.add_child(head)
		_target_heads.append(head)
		var face := _lens_material("ff7a44", 2.2, 0.06)
		_instance(Kit.slab(_local_rect(Vector2(22, 4.0), Vector2(0, 2.0), 1.4), 3.0, 18.5, 1.4), face, Transform3D.IDENTITY, head, true)
		_lamp_def("target_%d" % int(t.id), [face], [[middle - toward_ball * 2.0, 36.0, Color("ff8550"), 0.6]])
		_field.add_shade(middle - toward_ball * 4.0, 18.0, 0.4)
		var i: int = t.id
		var p := Vector2(225 + i * 31, 786 if i == 1 else 782)
		_insert(p, Kit.circle(6.6, 28), "60f0c4", "signal_%d" % i, 30.0)
	_shot_arrow(Vector2(106, 473), Vector2(-.55, -.84), "ff7a50", "signal_arrow")
	_shot_arrow(Vector2(55, 333), Vector2(-.16, -.97), "6ff0d0", "orbit_arrow")
	_shot_arrow(Vector2(343, 532), Vector2(.31, -.95), "ffe08a", "express_arrow")
	_insert(Vector2(345, 573), Kit.circle(6.8, 28), "ffb04e", "ramp_lamp", 34.0)
	_insert(Vector2(256, 832), Kit.circle(7.2, 28), "62e8c4", "save", 34.0)
	# Dual-lamp railway signal by the target bank shows the express route.
	var base := Vector2(39, 437)
	_post(base, 2.0, false, 8.0)
	_wire(PackedVector3Array([_p(base, 2), _p(base, 30)]), 2.4, "brass", 10)
	_append(Kit.slab(_local_rect(Vector2(11, 20), Vector2.ZERO, 3.0), 26.0, 33.0, 2.0), "black", Transform3D(Basis.IDENTITY, _p(base, 0)))
	var red := _lens_material("ff5a3c", 3.4, 0.08)
	var green := _lens_material("6dffbf", 3.4, 0.06)
	_instance(_dome(3.6, 2.2), red, Transform3D(Basis.IDENTITY, _p(base + Vector2(0, -5), 33.0)))
	_instance(_dome(3.6, 2.2), green, Transform3D(Basis.IDENTITY, _p(base + Vector2(0, 5), 33.0)))
	_lamp_def("post_red", [red], [[base, 32.0, Color("ff5a3c"), 0.5]])
	_lamp_def("post_green", [green], [[base, 32.0, Color("6dffbf"), 0.5]])


## A rectangle in a part's local plane (x along, y toward the ball), centered at offset.
func _local_rect(size: Vector2, offset: Vector2, radius: float) -> PackedVector2Array:
	var points := Kit.rounded_rect(size, radius, 3)
	for i in points.size():
		points[i] += offset
	return points


## A flush playfield insert over a bulb, set in a printed dark well.
func _insert(at: Vector2, outline: PackedVector2Array, color: String, lamp: String, glow_radius: float) -> ShaderMaterial:
	var well := Kit.offset(outline, 1.6)
	for i in well.size():
		well[i] += at
	_append(Kit.decal(well, 0.12), "decal")
	var shape := PackedVector2Array()
	for p in outline:
		shape.append(at + p)
	var material := _insert_material(color)
	_instance(Kit.decal(shape, 0.22), material)
	_lamp_def(lamp, [material], [[at, glow_radius, Color(color), 0.85]])
	return material


func _shot_arrow(at: Vector2, direction: Vector2, color: String, lamp: String) -> void:
	var die := PackedVector2Array([Vector2(0,-15),Vector2(11,0),Vector2(5,0),Vector2(5,11),Vector2(-5,11),Vector2(-5,0),Vector2(-11,0)])
	var angle := direction.angle() + PI * .5
	var outline := PackedVector2Array()
	for point in die:
		outline.append(point.rotated(angle) * 1.2)
	outline = Kit.fillet(outline, 1.2)
	var trim := Kit.offset(outline, 1.4)
	var lifted := PackedVector2Array()
	for p in trim:
		lifted.append(at + p)
	_append(Kit.decal(lifted, 0.1), "brass_print")
	_insert(at, outline, color, lamp, 40.0)


# --- Rollover lanes ------------------------------------------------------------------

func _crossing_switches() -> void:
	var index := 0
	for lane in Layout.rollovers():
		var at: Vector2 = lane.pos
		var x_length := Vector2(lane.a).distance_to(lane.b) * .35
		# Each pair of polished wire ends sits in real slots in the playfield.
		for sign_x: float in [-1.0, 1.0]:
			var slot := Kit.rounded_rect(Vector2(3.6, 7.0), 1.6, 3)
			for i in slot.size():
				slot[i] += at + Vector2(sign_x * x_length, 0)
			_append(Kit.decal(slot, 0.12), "decal")
		var cabinet_surfaces := _begin_part()
		var wire := Node3D.new()
		wire.position = _p(at, 0)
		add_child(wire)
		_switch_wires.append(wire)
		var shape := PackedVector3Array()
		for s in 17:
			var f := float(s) / 16.0
			var x := lerpf(-x_length, x_length, f)
			var lift := sin(PI * f)
			shape.append(Vector3(x, 0.4 + 3.9 * pow(lift, 0.45), 1.8 * pow(lift, 0.6)))
		_append(Kit.tube(shape, 1.0, 8), "chrome")
		_finish_part(wire, cabinet_surfaces)
		_insert(at + Vector2(0, -13), Kit.circle(6.4, 28), "86ffb6", "lane_%d" % index, 28.0)
		index += 1


# --- Buffer stop ---------------------------------------------------------------------

func _buffer_stop() -> void:
	var home: Vector2 = _buffer_spec.home
	var axis: Vector2 = _buffer_spec.axis
	var side := axis.orthogonal()
	var r: float = _buffer_spec.r
	var distance: float = _buffer_spec.travel
	var end: Vector2 = _buffer_spec.end
	# A dark open-backed railway buffer keeps its captive ball visually separate
	# from the silver game balls. The hood rods leave its face exposed.
	var bed := PackedVector2Array()
	for corner in [home - axis * 4 - side * 13, end + axis * (r + 10) - side * 13, end + axis * (r + 10) + side * 13, home - axis * 4 + side * 13]:
		bed.append(corner)
	_append(Kit.slab(Kit.fillet(bed, 4.0), 0.0, 2.2, 1.0, 2), "black")
	for sign_v: float in [-1.0, 1.0]:
		var shift := sign_v * side * (r + 3.5)
		_wire(PackedVector3Array([_p(home + shift, 4), _p(end + shift, 4)]), 2.1, "steel")
		var hood := PackedVector2Array([home + axis * 6 + shift, home + axis * 14 + shift, home + axis * 30 + shift, end + shift, end + axis * 6 + shift])
		var arc := PackedVector3Array()
		var smooth := Layout.smooth(hood, [], 3.0)
		for k in smooth.size():
			var f := float(k) / maxf(1.0, smooth.size() - 1.0)
			arc.append(_p(smooth[k], 3.0 + 16.0 * pow(sin(PI * f), 0.55)))
		_wire(arc, 1.5, "brass")
	var beam_tx := Transform3D(Basis(Vector3(side.x, 0, side.y), Vector3.UP, Vector3(axis.x, 0, axis.y)), _p(end + axis * (r + 5), 0))
	_append(Kit.slab(_local_rect(Vector2(30, 7), Vector2.ZERO, 2.0), 1.0, 17.0, 1.8), "red", beam_tx)
	_wire(PackedVector3Array([_p(end - side * 13 + axis * (r + 1.6), 15.0), _p(end + side * 13 + axis * (r + 1.6), 15.0)]), 0.8, "cream")
	var lens := _lens_material("ff8a52", 3.4, 0.07)
	_instance(_dome(4.2, 2.8), lens, Transform3D(Basis.IDENTITY, _p(end + axis * (r + 5), 17.0)))
	_lamp_def("buffer", [lens], [[end + axis * (r + 5), 40.0, Color("ff8a52"), 0.7]])
	_field.add_shade(home + axis * distance * 0.5, 40.0, 0.35)
	var rig := Node3D.new()
	rig.position = _p(home, r + 1)
	rig.rotation.y = atan2(axis.x, axis.y)
	add_child(rig)
	rig.add_child(_buffer_ball)
	var sphere := SphereMesh.new()
	sphere.radius = r
	sphere.height = r * 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_buffer_ball.mesh = sphere
	_buffer_ball.material_override = _hardware("buffer_ball", "d8b07a", 1.0, 0.1, {"floor_mirror": 0.8})
	rig.add_child(_buffer_spring)
	var parked := _begin_part()
	var coil := PackedVector3Array()
	for i in 97:
		var angle := i * TAU / 12.0
		coil.append(Vector3(3.6 * cos(angle), 3.6 * sin(angle), (distance + 5.0) * i / 96.0))
	_append(Kit.tube(coil, 0.85, 6), "steel")
	_finish_part(_buffer_spring, parked)
	_buffer_spring.position.z = r


# --- Ramp and wireform -----------------------------------------------------------------

func _ramp_and_return() -> void:
	var ramp := Layout.ramp_path()
	var ramp_total := _length(ramp)
	var floor_path := PackedVector3Array()
	var walked := 0.0
	for i in ramp.size():
		if i > 0:
			walked += ramp[i - 1].distance_to(ramp[i])
		floor_path.append(_p(ramp[i], Layout.RAIL_HEIGHT * walked / ramp_total))
	# An upturned lip at the top throws the ball across the gap.
	var tip := ramp[-1] + (ramp[-1] - ramp[-2]).normalized() * 7.0
	floor_path.append(_p(tip, Layout.RAIL_HEIGHT + 2.5))
	# Smoked polycarbonate channel with rolled lips. Its floor carries the ball at
	# exactly the simulated ramp height.
	var channel := PackedVector2Array([Vector2(-24.5, 14), Vector2(-24.5, -1.6), Vector2(24.5, -1.6), Vector2(24.5, 14)])
	channel.append_array(_arc(Vector2(23.3, 14), 1.2, 0, 180, 4))
	channel.append_array(PackedVector2Array([Vector2(22.1, 0.0), Vector2(-22.1, 0.0), Vector2(-22.1, 14)]))
	channel.append_array(_arc(Vector2(-23.3, 14), 1.2, 0, 180, 4))
	var ramp_mesh := Kit.sweep(floor_path, channel, false, true, PackedVector3Array(), true)
	var plastic := _instance(ramp_mesh, _materials.ramp_plastic)
	plastic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shadow_caster := _instance(ramp_mesh, _materials.black)
	shadow_caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# Brass edge trim along both rolled lips and a steel entry flap.
	for sign_v: float in [-1.0, 1.0]:
		var lip := PackedVector3Array()
		for i in floor_path.size():
			var across := _across(_flat(floor_path), i)
			lip.append(floor_path[i] + Vector3(across.x, 0, across.y) * 23.3 * sign_v + Vector3.UP * 15.4)
		_wire(lip, 0.8, "brass", 6)
	var mouth := ramp[0]
	var into := (ramp[1] - ramp[0]).normalized()
	var flap := Kit.rounded_rect(Vector2(44, 12), 2.0, 3)
	var flap_tx := Transform3D(Basis(Vector3(into.orthogonal().x, 0, into.orthogonal().y), Vector3.UP, Vector3(-into.x, 0, -into.y)), _p(mouth + into * 3.0, 0))
	_append(Kit.slab(flap, 0.0, 0.8, 0.3, 2), "steel", flap_tx)
	for f: float in [0.45, 0.72]:
		var spot := _sample(ramp, ramp_total * f)
		var h := Layout.RAIL_HEIGHT * f
		var across := _across(ramp, int(f * (ramp.size() - 1)))
		for sign_v: float in [-1.0, 1.0]:
			_ramp_leg(spot + across * 26.0 * sign_v, spot + across * 24.0 * sign_v, h - 1.6)
		_field.shade_path(PackedVector2Array([spot - across * 24.0, spot + across * 24.0]), 18.0, 0.18, 6.0)
	# The return wireform: two riding wires, two keeper wires and formed hoops.
	var rail := Layout.rail_path()
	var total := _length(rail)
	var lines := [[], [], [], []]
	var offsets := [Vector2(-6.6, 1.5), Vector2(6.6, 1.5), Vector2(-12.0, 9.0), Vector2(12.0, 9.0)]
	walked = 0.0
	var next_hoop := 0.0
	var next_leg := 40.0
	for i in rail.size():
		if i > 0:
			walked += rail[i - 1].distance_to(rail[i])
		var h := Layout.rail_elevation(walked / total)
		var across := _across(rail, i)
		for k in 4:
			lines[k].append(_p(rail[i] + across * offsets[k].x, h + offsets[k].y))
		if walked >= next_hoop:
			next_hoop = walked + 38.0
			var hoop := PackedVector3Array()
			for s in 11:
				var a := PI * float(s) / 10.0
				var local := Vector2(-cos(a) * 12.0, 9.0 - sin(a) * 10.6)
				hoop.append(_p(rail[i] + across * local.x, h + local.y))
			_wire(hoop, 0.9, "wire", 6)
		if walked >= next_leg and h > 8.0:
			next_leg = walked + 92.0
			_ramp_leg(rail[i] + across * 15.0, rail[i] + across * 11.0, h - 1.0)
	for k in 4:
		_wire(PackedVector3Array(lines[k]), 1.55, "wire", 10)


func _flat(path: PackedVector3Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in path:
		result.append(Vector2(p.x, p.z))
	return result


func _length(path: PackedVector2Array) -> float:
	var total := 0.0
	for index in range(1, path.size()):
		total += path[index - 1].distance_to(path[index])
	return total


func _sample(path: PackedVector2Array, distance: float) -> Vector2:
	var walked := 0.0
	for i in range(1, path.size()):
		var run := path[i - 1].distance_to(path[i])
		if walked + run >= distance:
			return path[i - 1].lerp(path[i], (distance - walked) / maxf(run, 0.001))
		walked += run
	return path[-1]


func _across(path: PackedVector2Array, index: int) -> Vector2:
	return (path[mini(index+1,path.size()-1)]-path[maxi(index-1,0)]).normalized().orthogonal()


func _ramp_leg(foot: Vector2, top: Vector2, height: float) -> void:
	_post(foot, 2.0, false, 2.0)
	_wire(PackedVector3Array([_p(foot, 1.5), _p(foot, height - 3.0), _p(foot.lerp(top, 0.5), height - 0.5), _p(top, height)]), 1.5, "steel")


# --- Spinner and shooter ----------------------------------------------------------------

func _spinner_and_shooter() -> void:
	var spin := Layout.spinner()
	var a: Vector2 = spin.a
	var b: Vector2 = spin.b
	for p in [a, b]:
		_post(p, 2.0, false, 23.0)
	_wire(PackedVector3Array([_p(a, 21), _p(b, 21)]), 1.1, "chrome")
	_spinner.position = _p((a + b) * .5, 21)
	add_child(_spinner)
	var cabinet_surfaces := _begin_part()
	var flag := Kit.rounded_rect(Vector2(38, 16), 2.5, 3)
	_append(Kit.slab(flag, -1.3, 1.3, 0.6, 2), "red")
	for offset: float in [-9.0, 0.0, 9.0]:
		_append(Kit.tube(PackedVector3Array([Vector3(offset - 3.5, 1.4, 5.5), Vector3(offset + 3.5, 1.4, -5.5)]), 0.7, 6), "cream")
	_append(Kit.tube(PackedVector3Array([Vector3(-19, 0, 0), Vector3(19, 0, 0)]), 1.6, 8), "chrome")
	_finish_part(_spinner, cabinet_surfaces)
	_field.shade_path(PackedVector2Array([a, b]), 10.0, 0.25, 4.0)
	var p := Layout.PLUNGER_POS
	_plunger.position = _p(p, 8)
	add_child(_plunger)
	cabinet_surfaces = _begin_part()
	var tip := PackedVector2Array([Vector2(0, 9.0), Vector2(4.2, 9.0), Vector2(5.2, 10.0), Vector2(5.2, 15.0), Vector2(5.2, 15.0), Vector2(0, 15.0)])
	_append(Kit.lathe(tip, 20), "black", Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO))
	_append(Kit.lathe(PackedVector2Array([Vector2(0, 15.0), Vector2(2.4, 15.0), Vector2(2.4, 15.0), Vector2(2.4, 72.0), Vector2(0, 72.0)]), 14), "chrome", Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO))
	var collar := PackedVector2Array([Vector2(0, 16.5), Vector2(4.6, 16.5), Vector2(4.6, 16.5), Vector2(4.6, 19.0), Vector2(4.6, 19.0), Vector2(0, 19.0)])
	_append(Kit.lathe(collar, 18), "brass", Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3.ZERO))
	_finish_part(_plunger, cabinet_surfaces)
	# Visible return spring around the launch rod, compressed by the pull.
	_plunger_spring.position = _p(p, 8)
	add_child(_plunger_spring)
	cabinet_surfaces = _begin_part()
	var coil := PackedVector3Array()
	for i in 161:
		var angle := i * TAU / 16.0
		coil.append(Vector3(cos(angle) * 5.4, sin(angle) * 5.4, 19.0 + i * 0.19))
	_append(Kit.tube(coil, 0.8, 6), "steel")
	_finish_part(_plunger_spring, cabinet_surfaces)


# --- Gantry, flashers and GI -------------------------------------------------------------

func _signal_gantry() -> void:
	# Braced steel portals stand beyond the back wall. The track signal heads
	# lean toward the glass so their route aspects read from the player's view.
	for x: float in [156.0, 393.0]:
		for z: float in [16.0, 32.0]:
			_append(Kit.slab(Kit.rounded_rect(Vector2(14, 10), 2.0, 3), 0.0, 4.0, 1.0, 2), "metal_dark", Transform3D(Basis.IDENTITY, Vector3(x, 0, z)))
			_wire(PackedVector3Array([Vector3(x, 3, z), Vector3(x, 62, 24)]), 2.3, "enamel", 10)
		_wire(PackedVector3Array([Vector3(x - 5, 4, 25), Vector3(x + 4, 60, 25)]), 1.6, "brass")
		_wire(PackedVector3Array([Vector3(x + 5, 4, 25), Vector3(x - 4, 60, 25)]), 1.6, "brass")
	for h: float in [49.0, 64.0]:
		var beam := Kit.rounded_rect(Vector2(262, 5), 2.0, 3)
		_append(Kit.slab(beam, h - 2.5, h + 2.5, 1.0, 2), "enamel", Transform3D(Basis.IDENTITY, Vector3(275, 0, 24)))
		_wire(PackedVector3Array([Vector3(147, h + 2.8, 26.5), Vector3(403, h + 2.8, 26.5)]), 1.1, "brass")
	var lattice := PackedVector3Array()
	for i in 25:
		lattice.append(Vector3(151 + i * 10, 50.5 if i % 2 == 0 else 62.5, 24))
	_wire(lattice, 1.0, "brass", 6)
	# A station clock gives the gantry a distinct high silhouette.
	var top := Vector3(275, 88, 24)
	var face_direction := Vector3(0, .86, .51).normalized()
	_wire(PackedVector3Array([Vector3(275, 61, 24), top]), 3.2, "enamel", 12)
	var clock_basis := Basis(Vector3.RIGHT, face_direction, Vector3.RIGHT.cross(face_direction)).orthonormalized()
	var case := PackedVector2Array([Vector2(0, -3.5), Vector2(19.5, -3.5), Vector2(19.5, -3.5)])
	case.append_array(_arc(Vector2(18.5, 2.0), 2.4, -60, 90, 6))
	case.append_array(PackedVector2Array([Vector2(16.8, 4.4), Vector2(16.8, 4.4), Vector2(16.8, 3.0), Vector2(16.8, 3.0), Vector2(0, 3.0)]))
	_append(Kit.lathe(case, 48), "brass", Transform3D(clock_basis, top))
	_append(Kit.lathe(PackedVector2Array([Vector2(0, 3.0), Vector2(16.9, 3.0), Vector2(16.9, 3.0), Vector2(16.9, 3.3), Vector2(0, 3.3)]), 48), "cream", Transform3D(clock_basis, top))
	var front := top + face_direction * 3.4
	var vertical := Vector3(0, .51, -.86).normalized()
	for i in 12:
		var ray := Vector3.RIGHT * sin(TAU * i / 12.0) + vertical * cos(TAU * i / 12.0)
		_wire(PackedVector3Array([front + ray * 12.5, front + ray * (15.0 if i % 3 == 0 else 14.0)]), 0.9 if i % 3 == 0 else 0.6, "black", 5)
	_wire(PackedVector3Array([front, front - Vector3.RIGHT * 6 + vertical * 4]), 1.2, "black", 6)
	_wire(PackedVector3Array([front, front + Vector3.RIGHT * 3 + vertical * 11]), 0.9, "black", 6)
	_append(_dome(1.8, 1.0), "brass", Transform3D(clock_basis, front))
	var colors := ["ff5a3c", "ffc65c", "62ffb4"]
	var toward := Vector3(0, .77, .64).normalized()
	var head_basis := Basis(Vector3.RIGHT, toward, Vector3.RIGHT.cross(toward)).orthonormalized()
	for i in 3:
		var x := 227.0 + i * 48
		var at := Vector3(x, 47, 30)
		var housing := PackedVector2Array([Vector2(0, -3.0), Vector2(12.7, -3.0), Vector2(12.7, -3.0)])
		housing.append_array(_arc(Vector2(11.7, 3.0), 1.0, 0, 90, 3))
		housing.append_array(PackedVector2Array([Vector2(10.4, 4.0), Vector2(10.4, 4.0), Vector2(10.4, 3.4), Vector2(0, 3.4)]))
		_append(Kit.lathe(housing, 32), "black", Transform3D(head_basis, at))
		_append(Kit.torus(10.6, 1.2, 32, 8), "brass", Transform3D(head_basis, at + toward * 4.0))
		# A visor shades the top half of each lens.
		var visor := PackedVector3Array()
		for s in 13:
			var a := PI * float(s) / 12.0
			visor.append(at + toward * 6.0 + Vector3.RIGHT * cos(a) * 10.5 + head_basis.z * -sin(a) * 10.5)
		_append(Kit.sweep(visor, PackedVector2Array([Vector2(0.8, -4.0), Vector2(0.8, 2.0), Vector2(-0.8, 2.0), Vector2(-0.8, -4.0)]), false, true, PackedVector3Array([toward, toward, toward, toward, toward, toward, toward, toward, toward, toward, toward, toward, toward])), "black")
		var lens := _lens_material(colors[i], 3.6, 0.08)
		_instance(_dome(8.4, 3.4, 32), lens, Transform3D(head_basis, at + toward * 3.6))
		_lamp_def("gantry_%d" % i, [lens], [[Vector2(x, 40), 60.0, Color(colors[i]), 0.6]])


func _flashers() -> void:
	# Two flasher domes on the top corners fire for loops, the flyover and multiball.
	var spots := [Vector2(32, 30), Vector2(530, 30)]
	var colors := ["ff6a3d", "ffd46a"]
	for i in 2:
		var at: Vector2 = spots[i]
		var base := PackedVector2Array([Vector2(0, 0), Vector2(11, 0), Vector2(11, 0), Vector2(11, 3), Vector2(9.5, 5), Vector2(0, 5)])
		_append(Kit.lathe(base, 28), "black", Transform3D(Basis.IDENTITY, _p(at, 0)))
		_append(Kit.torus(9.4, 1.0, 28, 8), "chrome", Transform3D(Basis.IDENTITY, _p(at, 5.2)))
		var dome := _lens_material(colors[i], 6.0, 0.06)
		dome.set_shader_parameter("clarity", 0.35)
		var shape := PackedVector2Array([Vector2(0, 0), Vector2(8.8, 0), Vector2(8.8, 0), Vector2(8.8, 4.0)])
		shape.append_array(_arc(Vector2(0, 4.0), 8.8, 0, 90, 8))
		_instance(Kit.lathe(shape, 32), dome, Transform3D(Basis.from_scale(Vector3(1, 1.25, 1)), _p(at, 5.0)))
		_lamp_def("flasher_%d" % i, [dome], [[at + Vector2(i * -40 + 20, 40), 260.0, Color(colors[i]), 1.4]])


func _general_illumination() -> void:
	# Warm GI bulbs under the plastics and along the rails. They drop out on tilt.
	var bulbs := [
		[Vector2(112, 728), 105.0, 0.55], [Vector2(399, 728), 105.0, 0.55],
		[Vector2(58, 690), 70.0, 0.4], [Vector2(454, 690), 70.0, 0.4],
		[Vector2(108, 812), 60.0, 0.32], [Vector2(404, 812), 60.0, 0.32],
		[Vector2(112, 118), 120.0, 0.34], [Vector2(282, 66), 120.0, 0.34], [Vector2(452, 104), 120.0, 0.34],
		[Vector2(40, 330), 80.0, 0.3], [Vector2(112, 556), 80.0, 0.3],
		[Vector2(528, 560), 80.0, 0.26], [Vector2(528, 280), 80.0, 0.26],
		[Vector2(351, 548), 60.0, 0.28], [Vector2(205, 392), 92.0, 0.25],
		[Vector2(256, 930), 90.0, 0.2]
	]
	var glows := []
	for bulb in bulbs:
		glows.append([bulb[0], bulb[1], GI_COLOR, bulb[2]])
	_lamp_def("gi", [], glows)


func _glass() -> void:
	var material := ShaderMaterial.new()
	material.shader = GLASS
	material.render_priority = 2
	_instance(_plane, material, Transform3D(Basis.from_scale(Vector3(600, 1, 960)), Vector3(280, 78, 524)))


# --- Moving parts ------------------------------------------------------------------------

func _bat_outline(base_r: float, tip_r: float, steps := 16) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(steps + 1):
		var a := PI/2.0+i*PI/steps
		result.append(Vector2(cos(a),sin(a))*base_r)
	for i in range(steps + 1):
		var a := -PI/2.0+i*PI/steps
		result.append(Vector2(Layout.FLIPPER_LENGTH,0)+Vector2(cos(a),sin(a))*tip_r)
	return result


func _make_bat() -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	var parked := _begin_part()
	# A molded bat body inside the rubber, a lipped top plate, and the rubber
	# ring whose outer face matches the contact radii exactly.
	var rubber_r := 2.3
	_append(Kit.slab(_bat_outline(Sim.BAT_BASE - 3.2, Sim.BAT_TIP - 3.2), 1.2, 12.0, 1.0, 2), "cream")
	_append(Kit.slab(_bat_outline(Sim.BAT_BASE - 0.7, Sim.BAT_TIP - 0.9), 10.6, 14.2, 1.7, 4), "cream")
	_append(Kit.tube(Kit.lift(_bat_outline(Sim.BAT_BASE - rubber_r, Sim.BAT_TIP - rubber_r, 20), 6.6), rubber_r, 10, true), "rubber")
	_append(Kit.tube(PackedVector3Array([Vector3(15, 14.25, 0), Vector3(68, 14.25, 0)]), 0.75, 6), "brass")
	var nut := PackedVector2Array([Vector2(0, 0), Vector2(4.4, 0), Vector2(4.4, 0), Vector2(4.4, 0.8)])
	nut.append_array(_arc(Vector2(0, 0.8), 4.4, 0, 90, 7))
	_append(Kit.lathe(nut, 24), "chrome", Transform3D(Basis.from_scale(Vector3(1, 0.7, 1)), Vector3(0, 14.0, 0)))
	_finish_part(holder, parked)
	return holder


func _make_trails() -> void:
	_trail.transform_format = MultiMesh.TRANSFORM_3D
	_trail.use_colors = true
	_trail.mesh = _plane
	_trail.instance_count = 4 * TRAIL_SEGMENTS
	_trail.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = _trail
	instance.material_override = _materials.tracer
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _new_ball() -> Dictionary:
	var shadow := MeshInstance3D.new()
	shadow.mesh = _plane
	shadow.material_override = _materials.shadow
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	var ball := MeshInstance3D.new()
	ball.mesh = _ball_mesh
	ball.material_override = _materials.ball
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(ball)
	return {"body":ball,"shadow":shadow}


# --- Lamps ----------------------------------------------------------------------------

## A lamp drives "level" on its materials and the pools of light it casts.
## glows: [[table position, radius, color, strength], ...]
func _lamp_def(name: String, materials: Array, glows: Array) -> void:
	var indices: Array[int] = []
	for glow in glows:
		indices.append(_field.add_glow(glow[0], glow[1], Color(glow[2]) * float(glow[3])))
	_lamps[name] = {"level": 0.0, "target": 0.0, "materials": materials, "glows": indices, "shown": -1.0}


func _set_lamp(name: String, level: float) -> void:
	_lamps[name].target = level


func _update_lamps(dt: float) -> void:
	for name in _lamps:
		var lamp: Dictionary = _lamps[name]
		var target: float = lamp.target
		var level: float = lamp.level
		if level != target and dt > 0.0:
			# Filaments light quickly and fade a little slower. Flashers punch harder.
			var rate := 38.0 if target > level else 12.0
			if name.begins_with("flasher"):
				rate = 70.0 if target > level else 9.0
			level = target + (level - target) * exp(-rate * dt)
			if absf(level - target) < 0.004:
				level = target
			lamp.level = level
		if absf(level - float(lamp.shown)) > 0.003 or (level == target and float(lamp.shown) != level):
			lamp.shown = level
			for material: ShaderMaterial in lamp.materials:
				material.set_shader_parameter("level", level)
			for index in lamp.glows:
				_field.set_level(index, level)
	_field.refresh()


func sync(sim, game_info: Dictionary, dt: float) -> void:
	if !_built:
		return
	_frame_camera()
	var bats: Array = sim.flipper_segments()
	for i in mini(bats.size(),_bats.size()):
		var a: Vector2 = bats[i].a
		var b: Vector2 = bats[i].b
		_bats[i].position = _p(a,0)
		_bats[i].rotation.y = -(b-a).angle()
	var balls: Array = sim.balls
	_track_balls(balls, game_info.get("state","attract") in ["live","tilt"],dt)
	while _ball_models.size() < balls.size():
		_ball_models.append(_new_ball())
	var trail_count := 0
	for i in _ball_models.size():
		var body: MeshInstance3D = _ball_models[i].body
		var shadow: MeshInstance3D = _ball_models[i].shadow
		var active := i < balls.size()
		body.visible = active
		shadow.visible = active
		if !active:
			continue
		var ball: Dictionary = balls[i]
		var pos: Vector2 = ball.pos
		var height: float = ball.height
		body.position = _p(pos,Layout.BALL_RADIUS+height)
		shadow.position = _p(pos+Vector2(1.5,2.5)*(1+height*.065),.4 + height * 0.02)
		var spread := 22.0+height*.2
		shadow.scale = Vector3(spread*1.12,1,spread*.98)
		if trail_count + TRAIL_SEGMENTS <= _trail.instance_count:
			trail_count = _draw_trail(ball,trail_count)
	_trail.visible_instance_count = trail_count
	_spinner.rotation.x = float(game_info.get("spinner_angle",0.0))
	var charge := float(game_info.get("charge",0.0))
	_plunger.position.z = Layout.PLUNGER_POS.y + charge*26.0
	# The coil runs from the tip collar (z 19) to a fixed plate (z 49.4).
	var squeeze := 1.0 - 26.0 * charge / 30.4
	_plunger_spring.scale.z = squeeze
	_plunger_spring.position.z = Layout.PLUNGER_POS.y + 49.4 * (1.0 - squeeze)
	var state: String = game_info.get("state","attract")
	var t: float = game_info.get("time",0.0)
	var mask: int = game_info.get("targets",0)
	var lamps: Dictionary = game_info.get("lamps",{})
	var compressed: float = sim.buffer_offset
	_buffer_ball.position.z = compressed
	_buffer_spring.position.z = float(_buffer_spec.r) + compressed
	_buffer_spring.scale.z = 1.0 - compressed / (float(_buffer_spec.travel)+5.0)
	_set_lamp("buffer", 1.0 if float(lamps.get("buffer_0",0.0))>0.0 else 0.0)
	var attract := state in ["attract","over","match"]
	for i in _target_heads.size():
		var lit := bool(mask & (1<<i)) or (attract and posmod(floori(t*2),3)==i)
		_set_lamp("signal_%d" % i, 1.0 if lit else 0.0)
		var strike := _coil_stroke(lamps.get("target_%s"%i,0.0))
		_target_heads[i].rotation.x = -.28*strike
		_set_lamp("target_%d" % i, 1.0 if lit or strike > 0 else 0.0)
	for i in _pop_rings.size():
		var pulse: float = lamps.get("bumper_%s"%i,0.0)
		_pop_rings[i].position.y = -7.2*_coil_stroke(pulse)
		var hit := pulse > 0 or (attract and posmod(floori(t*2),3)==i)
		_set_lamp("pop_%d" % i, 1.0 if hit else 0.22)
	for i in _sling_bands.size():
		var remaining: float = lamps.get("sling_%d"%i,0.0)
		var travel := _coil_stroke(remaining)*6.5
		var band: Dictionary = _sling_bands[i]
		if not is_equal_approx(travel, band.travel):
			band.travel = travel
			band.material.set_shader_parameter("kick", band.outward * travel)
		_set_lamp("sling_%d" % i, 1.0 if remaining>0 else 0.12)
	var crossing_mask: int = game_info.get("rollover_mask",0)
	var sweep: float = lamps.get("rollover_bank",0.0)
	for i in _switch_wires.size():
		var remaining: float = lamps.get("rollover_%d"%i,0.0)
		_switch_wires[i].scale.y = 1.0-.77*_coil_stroke(remaining)
		var chase := attract and posmod(floori(t*3.5),3)==i
		var bank_flashing := sweep>0 and posmod(floori((.85-sweep)*10)-i,3)!=0
		var lit := bool(crossing_mask & (1<<i)) or remaining>0 or bank_flashing or chase
		_set_lamp("lane_%d" % i, 1.0 if lit else 0.0)
	for i in 3:
		var route_on := bool(mask & (1<<i)) or (attract and posmod(floori(t*2.0),3)==i)
		_set_lamp("gantry_%d" % i, 1.0 if route_on else 0.0)
	var express := mask == 7 or bool(game_info.get("multiball",false))
	_set_lamp("ramp_lamp", 1.0 if (express and sin(t*10)>-.4) or (attract and sin(t*3)>0) else 0.0)
	var save_left: float = game_info.get("save_left",0.0)
	var save_on: bool = game_info.get("ball_save",false)
	_set_lamp("save", 1.0 if save_on and (save_left > 3.0 or sin(t*12.0) > -.2) else 0.0)
	_set_lamp("signal_arrow", 1.0 if mask!=7 and (not attract or sin(t*2.5)>0) else 0.0)
	_set_lamp("orbit_arrow", 1.0 if attract or float(lamps.get("spinner_0",0))>0 else 0.25)
	_set_lamp("express_arrow", 1.0 if express and sin(t*11)>-.4 or attract and sin(t*3)>0 else 0.0)
	_set_lamp("post_red", 0.0 if express else 1.0)
	_set_lamp("post_green", 1.0 if express else 0.0)
	var loop := float(lamps.get("orbit_0",0.0)) > 0.0 or float(lamps.get("orbit_1",0.0)) > 0.0
	var flyover := float(lamps.get("ramp_0",0.0)) > 0.0 or float(lamps.get("rail_0",0.0)) > 0.0
	var strobe := bool(game_info.get("multiball",false)) and posmod(floori(t * 7.0), 5) == 0
	_set_lamp("flasher_0", 1.0 if loop or flyover or strobe else 0.0)
	_set_lamp("flasher_1", 1.0 if flyover or (strobe and posmod(floori(t * 7.0), 10) == 5) else 0.0)
	_set_lamp("gi", 0.0 if state == "tilt" else 1.0)
	_update_lamps(dt)


func _draw_trail(ball: Dictionary, start: int) -> int:
	var points: Array = ball.trail
	var previous: Vector2 = ball.pos
	var remaining := TRAIL_REACH
	var slot := start
	for n in mini(points.size(),TRAIL_SEGMENTS):
		var point: Vector2 = points[points.size()-1-n]
		var delta := point-previous
		var run := delta.length()
		if run < .6:
			continue
		if run > 67:
			break
		var length_used := minf(remaining,run)
		var dir := delta/run
		var fraction := remaining/TRAIL_REACH
		var width := 1.2+5.0*fraction
		var midpoint := previous + dir*length_used*.5
		var z := Vector3(dir.x,0,dir.y)
		var basis := Basis(Vector3.UP.cross(z)*width,Vector3.UP,z*(length_used+.15))
		_trail.set_instance_transform(slot,Transform3D(basis,_p(midpoint,2.0 + float(ball.height))))
		_trail.set_instance_color(slot,Color(.42,.9,.84,.42*fraction*(1.0-float(n)/(TRAIL_SEGMENTS+2))))
		slot += 1
		remaining -= length_used
		if remaining < .5:
			break
		previous = point
	return slot


func _coil_stroke(remaining: float) -> float:
	if remaining <= 0.0:
		return 0.0
	# A snap, then an elastic return. A repeated pop recocks the same assembly.
	var elapsed := maxf(0.0,.22-remaining)
	if elapsed < .024:
		return lerpf(.52,1.0,elapsed/.024)
	var release := elapsed-.024
	return exp(-release*26.0)*cos(release*43.0)
