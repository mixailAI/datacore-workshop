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

func _ready() -> void:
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
	if event.is_action_pressed("interact") and ray.is_colliding():
		var target: Object = ray.get_collider()
		if target is Node and target.has_meta("station_id"):
			EventBus.station_interacted.emit(str(target.get_meta("station_id")))

func _physics_process(_delta: float) -> void:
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
