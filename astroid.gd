class_name Asteroid2
extends Area2D

signal asteroid_hit(ball: BasicBall)

@export var lifetime: float = 15.0 # how long asteroid stays before auto-disappearing

func _ready():
	add_to_group("asteroids")
	body_entered.connect(_on_body_entered)
	# Remove asteroid automatically if not hit after lifetime
	if lifetime > 0:
		await get_tree().create_timer(lifetime).timeout
		if is_instance_valid(self):
			queue_free()

func _on_body_entered(body: Node2D) -> void:
	if body is BasicBall:
		asteroid_hit.emit(body)  # tell GameLogic which ball hit it
		queue_free()             # asteroid disappears once hit
