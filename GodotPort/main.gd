extends Node3D

const CITY_EXTENT: float = 132.0
const ROAD_SPACING: float = 40.0

var rng := RandomNumberGenerator.new()
var car: CharacterBody3D
var camera_3d: Camera3D
var current_speed: float = 0.0
var controls: Dictionary = {"gas": false, "brake": false, "left": false, "right": false, "handbrake": false}
var wheel_nodes: Array[Node3D] = []
var checkpoint_positions: Array[Vector3] = [
	Vector3(0, 1.55, -22),
	Vector3(0, 1.55, -92),
	Vector3(-78, 1.55, -92),
	Vector3(-78, 1.55, 28),
	Vector3(78, 1.55, 28)
]
var active_checkpoint: Node3D
var checkpoint_index: int = 0
var collected: int = 0
var cash: int = 1000
var speed_label: Label
var mission_label: Label
var cash_label: Label
var paused: bool = false


func _ready() -> void:
	rng.seed = 73421
	_build_environment()
	_build_city()
	_build_car()
	_build_checkpoint()
	_build_ui()


func _process(delta: float) -> void:
	if car == null:
		return
	if camera_3d != null:
		var desired := car.global_position + car.global_basis * Vector3(0.0, 4.1, 8.5)
		camera_3d.global_position = camera_3d.global_position.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))
		camera_3d.look_at(car.global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	if speed_label != null:
		speed_label.text = "%03d  KM/H" % int(absf(current_speed) * 3.6)
	if active_checkpoint != null:
		active_checkpoint.rotate_y(delta * 1.35)
		if car.global_position.distance_to(active_checkpoint.global_position) < 4.6:
			_collect_checkpoint()


func _physics_process(delta: float) -> void:
	if car == null or paused:
		return

	var gas_down := bool(controls.get("gas", false)) or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var brake_down := bool(controls.get("brake", false)) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var left_down := bool(controls.get("left", false)) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var right_down := bool(controls.get("right", false)) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var handbrake_down := bool(controls.get("handbrake", false)) or Input.is_key_pressed(KEY_SPACE)

	if gas_down:
		if current_speed < 0.0:
			current_speed = move_toward(current_speed, 0.0, 22.0 * delta)
		else:
			current_speed = minf(current_speed + 13.0 * delta, 39.0)
	elif brake_down:
		if current_speed > 0.0:
			current_speed = move_toward(current_speed, 0.0, 25.0 * delta)
		else:
			current_speed = maxf(current_speed - 9.0 * delta, -8.0)
	else:
		current_speed = move_toward(current_speed, 0.0, (7.0 if handbrake_down else 2.6) * delta)

	if handbrake_down:
		current_speed = move_toward(current_speed, 0.0, 13.0 * delta)

	var steer := float(right_down) - float(left_down)
	if absf(current_speed) > 0.15 and absf(steer) > 0.0:
		var steering_strength := clampf(absf(current_speed) / 7.0, 0.12, 1.0)
		car.rotate_y(-steer * 1.45 * steering_strength * delta * signf(current_speed))

	var forward := -car.global_basis.z
	car.velocity.x = forward.x * current_speed
	car.velocity.z = forward.z * current_speed
	if car.is_on_floor():
		car.velocity.y = -0.25
	else:
		car.velocity.y -= 22.0 * delta
	car.move_and_slide()

	for wheel in wheel_nodes:
		wheel.rotate_object_local(Vector3.RIGHT, current_speed * delta / 0.43)


func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.32, 0.55)
	sky_material.sky_horizon_color = Color(0.72, 0.82, 0.91)
	sky_material.ground_bottom_color = Color(0.16, 0.19, 0.17)
	sky_material.ground_horizon_color = Color(0.58, 0.64, 0.62)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.79, 0.9)
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -28, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

	var ground_material := _mat(Color(0.19, 0.34, 0.22), 1.0)
	_add_box(self, Vector3(0, -0.18, 0), Vector3(310, 0.3, 310), ground_material, true)


func _build_city() -> void:
	var asphalt := _mat(Color(0.105, 0.12, 0.14), 0.95)
	var sidewalk := _mat(Color(0.48, 0.51, 0.52), 0.95)
	var lane_white := _mat(Color(0.88, 0.86, 0.72), 0.8)
	var grass := _mat(Color(0.23, 0.39, 0.24), 1.0)

	for z in range(-120, 121, 40):
		_add_box(self, Vector3(0, 0.015, float(z)), Vector3(275, 0.08, 11.5), asphalt)
		_add_box(self, Vector3(0, 0.07, float(z) - 6.6), Vector3(275, 0.18, 2.0), sidewalk)
		_add_box(self, Vector3(0, 0.07, float(z) + 6.6), Vector3(275, 0.18, 2.0), sidewalk)
		for x in range(-126, 127, 16):
			_add_box(self, Vector3(float(x), 0.067, float(z)), Vector3(5.2, 0.018, 0.16), lane_white)

	for x in range(-120, 121, 40):
		_add_box(self, Vector3(float(x), 0.02, 0), Vector3(11.5, 0.08, 275), asphalt)
		_add_box(self, Vector3(float(x) - 6.6, 0.07, 0), Vector3(2.0, 0.18, 275), sidewalk)
		_add_box(self, Vector3(float(x) + 6.6, 0.07, 0), Vector3(2.0, 0.18, 275), sidewalk)
		for z in range(-126, 127, 16):
			_add_box(self, Vector3(float(x), 0.072, float(z)), Vector3(0.16, 0.018, 5.2), lane_white)

	var building_colors: Array[Color] = [
		Color(0.68, 0.72, 0.75), Color(0.73, 0.66, 0.55), Color(0.48, 0.58, 0.65),
		Color(0.78, 0.76, 0.68), Color(0.52, 0.57, 0.61), Color(0.65, 0.56, 0.48)
	]
	var glass := _mat(Color(0.12, 0.24, 0.31), 0.22, 0.35)
	var trim := _mat(Color(0.22, 0.25, 0.27), 0.8)

	for bx in range(-100, 101, 40):
		for bz in range(-100, 101, 40):
			var width := rng.randf_range(12.0, 18.0)
			var depth := rng.randf_range(12.0, 18.0)
			var height := rng.randf_range(12.0, 34.0)
			var base_x := float(bx) + rng.randf_range(-4.0, 4.0)
			var base_z := float(bz) + rng.randf_range(-4.0, 4.0)
			var building_mat := _mat(building_colors[rng.randi_range(0, building_colors.size() - 1)], 0.9)
			_add_box(self, Vector3(base_x, height * 0.5, base_z), Vector3(width, height, depth), building_mat, true)
			_add_box(self, Vector3(base_x, height + 0.2, base_z), Vector3(width + 0.3, 0.35, depth + 0.3), trim)
			var floors := maxi(2, int(height / 4.0))
			for floor_index in range(floors):
				var wy := 2.0 + float(floor_index) * 3.7
				if wy > height - 1.0:
					continue
				for side in [-1.0, 1.0]:
					for col in range(2):
						var wx := base_x + (float(col) - 0.5) * width * 0.42
						var wz: float = base_z + float(side) * (depth * 0.5 + 0.035)
						_add_box(self, Vector3(wx, wy, wz), Vector3(width * 0.25, 1.35, 0.07), glass)
				for side_x in [-1.0, 1.0]:
					var sx: float = base_x + float(side_x) * (width * 0.5 + 0.035)
					_add_box(self, Vector3(sx, wy, base_z), Vector3(0.07, 1.35, depth * 0.24), glass)

	for i in range(24):
		var tx := rng.randf_range(-125.0, 125.0)
		var tz := rng.randf_range(-125.0, 125.0)
		if absf(fposmod(tx + 20.0, 40.0) - 20.0) < 10.0 or absf(fposmod(tz + 20.0, 40.0) - 20.0) < 10.0:
			continue
		_add_tree(Vector3(tx, 0, tz))


func _add_tree(at: Vector3) -> void:
	var trunk_mat := _mat(Color(0.27, 0.18, 0.11), 1.0)
	var leaves_mat := _mat(Color(0.13, 0.31, 0.17), 1.0)
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.18
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 2.5
	trunk.mesh = trunk_mesh
	trunk.material_override = trunk_mat
	trunk.position = at + Vector3(0, 1.25, 0)
	add_child(trunk)
	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.15
	crown_mesh.height = 2.1
	crown.mesh = crown_mesh
	crown.material_override = leaves_mat
	crown.position = at + Vector3(0, 3.0, 0)
	add_child(crown)


func _build_car() -> void:
	car = CharacterBody3D.new()
	car.name = "PlayerCar"
	car.position = Vector3(0, 0.95, 34)
	car.floor_snap_length = 0.45
	car.floor_max_angle = deg_to_rad(50.0)

	var collision := CollisionShape3D.new()
	var collision_box := BoxShape3D.new()
	collision_box.size = Vector3(1.92, 1.12, 4.25)
	collision.shape = collision_box
	car.add_child(collision)
	add_child(car)

	var red := _mat(Color(0.72, 0.055, 0.045), 0.32, 0.45)
	var dark := _mat(Color(0.035, 0.045, 0.06), 0.75)
	var glass := _mat(Color(0.035, 0.13, 0.19), 0.16, 0.55)
	var silver := _mat(Color(0.58, 0.63, 0.68), 0.25, 0.7)
	var lamp := _mat(Color(0.95, 0.91, 0.72), 0.18, 0.25)
	var tail := _mat(Color(0.85, 0.025, 0.02), 0.22, 0.25)
	var visual := Node3D.new()
	visual.name = "CarVisual"
	car.add_child(visual)

	_add_box(visual, Vector3(0, -0.08, 0), Vector3(1.92, 0.62, 4.2), red)
	_add_box(visual, Vector3(0, 0.43, 0.18), Vector3(1.48, 0.76, 2.05), red)
	_add_box(visual, Vector3(0, 0.48, -0.83), Vector3(1.34, 0.45, 0.09), glass)
	_add_box(visual, Vector3(0, 0.48, 1.18), Vector3(1.28, 0.43, 0.08), glass)
	_add_box(visual, Vector3(-0.76, 0.48, 0.16), Vector3(0.07, 0.42, 1.65), glass)
	_add_box(visual, Vector3(0.76, 0.48, 0.16), Vector3(0.07, 0.42, 1.65), glass)
	_add_box(visual, Vector3(0, -0.32, -2.08), Vector3(1.94, 0.22, 0.18), dark)
	_add_box(visual, Vector3(0, -0.32, 2.08), Vector3(1.94, 0.22, 0.18), dark)
	_add_box(visual, Vector3(-0.62, 0.02, -2.17), Vector3(0.42, 0.18, 0.08), lamp)
	_add_box(visual, Vector3(0.62, 0.02, -2.17), Vector3(0.42, 0.18, 0.08), lamp)
	_add_box(visual, Vector3(-0.62, 0.02, 2.17), Vector3(0.42, 0.18, 0.08), tail)
	_add_box(visual, Vector3(0.62, 0.02, 2.17), Vector3(0.42, 0.18, 0.08), tail)
	_add_box(visual, Vector3(0, -0.4, -1.25), Vector3(1.25, 0.08, 0.46), silver)

	var tire_mesh := CylinderMesh.new()
	tire_mesh.top_radius = 0.43
	tire_mesh.bottom_radius = 0.43
	tire_mesh.height = 0.27
	tire_mesh.radial_segments = 24
	var wheel_positions: Array[Vector3] = [
		Vector3(-0.98, -0.36, -1.35), Vector3(0.98, -0.36, -1.35),
		Vector3(-0.98, -0.36, 1.35), Vector3(0.98, -0.36, 1.35)
	]
	for wheel_pos in wheel_positions:
		var wheel := MeshInstance3D.new()
		wheel.mesh = tire_mesh
		wheel.material_override = dark
		wheel.position = wheel_pos
		wheel.rotation_degrees.z = 90.0
		visual.add_child(wheel)
		wheel_nodes.append(wheel)
		var hub := MeshInstance3D.new()
		var hub_mesh := CylinderMesh.new()
		hub_mesh.top_radius = 0.19
		hub_mesh.bottom_radius = 0.19
		hub_mesh.height = 0.285
		hub_mesh.radial_segments = 16
		hub.mesh = hub_mesh
		hub.material_override = silver
		hub.position = wheel_pos
		hub.rotation_degrees.z = 90.0
		visual.add_child(hub)

	camera_3d = Camera3D.new()
	camera_3d.fov = 72.0
	camera_3d.current = true
	add_child(camera_3d)
	camera_3d.global_position = car.global_position + Vector3(0, 4.5, 8.5)
	camera_3d.look_at(car.global_position, Vector3.UP)


func _build_checkpoint() -> void:
	if active_checkpoint != null:
		active_checkpoint.queue_free()
	active_checkpoint = Node3D.new()
	active_checkpoint.name = "MissionCheckpoint"
	add_child(active_checkpoint)
	active_checkpoint.global_position = checkpoint_positions[checkpoint_index]
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.0
	torus.outer_radius = 2.35
	torus.rings = 12
	torus.ring_segments = 32
	ring.mesh = torus
	var glow := _mat(Color(1.0, 0.69, 0.13), 0.25, 0.3)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.45, 0.04)
	ring.material_override = glow
	active_checkpoint.add_child(ring)
	var beacon := MeshInstance3D.new()
	var beacon_mesh := CylinderMesh.new()
	beacon_mesh.top_radius = 0.035
	beacon_mesh.bottom_radius = 0.035
	beacon_mesh.height = 1.2
	beacon.mesh = beacon_mesh
	beacon.material_override = glow
	beacon.position.y = 1.3
	active_checkpoint.add_child(beacon)


func _collect_checkpoint() -> void:
	collected += 1
	cash += 500
	if cash_label != null:
		cash_label.text = "$ %d" % cash
	if collected >= checkpoint_positions.size():
		collected = 0
		cash += 2500
		checkpoint_index = 0
	else:
		checkpoint_index = collected
	_build_checkpoint()
	if mission_label != null:
		mission_label.text = "CHECKPOINT %d / %d  •  REWARD +$500" % [collected + 1, checkpoint_positions.size()]


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var title := Label.new()
	title.text = "3D DRIVE  /  CITY RUN"
	title.position = Vector2(28, 18)
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	root.add_child(title)

	mission_label = Label.new()
	mission_label.text = "CHECKPOINT 1 / %d  •  DRIVE THROUGH THE GOLD RING" % checkpoint_positions.size()
	mission_label.position = Vector2(30, 60)
	mission_label.add_theme_font_size_override("font_size", 17)
	mission_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.39))
	root.add_child(mission_label)

	speed_label = Label.new()
	speed_label.text = "000  KM/H"
	speed_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	speed_label.position = Vector2(-300, 20)
	speed_label.size = Vector2(270, 54)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_font_size_override("font_size", 34)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(speed_label)

	cash_label = Label.new()
	cash_label.text = "$ %d" % cash
	cash_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cash_label.position = Vector2(-180, 72)
	cash_label.size = Vector2(150, 34)
	cash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cash_label.add_theme_font_size_override("font_size", 20)
	cash_label.add_theme_color_override("font_color", Color(0.5, 0.95, 0.65))
	root.add_child(cash_label)

	_make_touch_button(root, "◀", "left", 0.0, 1.0, 0.0, 1.0, 28, -138, 126, -32, Color(0.10, 0.19, 0.28, 0.88))
	_make_touch_button(root, "▶", "right", 0.0, 1.0, 0.0, 1.0, 142, -138, 240, -32, Color(0.10, 0.19, 0.28, 0.88))
	_make_touch_button(root, "BRAKE", "brake", 1.0, 1.0, 1.0, 1.0, -250, -132, -138, -30, Color(0.55, 0.16, 0.12, 0.92))
	_make_touch_button(root, "GAS", "gas", 1.0, 1.0, 1.0, 1.0, -128, -154, -22, -30, Color(0.10, 0.43, 0.25, 0.94))
	_make_touch_button(root, "HANDBRAKE", "handbrake", 0.5, 1.0, 0.5, 1.0, -70, -96, 70, -24, Color(0.17, 0.22, 0.30, 0.84))

	var pause_button := Button.new()
	pause_button.text = "Ⅱ"
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position = Vector2(-68, 122)
	pause_button.size = Vector2(52, 46)
	pause_button.add_theme_font_size_override("font_size", 24)
	pause_button.add_theme_stylebox_override("normal", _button_style(Color(0.12, 0.18, 0.25, 0.88)))
	pause_button.add_theme_color_override("font_color", Color.WHITE)
	pause_button.pressed.connect(_toggle_pause)
	root.add_child(pause_button)


func _make_touch_button(parent: Control, text_value: String, action: String, left_anchor: float, top_anchor: float, right_anchor: float, bottom_anchor: float, x1: float, y1: float, x2: float, y2: float, color: Color) -> void:
	var button := Button.new()
	button.text = text_value
	button.anchor_left = left_anchor
	button.anchor_top = top_anchor
	button.anchor_right = right_anchor
	button.anchor_bottom = bottom_anchor
	button.offset_left = x1
	button.offset_top = y1
	button.offset_right = x2
	button.offset_bottom = y2
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_style(color))
	button.add_theme_stylebox_override("hover", _button_style(color.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", _button_style(color.darkened(0.18)))
	button.button_down.connect(_set_control.bind(action, true))
	button.button_up.connect(_set_control.bind(action, false))
	parent.add_child(button)


func _set_control(action: String, pressed: bool) -> void:
	controls[action] = pressed


func _toggle_pause() -> void:
	paused = not paused
	if mission_label != null:
		mission_label.text = "PAUSED  •  TAP Ⅱ TO CONTINUE" if paused else "CHECKPOINT %d / %d  •  DRIVE!" % [collected + 1, checkpoint_positions.size()]


func _button_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = 18
	style.corner_radius_top_right = 18
	style.corner_radius_bottom_left = 18
	style.corner_radius_bottom_right = 18
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = Color(0.75, 0.85, 0.95, 0.35)
	return style


func _mat(color: Color, roughness: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _add_box(parent: Node3D, at: Vector3, dimensions: Vector3, material: Material, with_collision: bool = false) -> Node3D:
	var holder: Node3D
	if with_collision:
		holder = StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		holder.add_child(collision)
	else:
		holder = Node3D.new()
	holder.position = at

	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	mesh_instance.material_override = material
	holder.add_child(mesh_instance)
	parent.add_child(holder)
	return holder
