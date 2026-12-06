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
	ShipCreator.attach_basic_ship_comps(player_ship)
	$PlayerController.register_player(player_ship)
	player_ship.destroyed.connect(_player_destroyed)

func spawn_enemy():
	var enemy = _add_ship()
	
	var player: Ship = $PlayerController.player
	if player == null:
		return
	
	var player_position = player.global_position
	var vp_size = get_viewport_rect().size
	var spawn_dist = max(vp_size.x, vp_size.y) * (Constants.MAX_ZOOM_OUT + 1)
	var spawn_rot = randf() * 2 * PI
	
	var spawn_pos = player_position + (Vector2.RIGHT.rotated(spawn_rot) * spawn_dist)
	enemy.global_position = spawn_pos
	$EnemyController.register_enemy(enemy)
	
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_player()
	spawn_enemy()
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
	
func _player_destroyed(_ship):
	get_tree().change_scene_to_file("res://Scenes/MainScenes/end_screen.tscn")
	
func _on_score_timeout() -> void:
	Score.amount += 1
