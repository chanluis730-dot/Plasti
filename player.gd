extends RigidBody3D
# Personaje de plastilina. La física corre solo en el anfitrión.

const SPEED := 5.0
const JUMP := 6.5
const REACH := 1.25

var input := {"move": Vector2.ZERO, "yaw": 0.0, "pitch": 0.0, "jump": false, "l": false, "r": false,
	"vr": false, "hl": Vector3.ZERO, "hr": Vector3.ZERO}
var hands: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var grabs: Array = [null, null]  # {body, local}
var spawn := Vector3(0, 2, 0)
var body_visual: Node3D
var arm_meshes: Array[MeshInstance3D] = []
var hand_meshes: Array[MeshInstance3D] = []
var t := 0.0
var last_pos := Vector3.ZERO
var sfx: Node
var feet: Array[MeshInstance3D] = []
var coyote := 0
var squash := 0.0

func setup(color: Color) -> void:
	mass = 8.0
	lock_rotation = true
	can_sleep = false
	continuous_cd = true
	var mat := PhysicsMaterial.new()
	mat.friction = 0.0
	physics_material_override = mat
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.5
	col.shape = cap
	add_child(col)
	var clay := StandardMaterial3D.new()
	clay.albedo_color = color
	clay.roughness = 0.95
	body_visual = Node3D.new()
	add_child(body_visual)
	_ball(body_visual, Vector3(0, -0.2, 0), 0.42, clay)
	_ball(body_visual, Vector3(0, 0.12, 0), 0.38, clay)
	_ball(body_visual, Vector3(0, 0.55, 0), 0.34, clay)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.05, 0.05, 0.05)
	for x in [-0.12, 0.12]:
		_ball(body_visual, Vector3(x, 0.62, -0.31), 0.06, black)
	for x in [-0.18, 0.18]:
		feet.append(_ball(body_visual, Vector3(x, -0.6, 0), 0.17, clay))
	for i in 2:
		var arm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.11
		cyl.bottom_radius = 0.11
		cyl.height = 1.0
		arm.mesh = cyl
		arm.material_override = clay
		arm.top_level = true
		add_child(arm)
		arm_meshes.append(arm)
		var h := _ball(self, Vector3.ZERO, 0.17, clay)
		h.top_level = true
		hand_meshes.append(h)

func _ball(parent: Node, pos: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2
	m.mesh = s
	m.material_override = mat
	m.position = pos
	parent.add_child(m)
	return m

func _shoulder(i: int) -> Vector3:
	var side := -0.36 if i == 0 else 0.36
	return global_position + Basis(Vector3.UP, input.yaw) * Vector3(side, 0.25, 0)

func _aim() -> Vector3:
	return Basis(Vector3.UP, input.yaw) * Basis(Vector3.RIGHT, input.pitch) * Vector3.FORWARD

func _grounded() -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * 0.95)
	q.exclude = [get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func simulate() -> void:
	var grounded := _grounded()
	var hanging := false
	for i in 2:
		var held: bool = input.l if i == 0 else input.r
		var rest := global_position + Basis(Vector3.UP, input.yaw) * Vector3(-0.55 if i == 0 else 0.55, -0.25, 0)
		if not held:
			grabs[i] = null
			hands[i] = hands[i].lerp(rest, 0.35)
			continue
		var offset: Vector3 = (input.hl if i == 0 else input.hr) if input.vr else _aim() * REACH
		var want := _shoulder(i) + offset
		if grabs[i] == null:
			hands[i] = hands[i].lerp(want, 0.35)
			_try_grab(i)
		if grabs[i] != null:
			var b: Node3D = grabs[i].body
			var anchor: Vector3 = b.to_global(grabs[i].local)
			hands[i] = anchor
			# El cuerpo intenta quedar a un brazo de distancia del agarre:
			# mirar hacia abajo colgado te sube.
			var err := anchor - want
			var force := (err.limit_length(1.2) * 420.0 - linear_velocity * 25.0)
			if b is RigidBody3D:
				force = force.limit_length(160.0)
				b.apply_force(-force, anchor - b.global_position)
				b.sleeping = false
			else:
				hanging = true
				force.y = maxf(force.y, 0.0) + mass * 4.9
			apply_central_force(force)
			if anchor.distance_to(_shoulder(i)) > REACH * 2.2:
				grabs[i] = null
	var dir := Basis(Vector3.UP, input.yaw) * Vector3(input.move.x, 0, input.move.y)
	if not hanging:
		var diff := dir * SPEED - Vector3(linear_velocity.x, 0, linear_velocity.z)
		apply_central_force(diff * mass * (10.0 if grounded else 2.0))
	coyote = 8 if grounded else maxi(coyote - 1, 0)
	if input.jump and coyote > 0 and not hanging and linear_velocity.y < 1.0:
		coyote = 0
		linear_velocity.y = JUMP
		if sfx:
			sfx.play("jump")
	if hanging:
		linear_velocity.y = minf(linear_velocity.y, 3.0)
	if global_position.y < -12.0:
		respawn()

func _try_grab(i: int) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.22
	q.shape = s
	q.transform = Transform3D(Basis(), hands[i])
	q.exclude = [get_rid()]
	var hits := get_world_3d().direct_space_state.intersect_shape(q, 1)
	if hits.size() > 0:
		var b: Node3D = hits[0].collider
		grabs[i] = {"body": b, "local": b.to_local(hands[i])}
		if sfx:
			sfx.play("grab")

func respawn() -> void:
	grabs = [null, null]
	linear_velocity = Vector3.ZERO
	global_position = spawn

func _process(delta: float) -> void:
	# Bamboleo y brazos (se ve igual en anfitrión y clientes)
	var v := (global_position - last_pos) / maxf(delta, 0.001)
	last_pos = global_position
	var speed := Vector2(v.x, v.z).length()
	t += delta * (3.0 + speed * 2.0)
	body_visual.rotation.y = lerp_angle(body_visual.rotation.y, input.yaw, 0.3)
	body_visual.rotation.z = sin(t) * 0.03 * (1.0 + speed)
	if v.y < -4.0:
		squash = 0.25
	squash = move_toward(squash, 0.0, delta)
	var s := squash if absf(v.y) < 1.0 else 0.0
	body_visual.scale = Vector3(1.0 + s, 1.0 - s, 1.0 + s)
	for i in feet.size():
		feet[i].position.z = sin(t * 2.0 + i * PI) * 0.18 * minf(speed / 3.0, 1.0)
	for i in 2:
		var a := _shoulder(i)
		var d := hands[i] - a
		var length := maxf(d.length(), 0.01)
		var up := d / length
		var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
		arm_meshes[i].global_transform = Transform3D(Basis(side, up * length, side.cross(up)), a + d * 0.5)
		hand_meshes[i].global_position = hands[i]
