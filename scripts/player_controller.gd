extends CharacterBody3D

@export var walk_speed: float = 4.5
@export var mouse_sensitivity: float = 0.002
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var ray: RayCast3D = $Head/Camera3D/RayCast3D

var controls_enabled: bool = true
var mobile_move: Vector2 = Vector2.ZERO
var sprint_requested: bool = false
var sprint_speed: float = 8.2
var held_item: RigidBody3D
var grab_distance: float = 2.6
var hold_distance: float = 2.0
var mobile_look_sensitivity: float = 0.004

func _ready() -> void:
	mouse_sensitivity = LocaleManager.mouse_sensitivity
	mobile_look_sensitivity = LocaleManager.touch_sensitivity
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and controls_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))
	elif event is InputEventScreenDrag and controls_enabled:
		rotate_y(-event.relative.x * mobile_look_sensitivity)
		head.rotate_x(-event.relative.y * mobile_look_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))
	if event.is_action_pressed("interact") and ray.is_colliding():
		var target: Object = ray.get_collider()
		if target is Node and target.has_meta("station_id"):
			EventBus.station_interacted.emit(str(target.get_meta("station_id")))
		elif target is RigidBody3D:
			try_grab(target)
	elif event.is_action_pressed("grab"):
		if held_item != null:
			release_item()
		elif ray.is_colliding() and ray.get_collider() is RigidBody3D:
			try_grab(ray.get_collider())

func try_grab(item: RigidBody3D) -> void:
	if item == null or not is_instance_valid(item) or not item.is_inside_tree():
		push_warning("Ignoring a grab request for an invalid or detached item")
		return
	if item == held_item:
		release_item()
		return
	if held_item != null:
		release_item()
	held_item = item
	item.freeze = true
	item.set_meta("held", true)
	EventBus.component_picked_up.emit(str(item.get_meta("component_id")))

func release_item() -> void:
	if held_item == null:
		return
	if not is_instance_valid(held_item):
		held_item = null
		return
	held_item.freeze = false
	held_item.set_meta("held", false)
	var forward: Vector3 = -camera.global_transform.basis.z
	held_item.linear_velocity = forward * 2.2
	var component_id: String = str(held_item.get_meta("component_id", ""))
	if component_id.is_empty():
		push_error("Cannot drop a physical item without its component ID")
	else:
		EventBus.component_dropped.emit(component_id, held_item.global_position)
	held_item = null

func try_interact() -> void:
	if held_item != null:
		release_item()
	elif ray.is_colliding():
		var target: Object = ray.get_collider()
		if target is Node and target.has_meta("station_id"):
			EventBus.station_interacted.emit(str(target.get_meta("station_id")))
		elif target is RigidBody3D:
			try_grab(target)

func _physics_process(_delta: float) -> void:
	if held_item != null:
		if not is_instance_valid(held_item):
			held_item = null
		else:
			var hold_point: Vector3 = camera.global_position - camera.global_transform.basis.z * hold_distance
			held_item.global_position = held_item.global_position.lerp(hold_point, clampf(_delta * 16.0, 0.0, 1.0))
			held_item.global_rotation = camera.global_rotation
	if not controls_enabled:
		velocity = Vector3.ZERO
		return
	var input_vector: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	input_vector = input_vector if input_vector != Vector2.ZERO else mobile_move
	var direction: Vector3 = (transform.basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()
	if not is_on_floor():
		velocity.y -= 18.0 * _delta
	else:
		velocity.y = 0.0
	var speed: float = sprint_speed if sprint_requested or Input.is_key_pressed(KEY_SHIFT) else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	move_and_slide()
