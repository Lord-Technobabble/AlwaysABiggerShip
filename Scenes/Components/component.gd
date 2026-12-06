class_name Component
extends Area2D

signal connection_requested(static_connector: Connector,
							non_static_connector: Connector)


signal component_reached_0hp(component: Component)
signal component_detached(component: Component, destroy_comp: bool)

@export var component_stats: ComponentStats

var owner_ship: Ship = null
var ship_coord = Vector2i(0, 0)
var connectors: Dictionary[Vector2i, Connector] = {}
var health: float = 0

var _velocity: Vector2 = Vector2.ZERO
var _rot_speed: float = 0

func use_component_stats():
	if component_stats == null:
		push_error("There are no stats to use, please attach them")
		return
	$ComponentSprite.texture = component_stats.sprite
	health = component_stats.max_health

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	for connector in $Connectors.get_children():
		connectors[connector.connection_coords] = connector
	
	for connector in connectors.values():
		connector.connection_requested.connect(connector_connection_requested) #Try to say that twice :)
	
	use_component_stats()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if owner_ship == null:
		_move(delta)

func _move(delta):
	rotation += _rot_speed * delta
	position += _velocity * delta

func change_connector_static(is_static: bool):
	for connector in connectors.values():
		connector.is_static = is_static

func change_all_connectors_active(active: bool):
	for connector: Connector in connectors.values():
		connector.is_active = active

#Got help from Gemini bug fixing this
func attach_to_ship(ship: Ship) -> bool:
	$AttachSound.play()
	if owner_ship != null:
		return false
	owner_ship = ship
	change_connector_static(true)
	if component_stats == null:
		push_error("Trying to attach a component without stats")
	else:
		component_stats.attach_to_ship(owner_ship)
	return true

func detach_from_ship():
	if owner_ship == null:
		push_warning("Component is not attached to ship, so cannot remove")
		return
	
	change_connector_static(false)
	
	if component_stats == null:
		push_error("Trying to attach a component without stats")
	
	else:
		component_stats.detach_from_ship(owner_ship)
	owner_ship = null
	_randomize_movement()
	$ReactivationTimer.start()
	
	#More spaghetti yipee
	for group in get_groups():
		remove_from_group(group)

func connector_connection_requested(sc: Connector, nsc: Connector):
	connection_requested.emit(sc, nsc)

func get_hit(damage: float):
	health -= damage
	var health_percent = health / component_stats.max_health
	$ComponentSprite.self_modulate = Color(health_percent, health_percent, health_percent)
	if health <= 0:
		_get_destroyed()

func should_be_destroyed() -> bool:
	return randf() <= component_stats.detach_destruction_chance

var is_destroyed = false

func _get_destroyed():
	if is_destroyed:
		return
		
	is_destroyed = true
	component_reached_0hp.emit(self)

func _randomize_movement():
	var speed = randf() * 200
	var vel_rot = randf() * 2 * PI
	_velocity = (Vector2.RIGHT * speed).rotated(vel_rot)
	
	_rot_speed = randf() * PI

func _on_reactivation_timer_timeout() -> void:
	change_connector_static(false)
	change_all_connectors_active(true)
