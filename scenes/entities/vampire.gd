class_name Vampire
extends Node2D
## Vampiro (placeholder: circulo vermelho). Lento, com ataque simples.
## Fluxo: anda ate a fila da janela -> o primeiro da fila bate na barricada
## -> quando ela quebra, entra -> persegue e ataca o jogador.
## Os numeros vem de data/game_config.tres (provisorios).

signal died(vampire: Vampire)

enum State { APPROACH, ATTACK_BARRICADE, ENTERING, CHASE }

var window: HouseWindow
var state: State = State.APPROACH
var hp: float = 1.0
var speed: float = 25.0
var player_damage: float = 10.0
var barricade_damage: float = 1.0
## Escala do sprite (pequeno/medio/grande, indica a rodada).
var size_scale: float = 1.0

var _attack_timer: float = 0.0
var _flash: float = 0.0
var _dead: bool = false


func _ready() -> void:
	hp = GameState.config.vampire_max_hp
	speed = GameState.config.vampire_speed
	player_damage = GameState.config.vampire_player_damage
	barricade_damage = GameState.config.vampire_barricade_damage
	add_to_group("vampires")


## Aplica os numeros de uma rodada (vida, dano, velocidade e tamanho).
func apply_round(data: RoundData) -> void:
	hp = data.vampire_hp
	speed = data.vampire_speed
	player_damage = data.vampire_player_damage
	barricade_damage = data.vampire_barricade_damage
	size_scale = [0.85, 1.15, 1.5][clampi(data.size_tier, 0, 2)]
	queue_redraw()


## Define a janela alvo e entra na fila dela. Chame depois de add_child().
func setup(target_window: HouseWindow) -> void:
	window = target_window
	window.join_queue(self)


func _process(delta: float) -> void:
	if _dead:
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0:
			queue_redraw()
	if window == null:
		return
	match state:
		State.APPROACH:
			_process_approach(delta)
		State.ATTACK_BARRICADE:
			_process_attack_barricade(delta)
		State.ENTERING:
			_process_entering(delta)
		State.CHASE:
			_process_chase(delta)


## Dano recebido (o combate do jogador, etapa 5, vai chamar isto).
func take_damage(amount: float) -> void:
	if _dead:
		return
	hp -= amount
	if hp <= 0.0:
		die()
	else:
		_flash = 0.1
		queue_redraw()


func die() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("vampires")
	if window != null:
		window.leave_queue(self)
	died.emit(self)
	queue_free()


func is_inside_house() -> bool:
	return state == State.ENTERING or state == State.CHASE


func _process_approach(delta: float) -> void:
	var index := window.queue.find(self)
	if index < 0:
		index = window.join_queue(self)
	var target := window.get_queue_position(index)
	_move_toward(target, delta)
	if index == 0 and global_position.distance_to(target) < 1.0:
		state = State.ATTACK_BARRICADE
		_attack_timer = 0.0


func _process_attack_barricade(delta: float) -> void:
	if not window.has_barricade():
		_begin_entering()
		return
	_attack_timer += delta
	if _attack_timer >= GameState.config.vampire_barricade_hit_interval:
		_attack_timer = 0.0
		window.take_hit(barricade_damage)
		if not window.has_barricade():
			_begin_entering()


func _begin_entering() -> void:
	window.leave_queue(self)
	state = State.ENTERING


func _process_entering(delta: float) -> void:
	var target := window.get_inside_point()
	_move_toward(target, delta)
	if global_position.distance_to(target) < 1.0:
		state = State.CHASE
		_attack_timer = 0.0


func _process_chase(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var distance := global_position.distance_to(player.global_position)
	if distance > GameState.config.vampire_attack_range * 0.8:
		_move_toward(player.global_position, delta)
	if distance <= GameState.config.vampire_attack_range:
		_attack_timer += delta
		if _attack_timer >= GameState.config.vampire_player_attack_interval:
			_attack_timer = 0.0
			GameState.take_damage(player_damage)
	else:
		_attack_timer = 0.0


func _move_toward(target: Vector2, delta: float) -> void:
	global_position = global_position.move_toward(target, speed * delta)


func _draw() -> void:
	var body := Color(1, 1, 1) if _flash > 0.0 else Color(0.6, 0.15, 0.2)
	draw_circle(Vector2.ZERO, 5.0 * size_scale, body)
	draw_circle(Vector2(-1.8, -1.0) * size_scale, 0.9 * size_scale, Color(1, 0.9, 0.5))
	draw_circle(Vector2(1.8, -1.0) * size_scale, 0.9 * size_scale, Color(1, 0.9, 0.5))
