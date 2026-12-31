extends Node3D

const SPEED := 5.0
const MAG := 30
const BOTS := 4

var player: CharacterBody3D
var cam: Camera3D
var bots: Array = []
var hp := 100
var ammo := MAG
var wins := 0
var losses := 0
var cooldown := 0.0
var reloading := 0.0
var restart := 0.0

var move_id := -1
var look_id := -1
var fire_id := -1
var move_origin := Vector2.ZERO
var move_vec := Vector2.ZERO
var pitch := 0.0

var info: Label
var banner: Label
var fire_btn: ColorRect
var reload_btn: ColorRect

func _ready() -> void:
	_build_world()
	_build_player()
	_build_ui()
	_new_round()

func _box(pos: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	body.add_child(mesh)
	add_child(body)

func _build_world() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.7, 0.85)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	add_child(env)
	_box(Vector3(0, -0.5, 0), Vector3(30, 1, 40), Color(0.45, 0.4, 0.33))
	var wall := Color(0.62, 0.55, 0.42)
	for x in [-15.0, 15.0]:
		_box(Vector3(x, 2, 0), Vector3(1, 4, 40), wall)
	for z in [-20.0, 20.0]:
		_box(Vector3(0, 2, z), Vector3(30, 4, 1), wall)
	_box(Vector3(-6, 1.5, 0), Vector3(1, 3, 14), wall)
	_box(Vector3(6, 1.5, 0), Vector3(1, 3, 14), wall)
	for p in [Vector3(0, 1, 3), Vector3(-10, 1, -6), Vector3(10, 1, 7), Vector3(2, 1, -10), Vector3(-10, 1, 9)]:
		_box(p, Vector3(2.5, 2, 2), Color(0.35, 0.27, 0.18))

func _capsule_body(color: Color, visible_mesh: bool) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.4
	shape.shape.height = 1.8
	shape.position.y = 0.9
	body.add_child(shape)
	if visible_mesh:
		var mesh := MeshInstance3D.new()
		mesh.mesh = CapsuleMesh.new()
		mesh.mesh.radius = 0.4
		mesh.mesh.height = 1.8
		mesh.position.y = 0.9
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mesh.material_override = mat
		body.add_child(mesh)
	add_child(body)
	return body

func _build_player() -> void:
	player = _capsule_body(Color.BLUE, false)
	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.fov = 75
	player.add_child(cam)
	cam.current = true

func _rect(layer: CanvasLayer, size: Vector2, color: Color, text := "") -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if text != "":
		var l := Label.new()
		l.text = text
		l.size = size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 26)
		r.add_child(l)
	layer.add_child(r)
	return r

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	info = Label.new()
	info.position = Vector2(30, 20)
	info.add_theme_font_size_override("font_size", 30)
	layer.add_child(info)
	banner = Label.new()
	banner.add_theme_font_size_override("font_size", 56)
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.offset_top = 120
	layer.add_child(banner)
	for s in [Vector2(20, 3), Vector2(3, 20)]:
		var c := _rect(layer, s, Color.WHITE)
		c.set_anchors_preset(Control.PRESET_CENTER)
		c.position = get_viewport().get_visible_rect().size / 2 - s / 2
	fire_btn = _rect(layer, Vector2(180, 180), Color(1, 0.3, 0.2, 0.45), "ОГОНЬ")
	reload_btn = _rect(layer, Vector2(140, 90), Color(1, 1, 1, 0.25), "ЗАРЯД")

func _new_round() -> void:
	for b in bots:
		b.node.queue_free()
	bots.clear()
	player.position = Vector3(0, 0, 17)
	player.rotation = Vector3.ZERO
	pitch = 0.0
	cam.rotation = Vector3.ZERO
	hp = 100
	ammo = MAG
	reloading = 0.0
	restart = 0.0
	banner.text = ""
	for i in BOTS:
		var node := _capsule_body(Color(0.8, 0.2, 0.15), true)
		node.position = Vector3(-11 + i * 7.3, 0, -16)
		bots.append({"node": node, "hp": 100, "think": randf_range(0.8, 1.6), "dir": Vector3.BACK})

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if fire_btn.get_global_rect().has_point(event.position):
				fire_id = event.index
			elif reload_btn.get_global_rect().has_point(event.position):
				_reload()
			elif event.position.x < get_viewport().get_visible_rect().size.x * 0.4:
				move_id = event.index
				move_origin = event.position
			else:
				look_id = event.index
		else:
			if event.index == move_id:
				move_id = -1
				move_vec = Vector2.ZERO
			if event.index == look_id:
				look_id = -1
			if event.index == fire_id:
				fire_id = -1
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_vec = ((event.position - move_origin) / 100.0).limit_length(1.0)
		elif event.index == look_id or event.index == fire_id:
			player.rotate_y(-event.relative.x * 0.004)
			pitch = clampf(pitch - event.relative.y * 0.004, -1.4, 1.4)
			cam.rotation.x = pitch

func _reload() -> void:
	if reloading <= 0.0 and ammo < MAG:
		reloading = 2.0

func _ray(from: Vector3, to: Vector3, exclude: RID) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [exclude]
	return get_world_3d().direct_space_state.intersect_ray(q)

func _shoot() -> void:
	ammo -= 1
	cooldown = 0.12
	var from := cam.global_position
	var hit := _ray(from, from - cam.global_transform.basis.z * 100.0, player.get_rid())
	if hit.is_empty():
		return
	for b in bots:
		if hit.collider == b.node:
			var head: bool = hit.position.y - b.node.position.y > 1.4
			b.hp -= 100 if head else 28
			if b.hp <= 0:
				b.node.queue_free()
				bots.erase(b)
			return

func _physics_process(delta: float) -> void:
	info.text = "HP %d   Патроны %s   Счёт %d:%d" % [hp, "..." if reloading > 0 else str(ammo), wins, losses]
	var view := get_viewport().get_visible_rect().size
	fire_btn.position = view - Vector2(230, 230)
	reload_btn.position = view - Vector2(400, 130)
	if restart > 0.0:
		restart -= delta
		if restart <= 0.0:
			_new_round()
		return
	cooldown -= delta
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			ammo = MAG
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var m := move_vec if move_vec != Vector2.ZERO else keys
	player.velocity = player.basis * Vector3(m.x, 0, m.y) * SPEED
	player.move_and_slide()
	if fire_id != -1 or Input.is_action_pressed("ui_accept"):
		if ammo <= 0:
			_reload()
		elif cooldown <= 0.0 and reloading <= 0.0:
			_shoot()
	for b in bots:
		_bot(b, delta)
	if hp <= 0:
		losses += 1
		_end("ПОРАЖЕНИЕ")
	elif bots.is_empty():
		wins += 1
		_end("ПОБЕДА")

func _end(text: String) -> void:
	banner.text = text
	restart = 3.0

func _bot(b: Dictionary, delta: float) -> void:
	var node: CharacterBody3D = b.node
	var eye := node.position + Vector3.UP * 1.5
	var target := player.position + Vector3.UP * 1.2
	var hit := _ray(eye, target, node.get_rid())
	var sees: bool = not hit.is_empty() and hit.collider == player
	b.think -= delta
	if b.think <= 0.0:
		b.think = randf_range(0.5, 1.2)
		if sees:
			if randf() < clampf(1.0 - eye.distance_to(target) / 40.0, 0.15, 0.7):
				hp = max(hp - randi_range(8, 16), 0)
			b.dir = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		else:
			var to := player.position - node.position
			b.dir = Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2))
	node.velocity = b.dir * (1.0 if sees else 2.5)
	node.move_and_slide()
