class_name Ship
extends Node2D

@export var starting_core_scene: PackedScene

var speed = Vector2(0, 0)

#Movement Cutoffs
const ROT_CUTOFF = 0
const SPEED_CUTOFF = 0

#Bimap for easy two way component lookup
#Cause Godot doesn't let me set my own variant type its {Vector2I : Component}
var components_map = BiMap.new()

#Component stats
var weight: float = 0
var thrust_info: ThrustInfo = ThrustInfo.new(0)
var power_generation = 0
var power_drain = 0
var rotation_power = 0
var has_core = false
var enemy_tag = ""

#Both are in global coordinates
var _head_towards: Vector2

var _do_rotate: bool = false
var _rotate_towards: Vector2

func set_heading_goal(goal: Vector2):
	_head_towards = goal

func reset_heading_goal():
	_head_towards = global_position

func set_rotation_goal(goal: Vector2):
	_rotate_towards = goal
	_do_rotate = true

func stop_rotation():
	#Couldn't figure out a better rotation stopping pattern then this
	_do_rotate = false
	_rotate_towards = Vector2(0, 0) #Arbitrary value

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var core = starting_core_scene.instantiate()
	attach_core(core)
	reset_heading_goal()
	stop_rotation()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	move(delta)

func move(delta: float) -> void:
	if weight == 0:
		push_error("Ship weight 0, infinite speed would be achieved")
		return

	#We need to move forward, and only then can we rotate towards the target
	thrust(delta)
	#Otherwise we would be behind on our rotation compared to position
	rot(delta)

func rot(delta: float) -> void:
	if !_do_rotate:
		return
	
	if _rotate_towards == global_position:
		return
		
	#Rotation is flat, there is no ease in/ease out
	#Otherwise it would be unresponsive, and that feels bad
	
	var rotation_goal = global_position.angle_to_point(_rotate_towards)
	var rot_dif = angle_difference(global_rotation, rotation_goal)
	
	var rot_speed = rotation_power / float(weight)
	rot_speed = min(rot_speed, Constants.MAX_ROTATION_SPEED)
	rot_speed *= delta
	
	#We cut off the rotation speed so we don't ever move over our goal
	rot_speed = min(rot_speed, abs(rot_dif))
	
	#Just to make sure we rotate the right way
	print(rot_dif)
	if rot_dif < 0:
		rot_speed *= -1

	rotation += rot_speed

#Gemini generated
#This code I've generated, cause this is a lot of physics, and I'm not so good at that
#But basically it calculates the throttle in such a way, that it goes towards the goal
func thrust(delta: float) -> void:
	var to_target := _head_towards - global_position
	var distance := to_target.length()

	# Safeguard: Check if we can reach the exact point AND come to a full stop this frame
	if _try_snap_to_goal(to_target, distance, delta):
		return

	var use_thrusters := _calculate_thrust_for_goal(to_target, distance, delta)
	use_thrusters.mul(thrust_info)
	
	var total_thrust := use_thrusters.get_total_thrust().rotated(rotation)
	var acc := total_thrust / float(weight)
	
	speed += acc * delta
	speed = speed.limit_length(Constants.MAX_SPEED)
	
	if speed.length() < SPEED_CUTOFF:
		speed = Vector2.ZERO

	position += speed * delta


func _try_snap_to_goal(to_target: Vector2, distance: float, delta: float) -> bool:
	if delta <= 0.0 or weight <= 0:
		return false

	# To land on _head_towards this frame and end at 0 speed:
	# 1. Required velocity this frame is (to_target / delta)
	# 2. Required acceleration to go from current `speed` to (to_target / delta) is:
	var req_vel := to_target / delta
	var req_accel = (req_vel - speed) / delta
	var local_req_force := req_accel.rotated(-rotation) * float(weight)

	# Check if our thrusters on each local axis have enough max force to execute this stop
	var can_stop_x := (local_req_force.x >= 0.0 and local_req_force.x <= thrust_info.to_fore) \
		or (local_req_force.x < 0.0 and -local_req_force.x <= thrust_info.to_aft)
	var can_stop_y := (local_req_force.y >= 0.0 and local_req_force.y <= thrust_info.to_starboard) \
		or (local_req_force.y < 0.0 and -local_req_force.y <= thrust_info.to_port)

	# Also verify we can bleed off the remaining `req_vel` on the very next frame (<= 1 frame stopping distance)
	var stop_force := (-req_vel / delta).rotated(-rotation) * float(weight)
	var can_brake_next_x := (stop_force.x >= 0.0 and stop_force.x <= thrust_info.to_fore) \
		or (stop_force.x < 0.0 and -stop_force.x <= thrust_info.to_aft)
	var can_brake_next_y := (stop_force.y >= 0.0 and stop_force.y <= thrust_info.to_starboard) \
		or (stop_force.y < 0.0 and -stop_force.y <= thrust_info.to_port)

	if can_stop_x and can_stop_y and can_brake_next_x and can_brake_next_y:
		global_position = _head_towards
		speed = Vector2.ZERO
		return true

	return false


func _calculate_thrust_for_goal(to_target: Vector2, distance: float, delta: float) -> ThrustInfo:
	var throttle := ThrustInfo.new(0.0)
	if distance <= 0.001:
		return throttle

	# Directional braking deceleration: check which local thrusters will actually oppose `to_target`
	var local_dir := to_target.normalized().rotated(-rotation)
	var braking_force_x := thrust_info.to_aft if local_dir.x > 0.0 else thrust_info.to_fore
	var braking_force_y := thrust_info.to_port if local_dir.y > 0.0 else thrust_info.to_starboard
	
	# Use the actual directional braking force available (with a 0.85 safety margin so we don't overshoot)
	var effective_braking_force := minf(
		braking_force_x / maxf(absf(local_dir.x), 0.001),
		braking_force_y / maxf(absf(local_dir.y), 0.001)
	) * 0.85
	var max_decel := maxf(effective_braking_force / float(weight), 1.0)
	
	var braking_speed := sqrt(2.0 * max_decel * distance)
	var target_speed := minf(Constants.MAX_SPEED, braking_speed)
	var desired_velocity := to_target.normalized() * target_speed

	var desired_accel = (desired_velocity - speed) / delta
	var local_force := desired_accel.rotated(-rotation) * float(weight)

	if local_force.x > 0.0 and thrust_info.to_fore > 0.0:
		throttle.to_fore = clampf(local_force.x / thrust_info.to_fore, 0.0, 1.0)
	elif local_force.x < 0.0 and thrust_info.to_aft > 0.0:
		throttle.to_aft = clampf(-local_force.x / thrust_info.to_aft, 0.0, 1.0)

	if local_force.y > 0.0 and thrust_info.to_starboard > 0.0:
		throttle.to_starboard = clampf(local_force.y / thrust_info.to_starboard, 0.0, 1.0)
	elif local_force.y < 0.0 and thrust_info.to_port > 0.0:
		throttle.to_port = clampf(-local_force.y / thrust_info.to_port, 0.0, 1.0)

	return throttle
#End of Gemini generated code

func attach_core(core: Component):
	add_child(core)
	attach_component(core, Vector2i(0, 0))

# Updates all ship values to be in line with the attached component
func attach_component(component: Component, coords: Vector2i, new_rotation: float = 0):
	component.attach_to_ship(self)
	
	#Again, a very ugly piece of code, TODO, make this better
	if component is WeaponComponent:
		var wc: WeaponComponent = component
		wc.set_targeting_groups([enemy_tag])

	if component.get_parent() == null:
		add_child(component)
	else:
		component.reparent(self, true)
	
	var new_pos = coords * Constants.COMPONENT_GRID_SIZE
	component.position = new_pos
	

	component.rotation = new_rotation
	
	if has_component_at(coords):
		push_error("Trying to attach a component to a location, that already has one")
	components_map.assign(coords, component)
	
	update_connectors_around(coords)
	component.connection_requested.connect(component_connection_requested)

func update_connectors_around(coords: Vector2i):
	#We look if there's something on the coords and update the surrounding components connectors accordingly
	var coords_comp: Component = components_map.get_b(coords)
	var directions: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	
	for dir in directions:
		if !components_map.has_a(coords + dir):
			continue
		
		var comp: Component = components_map.get_b(coords + dir)
		comp.connectors[-dir].is_occupied = coords_comp != null
		
		if coords_comp != null:
			coords_comp.connectors[dir].is_occupied = true

func component_connection_requested(sc: Connector, nsc: Connector):
	var placement_coords = components_map.get_a(sc.parent) + sc.connection_coords
	
	#TODO handle snapping to the corresponding connector rotation
	var new_rotation = 0
	
	attach_component(nsc.parent, placement_coords, new_rotation)

func get_closest_component(to: Vector2) -> Component:
	#TODO make this correct, for testing, targets the center of the ship
	return components_map.get_b(Vector2i(0, 0))

func has_component_at(coords: Vector2i) -> bool:
	return components_map.has_a(coords)
