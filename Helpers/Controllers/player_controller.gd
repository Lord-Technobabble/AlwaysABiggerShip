extends Node2D

signal detach_comp(comp: Component)

var player: Ship = null
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	_control()

func _control():
	if player == null:
		return
	_handle_rotation()
	_handle_thrust()
	
func _handle_rotation():
	var desired_rot = Vector2.ZERO
	if Input.is_action_pressed("rotate_to_port"):
		desired_rot += Vector2.UP
	
	if Input.is_action_pressed("rotate_to_starboard"):
		desired_rot += Vector2.DOWN
	
	if desired_rot == Vector2.ZERO:
		player.stop_rotation()
		return
	
	desired_rot = desired_rot.rotated(player.global_rotation)
	desired_rot *= Constants.MAX_SPEED
	var goal = desired_rot + player.global_position
	player.set_rotation_goal(goal)

func _handle_thrust():
	var desired_thrust = Vector2.ZERO
	
	if Input.is_action_pressed("go_aft"):
		desired_thrust += Vector2.LEFT
	
	if Input.is_action_pressed("go_fore"):
		desired_thrust += Vector2.RIGHT
	
	if Input.is_action_pressed("go_port"):
		desired_thrust += Vector2.UP
	
	if Input.is_action_pressed("go_starboard"):
		desired_thrust += Vector2.DOWN
	
	#Put the position so far, we cannot ever reach it
	desired_thrust = desired_thrust.rotated(player.global_rotation)
	desired_thrust *= Constants.MAX_SPEED * 5
	var goal = desired_thrust + player.global_position
	player.set_heading_goal(goal)

func register_player(player_ship: Ship):
	player = player_ship
	player.add_to_group("player")
	player.set_main_tag()
	player.set_target_group("enemy")
	player.destroyed.connect(_player_destroyed)
	player.detached_component.connect(_dc)
	
	var camera = preload("res://Scenes/zoomable_camera.tscn").instantiate()
	player.add_child(camera)	

func _player_destroyed():
	player = null

func _dc(comp):
	detach_comp.emit(comp)
