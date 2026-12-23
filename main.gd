extends Node3D

const PORT := 24565
const DISCOVERY_PORT := 24566
const MAGIC := "PLASTI1"
const PlayerScript := preload("res://player.gd")
const Levels := preload("res://levels.gd")
const Sfx := preload("res://sfx.gd")
const VR := preload("res://vr.gd")
const COLORS := [Color("e8654f"), Color("4f9de8"), Color("68c15a"), Color("e8c24f"), Color("b06ad9"), Color("ef8fc0")]

var players := {}
var boxes: Array[RigidBody3D] = []
var level_root: Node3D
var level := -1
var data: Dictionary
var door: AnimatableBody3D
var button_mesh: MeshInstance3D
var door_open := false
var win_timer := 0
var playing := false
var camera: Camera3D
var vr: Node3D
var sfx: Node
var yaw := 0.0
var pitch := 0.0
var menu: Control
var info: Label
var ip_edit: LineEdit
var lan_button: Button
var lan_ip := ""
var announcer: PacketPeerUDP
var listener: PacketPeerUDP
var test_mode := ""
var frame := 0

func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	_build_world()
	load_level(0)
	_build_ui()
	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		vr = VR.new()
		add_child(vr)
		vr.right.button_pressed.connect(_vr_right)
		vr.left.button_pressed.connect(_vr_left)
		menu.visible = false
	multiplayer.peer_disconnected.connect(_on_left)
	multiplayer.connected_to_server.connect(func(): _start("Conectado"))
	multiplayer.connection_failed.connect(func(): _to_menu("No se pudo conectar"))
	multiplayer.server_disconnected.connect(func(): _to_menu("El anfitrión cerró la partida"))
	_listen()
	for a in OS.get_cmdline_user_args():
		if a == "--host":
			test_mode = "host"
			_host()
		elif a.begins_with("--join="):
			test_mode = "join"
			ip_edit.text = a.substr(7)
			_join()

func _vr_right(button: String) -> void:
	if playing:
		return
	if button == "ax_button":
		_start("Partida local")
	elif button == "by_button":
		_host()

func _vr_left(button: String) -> void:
	if button == "ax_button" and not playing and lan_ip != "":
		ip_edit.text = lan_ip
		_join()
	elif button == "by_button" and playing:
		_respawn()

# ---------- nivel ----------
func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m

func _block(body: PhysicsBody3D, pos: Vector3, size: Vector3, color: Color) -> PhysicsBody3D:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	mesh.material_override = _mat(color)
	body.add_child(mesh)
	body.position = pos
	level_root.add_child(body)
	return body

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a9dcf5")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	sun.shadow_enabled = not OS.has_feature("android")
	sun.light_energy = 0.75
	add_child(sun)
	camera = Camera3D.new()
	camera.position = Vector3(8, 9, 9)
	add_child(camera)
	camera.look_at(Vector3(0, 0, -10))

func load_level(n: int) -> void:
	if level_root:
		remove_child(level_root)
		level_root.queue_free()
	level = n
	data = Levels.LEVELS[n]
	level_root = Node3D.new()
	add_child(level_root)
	boxes.clear()
	door = null
	button_mesh = null
	door_open = false
	win_timer = 0
	for b in data.blocks:
		_block(StaticBody3D.new(), b[0], b[1], Color(b[2]))
	for b in data.boxes:
		var body := RigidBody3D.new()
		body.mass = b[2]
		_block(body, b[0], b[1], Color(b[3]))
		body.set_meta("home", b[0])
		boxes.append(body)
	if data.door != null:
		door = AnimatableBody3D.new()
		_block(door, data.door, Vector3(4, 4, 0.6), Color("7a5cc4"))
	if data.button != null:
		button_mesh = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.9
		c.bottom_radius = 0.9
		c.height = 0.2
		button_mesh.mesh = c
		button_mesh.material_override = _mat(Color("e84545"))
		button_mesh.position = data.button
		level_root.add_child(button_mesh)
	var flag := MeshInstance3D.new()
	var pole := BoxMesh.new()
	pole.size = Vector3(0.15, 3, 0.15)
	flag.mesh = pole
	flag.material_override = _mat(Color("e84545"))
	flag.position = data.goal + Vector3(0, 1.5, 0)
	level_root.add_child(flag)
	var i := 0
	for p in players.values():
		p.spawn = _spawn_point(i)
		p.respawn()
		i += 1

func _spawn_point(i: int) -> Vector3:
	return Vector3(i % 4 * 1.2 - 1.8, 2, 3 - floorf(i / 4.0))

# ---------- menú y red ----------
func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	info = Label.new()
	info.position = Vector2(16, 12)
	info.add_theme_color_override("font_color", Color.BLACK)
	layer.add_child(info)
	menu = CenterContainer.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	var panel := PanelContainer.new()
	menu.add_child(panel)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(360, 0)
	panel.add_child(v)
	var title := Label.new()
	title.text = "PLASTI"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_button(v, "Jugar solo", func(): _start("Partida local"))
	_button(v, "Crear partida", _host)
	lan_button = _button(v, "Buscando partidas en tu red...", func():
		ip_edit.text = lan_ip
		_join())
	lan_button.disabled = true
	ip_edit = LineEdit.new()
	ip_edit.placeholder_text = "IP del anfitrión (por internet)"
	v.add_child(ip_edit)
	_button(v, "Unirse por IP", _join)
	_button(v, "Salir", func(): get_tree().quit())

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func _listen() -> void:
	listener = PacketPeerUDP.new()
	if listener.bind(DISCOVERY_PORT) != OK:
		listener = null

func _host() -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, 7) != OK:
		info.text = "No se pudo abrir el puerto %d" % PORT
		return
	multiplayer.multiplayer_peer = peer
	announcer = PacketPeerUDP.new()
	announcer.set_broadcast_enabled(true)
	announcer.set_dest_address("255.255.255.255", DISCOVERY_PORT)
	var ips := []
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127."):
			ips.append(ip)
	_start("Anfitrión. Tu IP: " + ", ".join(ips))

func _join() -> void:
	var peer := ENetMultiplayerPeer.new()
	var ip := ip_edit.text.strip_edges()
	if ip.is_empty() or peer.create_client(ip, PORT) != OK:
		info.text = "Escribe una IP válida"
		return
	multiplayer.multiplayer_peer = peer
	info.text = "Conectando..."

func _start(msg: String) -> void:
	playing = true
	menu.visible = false
	info.text = msg + "\nWASD mover · Espacio saltar · Clic izq./der. agarrar · R reaparecer · Esc soltar ratón · M menú"
	if not vr:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if multiplayer.is_server():
		load_level(0)
		_add_player(1)

func _to_menu(msg: String) -> void:
	for id in players.keys():
		_on_left(id)
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	announcer = null
	playing = false
	menu.visible = vr == null
	info.text = msg
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _add_player(id: int) -> RigidBody3D:
	var p: RigidBody3D = PlayerScript.new()
	p.setup(COLORS[players.size() % COLORS.size()])
	p.sfx = sfx if id == multiplayer.get_unique_id() else null
	p.spawn = _spawn_point(players.size())
	p.position = p.spawn
	p.freeze = not multiplayer.is_server()
	add_child(p)
	for i in 2:
		p.hands[i] = p.spawn
	players[id] = p
	return p

func _on_left(id: int) -> void:
	if players.has(id):
		players[id].queue_free()
		players.erase(id)

# ---------- juego ----------
func _unhandled_input(e: InputEvent) -> void:
	if not playing:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * 0.003
		pitch = clampf(pitch - e.relative.y * 0.003, -1.3, 1.3)
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_R:
		_respawn()
	elif e is InputEventKey and e.pressed and e.physical_keycode == KEY_M:
		_to_menu("")
	elif e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _respawn() -> void:
	if multiplayer.is_server():
		_respawn_me()
	else:
		_respawn_me.rpc_id(1)

@rpc("any_peer", "reliable")
func _respawn_me() -> void:
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	if players.has(id):
		players[id].respawn()

func _read_input() -> Dictionary:
	if vr:
		return vr.read_input()
	var k := func(key): return 1.0 if Input.is_physical_key_pressed(key) else 0.0
	var move := Vector2(k.call(KEY_D) - k.call(KEY_A), k.call(KEY_S) - k.call(KEY_W)).limit_length()
	var d := {"move": move, "yaw": yaw, "pitch": pitch,
		"jump": Input.is_physical_key_pressed(KEY_SPACE),
		"l": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),
		"r": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT),
		"vr": false, "hl": Vector3.ZERO, "hr": Vector3.ZERO}
	if test_mode == "join":
		d.move = Vector2(0, -1) if frame < 150 else Vector2.ZERO
	return d

@rpc("any_peer", "unreliable_ordered")
func _send_input(d: Dictionary) -> void:
	if not multiplayer.is_server() or not playing:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		_add_player(id)
	# No confiar en lo que llega por la red
	var p = players[id]
	for key in p.input:
		if d.has(key) and typeof(d[key]) == typeof(p.input[key]):
			if (d[key] is Vector2 or d[key] is Vector3) and not d[key].is_finite():
				continue
			if d[key] is float and not is_finite(d[key]):
				continue
			p.input[key] = d[key]
	p.input.move = p.input.move.limit_length()
	p.input.hl = p.input.hl.limit_length(1.4)
	p.input.hr = p.input.hr.limit_length(1.4)

func _physics_process(_delta: float) -> void:
	frame += 1
	_discovery()
	if not playing:
		return
	if multiplayer.is_server():
		if players.has(1):
			players[1].input = _read_input()
		for p in players.values():
			p.simulate()
		_update_level()
		if multiplayer.get_peers().size() > 0 and frame % 2 == 0:
			var ps := []
			for id in players:
				var p = players[id]
				ps.append([id, p.position, p.input.yaw, p.hands[0], p.hands[1]])
			_state.rpc(level, ps, boxes.map(func(b): return b.transform), door_open)
	else:
		_send_input.rpc_id(1, _read_input())
	if test_mode != "" and frame % 60 == 0:
		print(test_mode, " f=", frame, " ", players.keys().map(func(i): return [i, players[i].position.snapped(Vector3.ONE * 0.1)]))

func _discovery() -> void:
	if announcer and frame % 60 == 0:
		announcer.put_packet(MAGIC.to_utf8_buffer())
	if listener and not playing:
		while listener.get_available_packet_count() > 0:
			var packet := listener.get_packet()
			if packet.get_string_from_utf8() == MAGIC:
				lan_ip = listener.get_packet_ip()
				lan_button.text = "Unirse a la partida de " + lan_ip
				lan_button.disabled = false

@rpc("authority", "unreliable_ordered")
func _state(n: int, ps: Array, bx: Array, open: bool) -> void:
	if not playing:
		return
	if n != level:
		load_level(n)
		sfx.play("win")
	var seen := []
	for s in ps:
		seen.append(s[0])
		var p = players.get(s[0])
		if p == null:
			p = _add_player(s[0])
			p.position = s[1]
		p.position = p.position.lerp(s[1], 0.6)
		p.input.yaw = s[2]
		p.hands[0] = s[3]
		p.hands[1] = s[4]
	for id in players.keys():
		if not seen.has(id):
			_on_left(id)
	for i in mini(boxes.size(), bx.size()):
		boxes[i].freeze = true
		boxes[i].transform = bx[i]
	_set_door(open)

func _update_level() -> void:
	if data.button != null:
		var pressed := false
		for b in players.values() + boxes:
			var d: Vector3 = b.position - data.button
			if Vector2(d.x, d.z).length() < 1.2 and d.y > -0.2 and d.y < 1.8:
				pressed = true
		_set_door(pressed)
	for b in boxes:
		if b.position.y < -12:
			b.linear_velocity = Vector3.ZERO
			b.position = b.get_meta("home")
	for p in players.values():
		var c: Vector3 = data.checkpoint
		if p.position.distance_to(c) < 4.0 and p.position.y > c.y - 1.5:
			p.spawn = c
		var g: Vector3 = p.position - data.goal
		if win_timer == 0 and Vector2(g.x, g.z).length() < 2.5 and g.y > 0.0 and g.y < 3.0:
			win_timer = 180
			sfx.play("win")
	if win_timer > 0:
		win_timer -= 1
		if win_timer == 0:
			load_level((level + 1) % Levels.LEVELS.size())

func _set_door(open: bool) -> void:
	if open and not door_open:
		sfx.play("button")
	door_open = open
	if door:
		door.position.y = move_toward(door.position.y, data.door.y + (4.2 if open else 0.0), 0.08)
	if button_mesh:
		button_mesh.scale.y = 0.4 if open else 1.0

func _process(_delta: float) -> void:
	var id := multiplayer.get_unique_id()
	var mine = players.get(id) if playing else null
	if vr:
		var text := ""
		if not playing:
			text = "PLASTI\nA: jugar solo\nB: crear partida\n" + ("X: unirse a " + lan_ip if lan_ip else "Buscando partidas en tu red...")
		elif frame < 600 or win_timer > 0:
			text = data.name
		vr.label.text = text
		if mine:
			mine.body_visual.visible = false
			vr.follow(mine.global_position + Vector3(0, 0.6, 0))
		else:
			vr.follow(Vector3(0, 1.6, 5))
		return
	if not mine:
		return
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, clampf(pitch * 0.6 - 0.25, -1.1, 0.5))
	var target: Vector3 = mine.global_position + Vector3(0, 0.9, 0)
	camera.global_transform = Transform3D(basis, target + basis * Vector3(0, 0, 5.5))
