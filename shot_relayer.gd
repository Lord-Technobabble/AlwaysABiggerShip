extends Node

signal shot(position: Vector2, rotation: float, shot_stats: ShotStats, target_group: String)

func shoot(positon: Vector2, rotation: float, shot_stats: ShotStats, target_group):
	shot.emit(positon, rotation, shot_stats, target_group)
