class_name Ship
extends Node2D

@export var starting_core_scene: PackedScene

signal destroyed(ship: Ship)
signal detached_component(component: Component)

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
var enemy_tag: String = ""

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
	if rot_dif < 0:
		rot_speed *= -1

	rotation += rot_speed

#Gemini generated speed error calculation
func thrust(delta: float) -> void:
	# 1. Estimate how long it takes to brake from current speed
	var min_thrust: float = min(thrust_info.to_fore, thrust_info.to_aft, thrust_info.to_port, thrust_info.to_starboard)
	var max_decel := maxf(min_thrust / float(weight), 1.0)
	var braking_time := speed.length() / max_decel

	# 2. Predict where we'll stop if we start braking now (kinematics: d = v * t / 2)
	var predicted_stop_pos = global_position + speed * maxf(delta, braking_time * 0.5)
	var position_error = _head_towards - predicted_stop_pos

	# 3. Convert position_error into a desired velocity, then into speed_error
	var desired_velocity := (position_error / delta).limit_length(Constants.MAX_SPEED)
	var speed_error = desired_velocity - speed

	# 4. Required force to close `speed_error` this frame, rotated into ship-local space
	var desired_accel = speed_error / delta
	var local_force := desired_accel.rotated(-rotation) * float(weight)

	# 5. Map local force to 0.0 - 1.0 thruster throttles
	var throttle := ThrustInfo.new(0.0)
	if local_force.x > 0.0 and thrust_info.to_fore > 0.0:
		throttle.to_fore = clampf(local_force.x / thrust_info.to_fore, 0.0, 1.0)
	elif local_force.x < 0.0 and thrust_info.to_aft > 0.0:
		throttle.to_aft = clampf(-local_force.x / thrust_info.to_aft, 0.0, 1.0)

	if local_force.y > 0.0 and thrust_info.to_starboard > 0.0:
		throttle.to_starboard = clampf(local_force.y / thrust_info.to_starboard, 0.0, 1.0)
	elif local_force.y < 0.0 and thrust_info.to_port > 0.0:
		throttle.to_port = clampf(-local_force.y / thrust_info.to_port, 0.0, 1.0)

	# 6. Apply thrust
	throttle.mul(thrust_info)
	var acc := throttle.get_total_thrust().rotated(rotation) / float(weight)
	speed = (speed + acc * delta).limit_length(Constants.MAX_SPEED)

	# 7. Snap cleanly when within 1 frame of stopping on the goal
	if (_head_towards - global_position).length() <= speed.length() * delta and speed_error.length() * delta <= acc.length() * delta:
		global_position = _head_towards
		speed = Vector2.ZERO
		return

	position += speed * delta
#End of gemini generated

func attach_core(core: Component):
	add_child(core)
	attach_component(core, Vector2i(0,
	 0))

# Updates all ship values to be in line with the attached component
func attach_component(component: Component, coords: Vector2i, new_rotation: float = 0):
	if has_component_at(coords):
		return
	if not component.attach_to_ship(self):
		return
	
	#Again, a very ugly piece of code, TODO, make this better
	if component is WeaponComponent:
		var wc: WeaponComponent = component
		wc.set_target_group(enemy_tag)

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
	_set_comp_groups(component)
	component.component_reached_0hp.connect(_on_comp_0hp)
	
func update_connectors_around(coords: Vector2i):
	#We look if there's something on the coords and update the surrounding components connectors accordingly
	var coords_comp: Component = null
	if components_map.has_a(coords):
		coords_comp = components_map.get_b(coords)
		#Some tasty spaghetti
		if not is_instance_valid(coords_comp):
			coords_comp = null
	var directions: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	
	for dir in directions:
		if !components_map.has_a(coords + dir):
			continue
		
		var comp = components_map.get_b(coords + dir)
		
		if not is_instance_valid(comp):
			continue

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

func set_target_group(group: String):
	enemy_tag = group
	for weapon in _get_weapons():
		weapon.set_target_group(enemy_tag)

func _get_weapons() -> Array[WeaponComponent]:
	var comps = components_map.get_bs()
	var weapons: Array[WeaponComponent] = []
	
	for comp in comps:
		if comp is WeaponComponent:
			weapons.append(comp)
	
	return weapons

func set_main_tag():
	var comps = components_map.get_bs()
	var groups = get_groups()
	for comp in comps:
		_set_comp_groups(comp)

func _set_comp_groups(comp: Component):
	var groups = get_groups()
	for group in groups:
		comp.add_to_group(group)

func _on_comp_0hp(comp: Component):
	comp.detach_from_ship()
	var coords = components_map.get_a(comp)
	components_map.erase_a(coords)
	
	if coords == Vector2i.ZERO:
		_ship_destroyed()
		return

	update_connectors_around(coords)
	_detach_uncconnected()
	comp.queue_free()

func _detach_uncconnected():
	var all_coords = components_map.get_as()
	var coord_is_connected = {}
	
	for coord in all_coords:
		coord_is_connected[coord] = false
	
	var queue = [Vector2i(0, 0)]
	coord_is_connected[Vector2i(0, 0)] = true
	
	while not queue.is_empty():
		var next = queue.pop_back()
		var dirs = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
		for dir in dirs:
			var neighbor_coord = next + dir
			if components_map.has_a(neighbor_coord) and not coord_is_connected[neighbor_coord]:
				coord_is_connected[neighbor_coord] = true
				queue.append(neighbor_coord)
	
	var unconnected_coords = []
	for coord in all_coords:
		if not coord_is_connected[coord]:
			unconnected_coords.append(coord)
	
	_detach_coords(unconnected_coords)

func _detach_coords(coords):
	coords = coords.duplicate() #Got this from Gemini, to not change the list under my own hands
	for coord in coords:
		var raw_comp = components_map.get_b(coord)
		if not is_instance_valid(raw_comp):
			continue
		
		var comp: Component = raw_comp
		
		components_map.erase_a(coord)
		update_connectors_around(coord)
		
		var should_destroy = comp.should_be_destroyed()
		comp.detach_from_ship()
		comp.connection_requested.disconnect(component_connection_requested)
		comp.component_reached_0hp.disconnect(_on_comp_0hp)
		if should_destroy:
			comp.queue_free()
		else:
			comp.reparent(get_parent())
			detached_component.emit(comp)

func _on_component_detached(comp: Component, destroy: bool):
	comp.detach_from_ship()
	var coords = components_map.get_a(comp)
	components_map.erase_a(coords)
	if destroy:
		comp.queue_free()

func _ship_destroyed():
	destroyed.emit(self)
	var coords = components_map.get_as()
	_detach_coords(coords)
	queue_free.call_deferred() #Defferal suggested by gemini
