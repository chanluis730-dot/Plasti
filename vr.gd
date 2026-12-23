extends Node3D
# Modo VR (Quest o PC con OpenXR).

var origin := XROrigin3D.new()
var cam := XRCamera3D.new()
var left := XRController3D.new()
var right := XRController3D.new()
var label := Label3D.new()
var turn := 0.0
var turned := false

func _ready() -> void:
	add_child(origin)
	origin.add_child(cam)
	left.tracker = "left_hand"
	right.tracker = "right_hand"
	for c in [left, right]:
		c.pose = "grip"
		origin.add_child(c)
	cam.add_child(label)
	label.position = Vector3(0, 0, -1.6)
	label.pixel_size = 0.0022
	label.modulate = Color.BLACK
	label.outline_modulate = Color.WHITE
	origin.current = true
	cam.current = true
	get_viewport().use_xr = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

func follow(head: Vector3) -> void:
	origin.rotation.y = turn
	origin.global_position = head - origin.global_basis * cam.position

func _grip(c: XRController3D) -> bool:
	return c.get_float("grip") > 0.5 or c.get_float("trigger") > 0.5

func read_input() -> Dictionary:
	var stick := left.get_vector2("primary")
	if stick.length() < 0.15:
		stick = Vector2.ZERO
	var r := right.get_vector2("primary").x
	if absf(r) > 0.7 and not turned:
		turn -= signf(r) * PI / 6
		turned = true
	elif absf(r) < 0.3:
		turned = false
	var yaw := cam.global_basis.get_euler().y
	return {"move": Vector2(stick.x, -stick.y).limit_length(), "yaw": yaw, "pitch": 0.0,
		"jump": right.is_button_pressed("ax_button"), "l": _grip(left), "r": _grip(right),
		"vr": true, "hl": _hand(left), "hr": _hand(right)}

# Posición de la mano respecto al hombro del muñeco
func _hand(c: XRController3D) -> Vector3:
	return ((c.global_position - cam.global_position) * 1.4 + Vector3(0, 0.4, 0)).limit_length(1.4)
