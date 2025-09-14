class_name GameLogic
extends Node

@export_group("Initial score")

## Starting score of the left side player
@export var left_initial_score: int = 0

## Starting score of the right side player
@export var right_initial_score: int = 0

@export_group("Scoring on Left Goal")

## Score when the goal belonging to the left player is reached?
@export var score_on_left_goal_reached: bool = true

## How much to score when the goal at the left is reached?
@export var left_goal_points: int = 1

## Which player should receive the points when the goal at the left is reached?
@export var left_goal_scoring_player: Global.Player = Global.Player.RIGHT

@export_group("Scoring on Right Goal")

## Score when the goal belonging to the right player is reached?
@export var score_on_right_goal_reached: bool = true

## How much to score when the goal at the right is reached?
@export var right_goal_points: int = 1

## Which player should receive the points when the goal at the right is reached?
@export var right_goal_scoring_player: Global.Player = Global.Player.LEFT

@export_group("Scoring on Paddle Touched")

## Score when the ball touches the paddles?
@export var score_on_paddle_touched: bool = false

## How many points for when the ball touches the paddles?
@export var paddle_touched_points: int = 1

## Which player should receive the points when the ball touches the paddles?
@export var paddle_touched_scoring_player: Global.Player = Global.Player.RIGHT

@export_group("Scoring on Obstacles Touched")

## Score when the ball touches an obstacle?
@export var score_on_obstacle_touched: bool = false

## How many points for when the ball touches an obstacle?
@export var obstacle_touched_points: int = 1

## Which player should receive the points when the ball touches an obstacle?
@export var obstacle_touched_scoring_player: Global.Player = Global.Player.RIGHT

@export_group("End Game Condition")

## End the game when a ball scores?
@export var end_on_first_goal_reached: bool = false

## End the game when a ball touches an obstacle?
@export var end_on_first_obstacle_reached: bool = false

@export_group("Ball Properties")

## The ball velocity will be multiplied by this number each time it bounces on a paddle.
@export_range(0.5, 2.0, 0.1) var ball_velocity_multiplier: float = 1.0

## The ball size will be multiplied by this number each time it bounces on a paddle.
@export_range(0.8, 1.2, 0.1) var ball_size_multiplier: float = 1.0

var _last_player_scored: Global.Player = Global.Player.LEFT

@export_range(1.0, 60.0, 1.0, "suffix:s")
var asteroid_spawn_interval: float = 10.0

var AsteroidScene: PackedScene = preload("res://Astroid-pong.tscn")

@export var max_asteroids: int = 2


# Called when the node enters the scene tree for the first time.
func _ready():
	Global.goal_scored.connect(_on_goal_scored)
	await Global.hud_added
	Global.add_score(Global.Player.LEFT, left_initial_score)
	Global.add_score(Global.Player.RIGHT, right_initial_score)
	_spawn_balls()
	
	_spawn_asteroids_loop()


func _spawn_asteroids_loop() -> void:
	while true:
		await get_tree().create_timer(asteroid_spawn_interval).timeout
		_spawn_asteroid()
		
func _spawn_asteroid():
	var asteroid = AsteroidScene.instantiate()
	add_child(asteroid)
		
	var viewport_size = get_viewport().get_visible_rect().size# place asteroid somewhere in the middle area of the playfield
	
	asteroid.position = Vector2(
		randf_range(viewport_size.x * 0.25, viewport_size.x * 0.75),
		randf_range(viewport_size.y * 0.25, viewport_size.y * 0.75)
	)
	# connect asteroid signal to handle duplication
	asteroid.asteroid_hit.connect(_on_asteroid_hit)
	
	if get_tree().get_nodes_in_group("asteroids").size() >= max_asteroids:
		return
	
		
func _on_asteroid_hit(ball: BasicBall):
	if not is_instance_valid(ball):
		return

	# Don't duplicate clones
	if ball.is_clone:
		return

	# Duplicate the ball (single clone only)
	var clone: BasicBall = ball.duplicate() as BasicBall
	if clone == null:
		push_warning("Failed to duplicate ball.")
		return

	# Mark as clone so it won't spawn further clones
	clone.is_clone = true

	# Place clone slightly offset so they don't overlap exactly
	clone.global_position = ball.global_position + Vector2(20, 0)
	clone.linear_velocity = ball.linear_velocity.rotated(randf_range(-0.3, 0.3))

	# Add to scene tree
	add_child(clone)

	# Ensure it's treated as a "ball" by other systems
	if not clone.is_in_group("balls"):
		clone.add_to_group("balls")
	clone.texture = preload("res://assets/textures/balls/basic_ball_5.png")
	# Connect its signals to GameLogic handlers (Godot 4 style)
	clone.touched_paddle.connect(_on_ball_touched_paddle)
	clone.touched_obstacle.connect(_on_ball_touched_obstacle)
	clone.hang.connect(_on_ball_hang)

	# Auto-remove the clone after 10 seconds (safely)
	get_tree().create_timer(10.0).timeout.connect(
		func():
			if is_instance_valid(clone):
				clone.queue_free()
	)

func _spawn_balls(player: Global.Player = Global.Player.LEFT):
	for spawner in get_tree().get_nodes_in_group("ball spawners"):
		_spawn_ball(spawner, player)


func _spawn_ball(spawner, player: Global.Player = Global.Player.LEFT):
	var ball = spawner.spawn()

	# Force the ball to move in the direction corresponding to the provided
	# player. Use Vector2.from_angle to convert ball.initial_direction to a
	# vector, which is convenient for determining its horizontal direction.
	var ball_vector = Vector2.from_angle(ball.initial_direction)
	if player == Global.Player.LEFT and ball_vector.x < 0:
		ball.initial_direction = ball_vector.reflect(Vector2.UP).angle()
	elif player == Global.Player.RIGHT and ball_vector.x > 0:
		ball.initial_direction = ball_vector.reflect(Vector2.UP).angle()

	ball.touched_paddle.connect(_on_ball_touched_paddle)
	ball.touched_obstacle.connect(_on_ball_touched_obstacle)
	ball.hang.connect(_on_ball_hang)


func _update_balls_velocity():
	if ball_velocity_multiplier == 1:
		return
	for ball in get_tree().get_nodes_in_group("balls"):
		ball.linear_velocity *= ball_velocity_multiplier


func _update_balls_size():
	if ball_size_multiplier == 1:
		return
	for ball in get_tree().get_nodes_in_group("balls"):
		ball.size *= ball_size_multiplier


func _on_ball_touched_paddle():
	_update_balls_velocity()
	_update_balls_size()
	if score_on_paddle_touched:
		Global.add_score(paddle_touched_scoring_player, paddle_touched_points)


func _on_ball_touched_obstacle():
	if end_on_first_obstacle_reached:
		# TODO: Show "you lose" message instead.
		get_tree().quit()
	if score_on_obstacle_touched:
		Global.add_score(obstacle_touched_scoring_player, obstacle_touched_points)


func _on_ball_hang(ball):
	var spawner = ball.get_meta("spawner")
	ball.queue_free()
	if spawner != null and not ball.is_clone:
		_spawn_ball(spawner, _last_player_scored)

func _on_goal_scored(ball: Node2D, player: Global.Player):
	if end_on_first_goal_reached:
		# TODO: Show "you lose" message instead.
		get_tree().quit()

	if score_on_left_goal_reached and player == Global.Player.LEFT:
		Global.add_score(left_goal_scoring_player, left_goal_points)
	elif score_on_right_goal_reached and player == Global.Player.RIGHT:
		Global.add_score(right_goal_scoring_player, right_goal_points)
	var spawner = ball.get_meta("spawner")
	ball.queue_free()
	if spawner != null and not (ball is BasicBall and ball.is_clone):
		_spawn_ball(spawner, player)
		
