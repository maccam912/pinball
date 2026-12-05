class_name TableView
extends Node3D
## The machine is drawn in the simulation's own table units. Static hardware is
## combined by material at assembly time so hundreds of fittings share draws.

const Layout := preload("res://scripts/table_layout.gd")
const FIELD_ART := preload("res://art/playfield.webp")
const BUMPER_ART := preload("res://art/bumper_badge.webp")
const ROOM_ART := preload("res://art/cabinet_reflection.webp")
const CONTACT := preload("res://art/contact_shadow.png")
const TRAIL_SEGMENTS := 16
const TRAIL_REACH := 111.0
const CAMERA_DISTANCE := 2140.0

var _camera := Camera3D.new()
var _materials := {}
var _surfaces := {}
var _cylinder := CylinderMesh.new()
var _sphere := SphereMesh.new()
var _box := BoxMesh.new()
var _plane := PlaneMesh.new()
var _built := false
var _bats: Array[Node3D] = []
var _pop_heads: Array[Node3D] = []
var _sling_gems: Array[MeshInstance3D] = []
var _sling_arms: Array[Dictionary] = []
var _target_heads: Array[Node3D] = []
var _switch_wires: Array[Node3D] = []
var _switch_lenses: Array[MeshInstance3D] = []
var _bump_lenses: Array[MeshInstance3D] = []
var _indicators: Array[MeshInstance3D] = []
var _gantry_lenses: Array[MeshInstance3D] = []
var _target_faces: Array[MeshInstance3D] = []
var _ball_models: Array[Dictionary] = []
var _buffer_ball := MeshInstance3D.new()
var _buffer_spring := Node3D.new()
var _buffer_lens: MeshInstance3D
var _buffer_spec := Layout.buffer()
var _spinner := Node3D.new()
var _plunger := Node3D.new()
var _ramp_lamp: MeshInstance3D
var _save_lamp: MeshInstance3D
var _lamp_cache := {}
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
	_cylinder.top_radius = 1.0
	_cylinder.bottom_radius = 1.0
	_cylinder.height = 1.0
	_cylinder.radial_segments = 20
	_cylinder.rings = 0
	_sphere.radius = 1.0
	_sphere.height = 2.0
	_sphere.radial_segments = 24
	_sphere.rings = 8
	_plane.size = Vector2.ONE
	_plane.subdivide_width = 0
	_plane.subdivide_depth = 0
	_ball_mesh.radius = Layout.BALL_RADIUS * 1.055
	_ball_mesh.height = Layout.BALL_RADIUS * 2.11
	_ball_mesh.radial_segments = 32
	_ball_mesh.rings = 14
	_make_materials()
	_make_environment()
	_cabinet()
	_walls()
	_bumpers()
	_targets_and_inserts()
	_crossing_switches()
	_buffer_stop()
	_ramp_and_return()
	_spinner_and_shooter()
	_flush(self)
	_bats.append(_make_bat())
	_bats.append(_make_bat())
	_make_trails()
	_frame_camera()


func _make_materials() -> void:
	_materials["midnight"] = _finish("0f2e32", 0.48, 0.33)
	_materials["black"] = _finish("172128", 0.17, 0.56)
	_materials["wood"] = _finish("5f2421", 0.12, 0.32)
	_materials["rubber"] = _finish("b23225", 0.0, 0.51)
	_materials["brass"] = _finish("d2a05f", 0.72, 0.29)
	_materials["cream"] = _finish("f7dab0", 0.18, 0.30)
	_materials["steel"] = _finish("b6c8ca", 0.80, 0.22)
	_materials["metal_dark"] = _finish("567177", 0.66, 0.35)
	_materials["enamel"] = _finish("227975", 0.36, 0.24)
	_materials["red"] = _finish("b53626", 0.30, 0.25)
	var steel_ball := ShaderMaterial.new()
	steel_ball.shader = preload("res://art/polished_steel.gdshader")
	steel_ball.set_shader_parameter("cabinet", ROOM_ART)
	_materials["ball"] = steel_ball
	_materials["field"] = _paint(FIELD_ART)
	_materials.field.albedo_color = Color("e5e3df")
	_materials.field.metallic_specular = 0.19
	_materials["badge"] = _paint(BUMPER_ART, true)
	for key in ["signal_arrow","orbit_arrow","express_arrow"]:
		var glass := _finish("ddac5c", .10, .31)
		glass.emission_enabled = true
		_materials[key] = glass
	var shadow := _paint(CONTACT, true)
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials["shadow"] = shadow
	var tracer := StandardMaterial3D.new()
	tracer.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tracer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer.vertex_color_use_as_albedo = true
	tracer.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["tracer"] = tracer


func _finish(hex: String, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.metallic = metal
	material.roughness = rough
	return material


func _paint(texture: Texture2D, transparent := false) -> StandardMaterial3D:
	var material := _finish("ffffff", 0.0, 0.86)
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


func _make_environment() -> void:
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = ROOM_ART
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.sky_material = panorama
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10191b")
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f2ede3")
	env.ambient_light_energy = 0.83
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var surround := WorldEnvironment.new()
	surround.environment = env
	add_child(surround)
	var lamp := DirectionalLight3D.new()
	lamp.light_color = Color("fff1da")
	lamp.light_energy = 0.78
	lamp.rotation_degrees = Vector3(-56, -31, 0)
	add_child(lamp)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("bad7e0")
	rim.light_energy = 0.31
	rim.rotation_degrees = Vector3(-26, 149, 0)
	add_child(rim)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_camera.near = 10.0
	_camera.far = 3200.0
	add_child(_camera)
	_camera.current = true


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
	_camera.far = 4200.0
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


func _p(v: Vector2, elevation: float) -> Vector3:
	return Vector3(v.x, elevation, v.y)


func _scaled(x: float, y: float, z: float, at: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3(x, y, z)), at)


func _append(mesh: Mesh, material: String, tx: Transform3D) -> void:
	if !_surfaces.has(material):
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[material] = builder
	_surfaces[material].append_from(mesh, 0, tx)


func _flush(parent: Node3D) -> void:
	for key in _surfaces:
		var builder: SurfaceTool = _surfaces[key]
		builder.set_material(_materials[key])
		var mesh: ArrayMesh = builder.commit()
		var model := MeshInstance3D.new()
		model.mesh = mesh
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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


func _slab(center: Vector3, size: Vector3, material: String) -> void:
	_append(_box, material, _scaled(size.x, size.y, size.z, center))


func _disk(center: Vector3, radius: float, thickness: float, material: String) -> void:
	_append(_cylinder, material, _scaled(radius, thickness, radius, center))


func _beam(a: Vector3, b: Vector3, radius: float, material: String) -> void:
	var diff := b - a
	if diff.length_squared() < .001:
		return
	_append(_cylinder, material, _beam_pose(a,b,radius))


func _beam_pose(a: Vector3, b: Vector3, radius: float) -> Transform3D:
	var diff := b-a
	var axis := diff.normalized()
	var side := axis.cross(Vector3.UP)
	if side.length_squared() < .001:
		side = axis.cross(Vector3.RIGHT)
	side = side.normalized()
	var basis := Basis(side * radius, diff, side.cross(axis) * radius)
	return Transform3D(basis,(a+b)*.5)


func _bar(a: Vector3, b: Vector3, width: float, thickness: float, material: String) -> void:
	var diff := b - a
	var z := diff.normalized()
	var x := Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	_append(_box, material, Transform3D(Basis(x * width, y * thickness, diff), (a + b) * .5))


func _sheet(position: Vector3, width: float, depth: float, material: String) -> void:
	_append(_plane, material, _scaled(width, 1.0, depth, position))


func _screw(at: Vector2, h: float, radius := 2.6) -> void:
	_disk(_p(at, h), radius, 1.1, "steel")
	_bar(_p(at - Vector2(.5, .3) * radius, h + .62), _p(at + Vector2(.5, .3) * radius, h + .62), .65, .25, "metal_dark")


func _cabinet() -> void:
	_slab(Vector3(280,-24,500), Vector3(564,47,1006), "wood")
	_slab(Vector3(280,-33,1003),Vector3(562,17,3),"midnight")
	_beam(Vector3(0,-22,1005),Vector3(560,-22,1005),1.6,"brass")
	for x: float in [31,529]:
		_beam(Vector3(x,-19,1003),Vector3(x,-19,1006),5.3,"steel")
	_sheet(Vector3(280,.05,500), 560, 1000, "field")
	# Lockdown trim, end caps, frame screws and double inlaid pinstripes.
	for x: float in [-1.0, 561.0]:
		_slab(Vector3(x,-1,500), Vector3(9,27,1008), "midnight")
		_beam(Vector3(x,11,-2), Vector3(x,11,1003), 2.15, "steel")
		_beam(Vector3(x + (2 if x < 0 else -2),10,0), Vector3(x + (2 if x < 0 else -2),10,1001), 1.0, "brass")
		for y: float in [38.0, 319.0, 678.0, 962.0]:
			_screw(Vector2(x,y),13.3,2.0)
	for z: float in [-1, 1001]:
		_slab(Vector3(280,0,z), Vector3(568,24,7), "midnight")
		_beam(Vector3(-3,11,z),Vector3(563,11,z),2.2,"steel")
	# A dark trough opens below the bats, with a maker's plate on the apron.
	_slab(Vector3(255,1.8,961),Vector3(206,3.0,46),"black")
	_beam(Vector3(160,4,941),Vector3(350,4,941),1.7,"metal_dark")
	_slab(Vector3(279,12.3,974),Vector3(548,11,45),"midnight")
	# Embossed locomotive pilot and flanking brass vanes on the lock bar.
	for i in 8:
		var spread := 11.0 + i*7.0
		for side: float in [-1,1]:
			_bar(Vector3(259+side*spread,18.5,962),Vector3(259+side*(spread+5),18.5,982),2.7,1.2,"metal_dark")
	_disk(Vector3(259,19,973),8,2,"brass")
	_disk(Vector3(259,20.5,973),5.5,1.3,"red")
	for side: float in [1.0, -1.0]:
		var px := 12.0 if side == 1 else 544.0
		for j in 3:
			_bar(Vector3(px,18.2,963+j*6),Vector3(px+side*(92-j*6),18.2,963+j*6),1.25,.5,"brass")
	# The apron sits outside the two outlanes and carries operator cards.
	for side in 2:
		var wing := PackedVector2Array([Vector2(3,827),Vector2(38,859),Vector2(93,915),Vector2(159,967),Vector2(0,967)])
		if side == 1:
			for i in wing.size():
				wing[i].x = 501.0-wing[i].x
		_poly(wing, 1.5, 8.5, "midnight")
		for i in 3:
			_beam(_p(wing[i],9),_p(wing[i+1],9),1.5,"brass")
		var x := 45.0 if side == 0 else 456.0
		for i in 4:
			var spread := 29.0-i*4
			_bar(Vector3(x-spread,9.5,922+i*6),Vector3(x+spread,9.5,922+i*6),2.6,1.5,"brass")
		for j in [-1,1]:
			_screw(Vector2(x+j*33,933),10,1.75)
	_signal_gantry()


func _signal_gantry() -> void:
	# Braced steel portals stand beyond the back wall. The track signal heads
	# lean toward the glass so their route aspects read from the player's view.
	for x: float in [156, 393]:
		for z: float in [16,32]:
			_slab(Vector3(x,2,z),Vector3(14,4,10),"metal_dark")
			_beam(Vector3(x,3,z),Vector3(x,62,24),2.3,"enamel")
		_beam(Vector3(x-5,4,25),Vector3(x+4,60,25),2.6,"brass")
		_beam(Vector3(x+5,4,25),Vector3(x-4,60,25),2.6,"brass")
	for h: float in [49,64]:
		_bar(Vector3(147,h,24),Vector3(403,h,24),6,4,"enamel")
		_beam(Vector3(147,h+2,27),Vector3(403,h+2,27),1.5,"brass")
	for i in 12:
		var x0 := 151+i*20
		_beam(Vector3(x0,50,24),Vector3(x0+10,63,24),1.4,"brass")
		_beam(Vector3(x0+10,63,24),Vector3(x0+20,50,24),1.4,"brass")
	# A curved station clock gives the gantry a distinct high silhouette.
	var top := Vector3(275,88,24)
	var face_direction := Vector3(0,.86,.51).normalized()
	_beam(Vector3(275,61,24),top,4.0,"enamel")
	_beam(top-face_direction*3,top+face_direction*3,20.3,"brass")
	_beam(top+face_direction*3,top+face_direction*4.2,17.4,"midnight")
	var front := top+face_direction*5
	var vertical := Vector3(0,.51,-.86).normalized()
	for i in 12:
		var ray := Vector3.RIGHT*sin(TAU*i/12.0)+vertical*cos(TAU*i/12.0)
		_beam(front+ray*13,front+ray*15.6,1.0,"cream")
	_beam(front,front-Vector3.RIGHT*6+vertical*4,1.7,"cream")
	_beam(front,front+Vector3.RIGHT*3+vertical*11,1.2,"cream")
	_beam(front-face_direction*.3,front+face_direction*.6,2.0,"brass")
	var colors := ["ef6543","ffc461","69e9b4"]
	var toward := Vector3(0,.77,.64).normalized()
	for i in 3:
		var x := 227.0 + i*48
		var at := Vector3(x,47,30)
		_beam(at-toward*3,at+toward*3,12.7,"black")
		_beam(at+toward*3,at+toward*4.7,10.1,"brass")
		_beam(at+toward*4.8,at+toward*5.7,8.7,"black")
		var center := at+toward*6.8
		var lens := _lens(Vector2(center.x,center.z),center.y,7.3,colors[i])
		lens.rotation.x = deg_to_rad(38)
		_gantry_lenses.append(lens)


func _walls() -> void:
	var posts := {}
	for wall in Layout.walls():
		var a: Vector2 = wall.a
		var b: Vector2 = wall.b
		var kind: String = wall.kind
		var r: float = wall.r
		if kind == "sling":
			# Flex the long rubber around two fixed mounting posts.
			var va := _p(a,9)
			var vb := _p(b,9)
			var mid := (va+vb)*.5
			var bands: Array[MeshInstance3D] = []
			for seg in 2:
				var model := MeshInstance3D.new()
				model.mesh = _cylinder
				model.material_override = _materials.rubber
				model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				model.transform = _beam_pose(va,mid,r) if seg==0 else _beam_pose(mid,vb,r)
				add_child(model)
				bands.append(model)
			var inward := Vector3(absf(b.y-a.y)*signf(255.0-mid.x),0,-absf(b.x-a.x)).normalized()
			_sling_arms.append({"a":va,"b":vb,"bands":bands,"inward":inward,"r":r,"touch":0.0})
		elif kind == "outer":
			_bar(_p(a,6),_p(b,6),r*2,12,"metal_dark")
			_beam(_p(a,12.5),_p(b,12.5),2.4,"steel")
		elif kind == "ramp":
			continue
		else:
			var is_sling := kind == "guide" and a.y > 600
			_beam(_p(a,9),_p(b,9),r,"rubber" if is_sling else "steel")
			for v: Vector2 in [a,b]:
				if !posts.has(v):
					posts[v] = true
					_disk(_p(v,6),r+1.6,12,"metal_dark")
					_disk(_p(v,13),r+.5,2.0,"brass")
					_screw(v,14.8,2.6)
	# Screen-printed triangular plastics over the slingshot rubbers.
	for offset in 2:
		var left := offset == 0
		var points := PackedVector2Array([Vector2(87,683),Vector2(91,736),Vector2(144,770)])
		if !left:
			for i in points.size():
				points[i].x = 511 - points[i].x
		_poly(points, 12, 17, "enamel")
		for i in points.size():
			_beam(_p(points[i],17.3),_p(points[(i+1)%points.size()],17.3),1.25,"brass")
			_screw(points[i],18,2.4)
		var middle := (points[0]+points[1]+points[2])/3
		var jewel_pos := middle + Vector2(-1 if left else 1, 5)
		_disk(_p(jewel_pos,17.6),3.6,1.6,"metal_dark")
		_sling_gems.append(_lens(jewel_pos,18.6,2.7,"eeb566"))
		for i in 3:
			var start := middle.lerp(points[0],.16+i*.15)
			var finish := start + Vector2(4 if left else -4,4)
			_beam(_p(start,17.8),_p(finish,17.8),.8,"cream")


func _bumpers() -> void:
	for item in Layout.bumpers():
		var at: Vector2 = item.pos
		var r: float = item.r
		_disk(_p(at,3),r+1.8,6,"black")
		_disk(_p(at,8),r-2.5,8,"steel")
		_disk(_p(at,10),r,4.5,"cream")
		_disk(_p(at,16),r-9,12,"red")
		for lug in 6:
			var angle := TAU*lug/6.0
			var pt := at+Vector2(cos(angle),sin(angle))*(r-8)
			_beam(_p(pt,10),_p(pt,23),2.3,"steel")
		var cabinet_surfaces := _begin_part()
		var head := Node3D.new()
		add_child(head)
		head.position = _p(at,0)
		_pop_heads.append(head)
		_disk(Vector3(0,23,0),r+1,5,"brass")
		_disk(Vector3(0,26,0),r,2.2,"rubber")
		# The cap has its own detailed enameled medallion underneath the jewel.
		_sheet(Vector3(0,27.25,0),r*2,r*2,"badge")
		_disk(Vector3(0,27.8,0),r*.20,2,"brass")
		_finish_part(head,cabinet_surfaces)
		_bump_lenses.append(_lens(Vector2.ZERO,29,r*.16,"f2ba66",head))
		var ring := TorusMesh.new()
		ring.inner_radius = r*.87
		ring.outer_radius = r*.99
		ring.rings = 40
		ring.ring_segments = 6
		var lamp := MeshInstance3D.new()
		lamp.mesh = ring
		lamp.position = Vector3(0,26.9,0)
		lamp.scale.y = .65
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamp.material_override = _bump_lenses.back().material_override
		head.add_child(lamp)


func _lens(at: Vector2, height: float, radius: float, color: String, parent: Node3D = null) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = _sphere
	model.position = _p(at,height)
	model.scale = Vector3(radius, radius*.38, radius)
	var material := _finish(color, .05, .22)
	material.emission_enabled = true
	material.emission = Color(color)
	material.emission_energy_multiplier = .18
	model.material_override = material
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(model)
	return model


func _targets_and_inserts() -> void:
	for t in Layout.targets():
		var a: Vector2 = t.a
		var b: Vector2 = t.b
		var middle := (a+b)*.5
		var normal := (b-a).normalized().orthogonal()
		_bar(_p(a-normal*3,3.5),_p(b-normal*3,3.5),9,6,"black")
		_bar(_p(a,10),_p(b,10),7.0,14,"brass")
		var key := "switch_%d" % int(t.id)
		_materials[key] = _finish("70362b", .05, .32)
		_materials[key].emission_enabled = true
		var cabinet_surfaces := _begin_part()
		var socket := Node3D.new()
		socket.position = _p(middle,0)
		add_child(socket)
		var head := Node3D.new()
		socket.add_child(head)
		_target_heads.append(head)
		_bar(_p(a-middle+normal*2,13),_p(b-middle+normal*2,13),7.5,16,key)
		_finish_part(head,cabinet_surfaces)
		_target_faces.append(_lens(normal*2,21,5.0,"fabb6b",head))
		var i: int = t.id
		var p := Vector2(225+i*31,786 if i==1 else 782)
		_disk(_p(p,1.15),8.2,1.35,"brass")
		_disk(_p(p,2),6.7,1.1,"black")
		_indicators.append(_lens(p,2.6,5.4,"60dfbc"))
	_shot_arrow(Vector2(106,473),Vector2(-.55,-.84),"signal_arrow")
	_shot_arrow(Vector2(55,333),Vector2(-.16,-.97),"orbit_arrow")
	_shot_arrow(Vector2(343,532),Vector2(.31,-.95),"express_arrow")
	# Dual-lamp railway signal by the target bank.
	var base := Vector2(39,437)
	_disk(_p(base,2.8),8,5.5,"metal_dark")
	_beam(_p(base,4),_p(base,31),2.7,"brass")
	_bar(_p(base+Vector2(0,-8),30),_p(base+Vector2(0,8),30),11,6,"black")
	_disk(_p(base+Vector2(0,-5),34),3.7,2,"red")
	_disk(_p(base+Vector2(0,5),34),3.7,2,"enamel")
	_disk(Vector3(345,1.6,573),7.7,2,"brass")
	_ramp_lamp = _lens(Vector2(345,573),2.6,6.3,"ffb65e")
	_disk(Vector3(256,1.5,832),6.5,2,"brass")
	_save_lamp = _lens(Vector2(256,832),2.7,5.0,"65cbb3")


func _crossing_switches() -> void:
	for lane in Layout.rollovers():
		var at: Vector2 = lane.pos
		var x_length := Vector2(lane.a).distance_to(lane.b)*.35
		# Each pair of polished wire ends sits in real slots in the playfield.
		for sign_x: float in [-1,1]:
			var slot := at+Vector2(sign_x*x_length,0)
			_slab(_p(slot,.38),Vector3(3.4,.7,6.4),"black")
		var cabinet_surfaces := _begin_part()
		var wire := Node3D.new()
		wire.position = _p(at,0)
		add_child(wire)
		_switch_wires.append(wire)
		var shape := PackedVector3Array([Vector3(-x_length,0.5,0),Vector3(-x_length+2.4,3.3,.9),Vector3(-x_length+4.8,4.1,2),Vector3(x_length-4.8,4.1,2),Vector3(x_length-2.4,3.3,.9),Vector3(x_length,.5,0)])
		for i in range(1,shape.size()):
			_beam(shape[i-1],shape[i],1.08,"steel")
		_finish_part(wire,cabinet_surfaces)
		var face := at + Vector2(0,-13)
		_disk(_p(face,.9),8.6,1.3,"brass")
		_disk(_p(face,1.65),7.4,.9,"black")
		var lens := _lens(face,2.05,6.4,"62e7ab")
		lens.scale.z *= 1.13
		_switch_lenses.append(lens)


func _buffer_stop() -> void:
	var home: Vector2 = _buffer_spec.home
	var axis: Vector2 = _buffer_spec.axis
	var side := axis.orthogonal()
	var r: float = _buffer_spec.r
	var distance: float = _buffer_spec.travel
	var end: Vector2 = _buffer_spec.end
	# A dark open-backed railway buffer keeps its captive ball visually separate
	# from the silver game balls. The two hood rods leave its face exposed.
	_bar(_p(home-axis*2,.8),_p(end+axis*(r+6),.8),r*2.5,1.8,"black")
	for sign_v: float in [-1,1]:
		var shift := sign_v*side*(r+3.5)
		_beam(_p(home+shift,4),_p(end+shift,4),2.2,"steel")
		_beam(_p(home+axis*8+shift,3),_p(home+axis*15+shift,18.5),1.6,"brass")
		_beam(_p(home+axis*15+shift,18.5),_p(end+axis*3+shift,18.5),1.6,"brass")
		_beam(_p(end+axis*3+shift,18.5),_p(end+axis*8+shift,3),1.6,"brass")
	_bar(_p(end-side*14+axis*(r+5),9),_p(end+side*14+axis*(r+5),9),6,16,"red")
	_beam(_p(end-side*14+axis*(r+6),17.5),_p(end+side*14+axis*(r+6),17.5),1.6,"cream")
	_buffer_lens = _lens(end+axis*(r+5),19,4.6,"e6874c")
	var rig := Node3D.new()
	rig.position = _p(home,r+1)
	rig.rotation.y = atan2(axis.x,axis.y)
	add_child(rig)
	rig.add_child(_buffer_ball)
	_buffer_ball.mesh = _sphere
	_buffer_ball.scale = Vector3.ONE*r
	_buffer_ball.material_override = _finish("d4ac72",.78,.19)
	_buffer_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rig.add_child(_buffer_spring)
	var parked := _begin_part()
	var previous := Vector3(3.4,0,0)
	for i in range(1,65):
		var angle := i*TAU/8.0
		var point := Vector3(3.4*cos(angle),3.4*sin(angle),(distance+5.0)*i/64.0)
		_beam(previous,point,.87,"steel")
		previous = point
	_finish_part(_buffer_spring,parked)
	_buffer_spring.position.z = r


func _shot_arrow(at: Vector2, direction: Vector2, ink: String) -> void:
	var die := PackedVector2Array([Vector2(0,-15),Vector2(11,0),Vector2(5,0),Vector2(5,11),Vector2(-5,11),Vector2(-5,0),Vector2(-11,0)])
	var angle := direction.angle() + PI*.5
	for layer in 3:
		var outline := PackedVector2Array()
		var radius := [1.46,1.32,1.10]
		for point in die:
			outline.append(at+point.rotated(angle)*float(radius[layer]))
		_poly(outline,.2+layer*.7,.8+layer*.7,["black","brass",ink][layer])


func _ramp_and_return() -> void:
	var ramp := Layout.ramp_path()
	var ramp_total := _length(ramp)
	var walked := 0.0
	for i in range(1,ramp.size()):
		var a := ramp[i-1]
		var b := ramp[i]
		var h1 := Layout.RAIL_HEIGHT * walked/ramp_total
		walked += a.distance_to(b)
		var h2 := Layout.RAIL_HEIGHT * walked/ramp_total
		var side_a := _across(ramp,i-1)
		var side_b := _across(ramp,i)
		# A continuous sheet-metal takeoff ends visibly before the wireform catch.
		_bar(_p(a,h1+.9),_p(b,h2+.9),35.0,1.8,"midnight")
		_bar(_p(a,h1+2.0),_p(b,h2+2.0),2.1,.45,"brass")
		for sign_v: float in [-1,1]:
			var rider_a := _p(a+side_a*sign_v*18,h1+3)
			var rider_b := _p(b+side_b*sign_v*18,h2+3)
			_beam(rider_a,rider_b,2.4,"steel")
			_beam(_p(a+side_a*sign_v*22,h1+10),_p(b+side_b*sign_v*22,h2+10),2.0,"brass")
		var count := maxi(1,roundi(a.distance_to(b)/13.5))
		for j in count:
			var f := float(j)/count
			var pt := a.lerp(b,f)
			var side := side_a.lerp(side_b,f)
			_bar(_p(pt-side*18,lerpf(h1,h2,f)+2.3),_p(pt+side*18,lerpf(h1,h2,f)+2.3),1.8,.8,"metal_dark")
	for v in [2,4]:
		_ramp_leg(ramp[v],_across(ramp,v), Layout.RAIL_HEIGHT * (ramp[0].distance_to(ramp[v])/ramp_total))
	var rail := Layout.rail_path()
	var total := _length(rail)
	walked = 0
	for i in range(1,rail.size()):
		var a := rail[i-1]
		var b := rail[i]
		var h1 := Layout.rail_elevation(walked/total)
		walked += a.distance_to(b)
		var h2 := Layout.rail_elevation(walked/total)
		var side_a := _across(rail,i-1)
		var side_b := _across(rail,i)
		for sign_v: float in [-1,1]:
			_beam(_p(a+side_a*sign_v*6.6,h1+1.5),_p(b+side_b*sign_v*6.6,h2+1.5),1.6,"steel")
			_beam(_p(a+side_a*sign_v*12,h1+9.0),_p(b+side_b*sign_v*12,h2+9.0),1.7,"brass")
		if i%2==1 or i in [12,14]:
			_beam(_p(a-side_a*12,h1+7.9),_p(a+side_a*12,h1+7.9),1.3,"metal_dark")
		if i in [1,5,9,12,14,16]:
			_ramp_leg(a,side_a,h1)


func _length(path: PackedVector2Array) -> float:
	var total := 0.0
	for index in range(1,path.size()):
		total += path[index-1].distance_to(path[index])
	return total


func _across(path: PackedVector2Array, index: int) -> Vector2:
	return (path[mini(index+1,path.size()-1)]-path[maxi(index-1,0)]).normalized().orthogonal()


func _ramp_leg(at: Vector2, across: Vector2, height: float) -> void:
	var pt := at + across*16
	_disk(_p(pt,1.6),4.3,2.4,"metal_dark")
	_beam(_p(pt,1.5),_p(pt,height),1.75,"metal_dark")
	_beam(_p(pt,height-1),_p(at,height-1),1.8,"steel")


func _spinner_and_shooter() -> void:
	var spin := Layout.spinner()
	var a: Vector2 = spin.a
	var b: Vector2 = spin.b
	for p in [a,b]:
		_disk(_p(p,2.0),4.0,4,"brass")
		_beam(_p(p,2),_p(p,21),2,"steel")
	_beam(_p(a,20),_p(b,20),1.6,"steel")
	_spinner.position = _p((a+b)*.5,20)
	add_child(_spinner)
	var cabinet_surfaces := _begin_part()
	_slab(Vector3.ZERO,Vector3(38,3,17),"red")
	for offset: float in [-9,0,9]:
		_bar(Vector3(offset-4,1.65,5.5),Vector3(offset+4,1.65,-5.5),2.4,.6,"cream")
	_finish_part(_spinner,cabinet_surfaces)
	var p := Layout.PLUNGER_POS
	_plunger.position = _p(p,8)
	add_child(_plunger)
	cabinet_surfaces = _begin_part()
	_beam(Vector3(0,0,11),Vector3(0,0,67),3.0,"steel")
	_beam(Vector3(0,0,8),Vector3(0,0,14),7,"black")
	_beam(Vector3(0,0,13),Vector3(0,0,17),5,"brass")
	_finish_part(_plunger,cabinet_surfaces)
	# Visible return spring around the launch rod.
	var prev := Vector3.ZERO
	for i in range(81):
		var a1 := i*TAU/10
		var pt := Vector3(p.x+cos(a1)*5.5,7.6+sin(a1)*5.5,p.y+19+i*.38)
		if i>0:
			_beam(prev,pt,.85,"steel")
		prev=pt


func _poly(outline: PackedVector2Array, h1: float, h2: float, material: String) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices := Geometry2D.triangulate_polygon(outline)
	for i in range(0,indices.size(),3):
		for j in [0,1,2]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(_p(outline[indices[i+j]],h2))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var dir := (b-a).normalized()
		var normal := Vector3(dir.y,0,-dir.x)
		for v in [_p(a,h1),_p(b,h2),_p(b,h1),_p(a,h1),_p(a,h2),_p(b,h2)]:
			st.set_normal(normal)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
	st.index()
	_append(st.commit(),material,Transform3D.IDENTITY)


func _bat_outline(base_r: float, tip_r: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(13):
		var a := PI/2.0+i*PI/12.0
		result.append(Vector2(cos(a),sin(a))*base_r)
	for i in range(13):
		var a := -PI/2.0+i*PI/12.0
		result.append(Vector2(Layout.FLIPPER_LENGTH,0)+Vector2(cos(a),sin(a))*tip_r)
	return result


func _make_bat() -> Node3D:
	var holder := Node3D.new()
	add_child(holder)
	_poly(_bat_outline(9.7,6.3),1.5,5.0,"black")
	_poly(_bat_outline(10.1,6.6),4.0,12.0,"rubber")
	_poly(_bat_outline(8.1,4.8),11.8,14.5,"cream")
	_bar(Vector3(14,14.8,0),Vector3(68,14.8,0),1.7,.6,"brass")
	_screw(Vector2(0,0),15,3.7)
	_flush(holder)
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
	var ball := MeshInstance3D.new()
	ball.mesh = _ball_mesh
	ball.material_override = _materials.ball
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	var shadow := MeshInstance3D.new()
	shadow.mesh = _plane
	shadow.material_override = _materials.shadow
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	return {"body":ball,"shadow":shadow}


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
		shadow.position = _p(pos+Vector2(2,3)*(1+height*.065),.65)
		var spread := 26.0+height*.16
		shadow.scale = Vector3(spread*1.17,1,spread*.95)
		if trail_count + TRAIL_SEGMENTS <= _trail.instance_count:
			trail_count = _draw_trail(ball,trail_count)
	_trail.visible_instance_count = trail_count
	_spinner.rotation.x = float(game_info.get("spinner_angle",0.0))
	_plunger.position.z = Layout.PLUNGER_POS.y + float(game_info.get("charge",0.0))*26.0
	var state: String = game_info.get("state","attract")
	var t: float = game_info.get("time",0.0)
	var mask: int = game_info.get("targets",0)
	var lamps: Dictionary = game_info.get("lamps",{})
	var compressed: float = sim.buffer_offset
	_buffer_ball.position.z = compressed
	_buffer_spring.position.z = float(_buffer_spec.r) + compressed
	_buffer_spring.scale.z = 1.0 - compressed / (float(_buffer_spec.travel)+5.0)
	_lamp(_buffer_lens,float(lamps.get("buffer_0",0.0))>0.0,"fff292","924f2f")
	var attract := state in ["attract","over","match"]
	for i in _indicators.size():
		var lit := bool(mask & (1<<i)) or (attract and posmod(floori(t*2),3)==i)
		_lamp(_indicators[i],lit,"79f2c5","1d5651")
		var strike := _coil_stroke(lamps.get("target_%s"%i,0.0))
		_target_heads[i].rotation.x = -.28*strike
		var struck := lit or strike>0
		_lamp(_target_faces[i],struck,"ffc18c","a4523a")
		_color_lamp(_materials["switch_%d"%i],struck,"ff6841","78382c")
	for i in _bump_lenses.size():
		var pulse: float = lamps.get("bumper_%s"%i,0.0)
		_pop_heads[i].position.y = -6.8*_coil_stroke(pulse)
		var hit := pulse > 0
		_lamp(_bump_lenses[i], hit or (attract and posmod(floori(t*2),3)==i),"fff3ac","d88948")
	for i in _sling_arms.size():
		var remaining: float = lamps.get("sling_%d"%i,0.0)
		var travel := _coil_stroke(remaining)*7.5
		var arm: Dictionary = _sling_arms[i]
		if not is_equal_approx(travel,arm.touch):
			arm.touch = travel
			var mid: Vector3 = (arm.a+arm.b)*.5 + arm.inward*travel
			arm.bands[0].transform = _beam_pose(arm.a,mid,arm.r)
			arm.bands[1].transform = _beam_pose(mid,arm.b,arm.r)
		_lamp(_sling_gems[i],remaining>0,"fff0af","9b5430")
	var crossing_mask: int = game_info.get("rollover_mask",0)
	var sweep: float = lamps.get("rollover_bank",0.0)
	for i in _switch_lenses.size():
		var remaining: float = lamps.get("rollover_%d"%i,0.0)
		_switch_wires[i].scale.y = 1.0-.77*_coil_stroke(remaining)
		var chase := attract and posmod(floori(t*3.5),3)==i
		var bank_flashing := sweep>0 and posmod(floori((.85-sweep)*10)-i,3)!=0
		var lit := bool(crossing_mask & (1<<i)) or remaining>0 or bank_flashing or chase
		_lamp(_switch_lenses[i],lit,"a5ffb6","306251")
	var gantry_colors := ["ff6f4d","ffd26c","7effc1"]
	var gantry_dim := ["8e392c","916d38","285e4d"]
	for i in _gantry_lenses.size():
		var route_on := bool(mask & (1<<i)) or (attract and posmod(floori(t*2.0),3)==i)
		_lamp(_gantry_lenses[i],route_on,gantry_colors[i],gantry_dim[i])
	var express := mask == 7 or bool(game_info.get("multiball",false))
	_lamp(_ramp_lamp,(express and sin(t*10)>-.4) or (attract and sin(t*3)>0),"fff27b","92512c")
	var save_left: float = game_info.get("save_left",0.0)
	var save_on: bool = game_info.get("ball_save",false)
	_lamp(_save_lamp,save_on and (save_left > 3.0 or sin(t*12.0) > -.2),"abffcc","28675d")
	_color_lamp(_materials.signal_arrow,mask!=7 and (not attract or sin(t*2.5)>0),"ff8964","a84832")
	_color_lamp(_materials.orbit_arrow,attract or float(lamps.get("spinner_0",0))>0,"82eed0","4a9a8b")
	_color_lamp(_materials.express_arrow,express and sin(t*11)>-.4 or attract and sin(t*3)>0,"fff1aa","a27d48")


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
		_trail.set_instance_color(slot,Color(.49,.94,.87,.48*fraction*(1.0-float(n)/(TRAIL_SEGMENTS+2))))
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


func _lamp(node: MeshInstance3D, on: bool, bright: String, dim: String) -> void:
	_color_lamp(node.material_override as StandardMaterial3D,on,bright,dim)


func _color_lamp(material: StandardMaterial3D, on: bool, bright: String, dim: String) -> void:
	if _lamp_cache.get(material,null) == on:
		return
	_lamp_cache[material] = on
	material.albedo_color = Color(bright if on else dim)
	material.emission = material.albedo_color
	material.emission_energy_multiplier = 0.55 if on else 0.07
