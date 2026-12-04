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
	player_ship.controller = preload("res://Helpers/PlayerController.tres")
	player_ship.position = $InitialPlayerSpawn.position

func spawn_enemy():
	var enemy = _add_ship()
	pass
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	spawn_player()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
