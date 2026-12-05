extends Area2D

@export var shot_stats: ShotStats = null

var dist_traveled: float = 0
var target_group: String = ""

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if shot_stats == null:
		push_error("There are no shot stats")
	if dist_traveled > shot_stats.range:
		queue_free()
	
	_move(delta)

func _move(delta: float):
	var travel = Vector2.RIGHT.rotated(rotation) * shot_stats.speed * delta
	dist_traveled += travel.length()
	position += travel

func _on_area_entered(area: Area2D) -> void:
	print("YeeHaw")
	if not (area is Component and not area.is_in_group(target_group)):
		return
		
	var comp: Component = area
	comp.get_hit(shot_stats.damage)
	queue_free()
