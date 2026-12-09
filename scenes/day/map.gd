class_name DayMap
extends Node2D
## Mapa de coleta. A sala retangular e os pontos de loot sao gerados em codigo
## a partir de um MapData, so para validar o ciclo. A planta real vira dados
## ou tiles quando os sprites forem escolhidos.
## As posicoes do loot sao sempre as mesmas para o mesmo mapa (sorteio com
## semente fixa), entao o jogador reencontra cada item no mesmo lugar.

const PLAYER_SCENE := preload("res://scenes/entities/player.tscn")
const CENTER := Vector2(240, 135)
const WALL := 8.0

var data: MapData
var player: Player
var exit_door: ExitDoor
var spots: Array[LootSpot] = []


func setup(map_data: MapData) -> void:
	data = map_data


func _ready() -> void:
	var rect := get_room_rect()
	_build_floor_and_walls(rect)

	exit_door = ExitDoor.new()
	exit_door.map_data = data
	exit_door.position = Vector2(rect.get_center().x, rect.end.y)
	exit_door.label_offset = Vector2(-56, -26)
	exit_door.radius = 20.0
	add_child(exit_door)

	_build_loot(rect)

	player = PLAYER_SCENE.instantiate() as Player
	player.position = Vector2(rect.get_center().x, rect.end.y - 14.0)
	add_child(player)


func get_room_rect() -> Rect2:
	return Rect2(CENTER - data.room_size / 2.0, data.room_size)


func _build_floor_and_walls(rect: Rect2) -> void:
	var floor_rect := ColorRect.new()
	floor_rect.position = rect.position
	floor_rect.size = rect.size
	floor_rect.color = Color(0.2, 0.2, 0.17)
	add_child(floor_rect)
	var t := WALL
	var walls := [
		Rect2(rect.position.x - t, rect.position.y - t, rect.size.x + 2 * t, t),
		Rect2(rect.position.x - t, rect.end.y, rect.size.x + 2 * t, t),
		Rect2(rect.position.x - t, rect.position.y, t, rect.size.y),
		Rect2(rect.end.x, rect.position.y, t, rect.size.y),
	]
	for w in walls:
		var body := StaticBody2D.new()
		body.position = w.get_center()
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = w.size
		shape.shape = box
		body.add_child(shape)
		var visual := ColorRect.new()
		visual.size = w.size
		visual.position = -w.size / 2.0
		visual.color = Color(0.32, 0.3, 0.26)
		body.add_child(visual)
		add_child(body)


func _build_loot(rect: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(data.id)
	var margin := 18.0
	var exit_pos := Vector2(rect.get_center().x, rect.end.y)
	var placed: Array[Vector2] = []
	for i in data.loot.size():
		var pos := rect.get_center()
		for attempt in 300:
			var candidate := Vector2(
				rng.randf_range(rect.position.x + margin, rect.end.x - margin),
				rng.randf_range(rect.position.y + margin, rect.end.y - margin))
			if candidate.distance_to(exit_pos) < 40.0:
				continue
			var too_close := false
			for other in placed:
				if candidate.distance_to(other) < 22.0:
					too_close = true
					break
			if not too_close:
				pos = candidate
				break
		placed.append(pos)
		var spot := LootSpot.new()
		spot.setup(data.id, i, data.loot[i])
		spot.position = pos
		spot.label_offset = Vector2(-44, -22)
		spot.radius = 16.0
		add_child(spot)
		spots.append(spot)
