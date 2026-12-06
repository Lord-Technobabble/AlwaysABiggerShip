extends Node2D

signal detach_comp(comp: Component)

enum Mode {APPROACH, CIRCLE_CLOCK, CIRCLE_COUNTER}
var _mode_and_fce: Dictionary[Mode, Callable] = {
	Mode.APPROACH: _approach,
	Mode.CIRCLE_CLOCK: _circle,
	Mode.CIRCLE_COUNTER: _circle
}

const CIRCLE_START_DIST = 400
const CIRCLE_DESIRED_DIST = 500

const APPROACH_START_DIST = 700
#used to keep track of all enemies, and their mode
var _enemies: Dictionary[Ship, Mode] = {}
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(_delta: float) -> void:
	_control()

func register_enemy(ship: Ship):
	_enemies[ship] = Mode.APPROACH
	ship.set_target_group("player")
	ship.add_to_group("enemy")
	ship.set_main_tag()
	ship.destroyed.connect(_enemy_destroyed)
	ship.detached_component.connect(_dc)
	
func _control():
	var group = get_tree().get_nodes_in_group("player")
	if group.is_empty():
		return
	
	#this feels like an ugly way to do this, so probably TODO remake
	var player = null
	for x in group:
		if x is Ship:
			player = x
	
	if player == null:
		return
	
	for enemy in _enemies.keys():
		_control_ship(enemy, player)

func _control_ship(enemy: Ship, player: Ship):
	enemy.set_rotation_goal(player.global_position)
	
	_choose_enemy_mode(enemy, player)
	_mode_and_fce[_enemies[enemy]].call(enemy, player)
	
func _choose_enemy_mode(enemy: Ship, player: Ship):
	var distance = enemy.global_position.distance_to(player.global_position)
	
	if distance >= APPROACH_START_DIST:
		_enemies[enemy] = Mode.APPROACH
		return
	
	if distance <= CIRCLE_START_DIST and _enemies[enemy] == Mode.APPROACH:
		_enemies[enemy] = [Mode.CIRCLE_CLOCK, Mode.CIRCLE_COUNTER].pick_random()

func _approach(enemy: Ship, player: Ship):
	enemy.set_heading_goal(player.global_position)
	
func _circle(enemy: Ship, player: Ship):
	var rot_dir = 1
	if _enemies[enemy] == Mode.CIRCLE_CLOCK:
		rot_dir = -1
		
	var ang = player.global_position.angle_to_point(enemy.global_position)
	
	var desired_pos = player.global_position + Vector2.RIGHT.rotated(ang) * CIRCLE_DESIRED_DIST
	desired_pos += Vector2.RIGHT.rotated(ang + PI/2 * rot_dir) * Constants.MAX_SPEED
	
	enemy.set_heading_goal(desired_pos)

func _enemy_destroyed(ship: Ship):
	_enemies.erase(ship)

func _dc(comp):
	detach_comp.emit(comp)
