extends Node2D

var player_ship: Ship = null

#This seems like a very bad way to do it, but it'S the best one I got now
func _add_ship() -> Ship:
	var ship = ShipCreator.create_ship()
	add_child(ship)
	ship.position = $InitialPlayerSpawn.position
	ShipCreator.attach_basic_ship_comps(ship)
	return ship

func spawn_player():
	player_ship = _add_ship()
	player_ship.position = $InitialPlayerSpawn.position
	ShipCreator.attach_basic_ship_comps(player_ship)
	$PlayerController.register_player(player_ship)

func spawn_enemy():
	var enemy = _add_ship()
	enemy.position = $InitialPlayerSpawn.position
	$EnemyController.register_enemy(enemy)
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_player()
	ShotRelayer.shot.connect(_spawn_shot)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _on_enemy_spawn_timer_timeout() -> void:
	spawn_enemy()

func _spawn_shot(position: Vector2, rotation: float, shot_stats: ShotStats, target_group: String):
	var shot = preload("res://Scenes/shot.tscn").instantiate()
	shot.rotation = rotation
	shot.position = position
	shot.shot_stats = shot_stats
	shot.target_group = target_group
	add_child(shot)

func _reparent_component(comp: Component):
	comp.reparent.call_deferred(self)
	if comp is WeaponComponent:
		var wc: WeaponComponent = comp
		wc.set_target_group("")
	
