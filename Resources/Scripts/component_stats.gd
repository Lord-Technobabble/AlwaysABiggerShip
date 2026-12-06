class_name ComponentStats
extends Resource

@export var max_health: int = 100
@export var weight: int = 1
#Chance that the component will be destroyed on detach
@export var detach_destruction_chance: float = 0.5
@export var sprite: Texture2D

func attach_to_ship(ship: Ship):
	ship.weight += weight

func detach_from_ship(ship: Ship):
	ship.weight -= weight
