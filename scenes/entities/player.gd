class_name Player
extends CharacterBody2D
## Jogador (top-down). Movimento em 8 direcoes e botao de acao.
## Visual PROVISORIO: um circulo com uma linha indicando para onde olha.

## Para onde o jogador esta virado (sera usado no ataque, em etapa futura).
var facing: Vector2 = Vector2.DOWN

## Emitido a cada ataque, com o numero de vampiros atingidos.
signal attacked(hit_count: int)

## Quao "de frente" o alvo precisa estar para ser atingido (1 = exatamente
## na frente, 0 = ate o lado). Valor provisorio.
const ARC_DOT := 0.3
## Distancia maxima (px) da janela para atacar pela fresta.
const WINDOW_REACH := 24.0
## Duracao (s) do desenho do golpe.
const SWING_DURATION := 0.12

var _interactables: Array[Node2D] = []
var _attack_cooldown: float = 0.0
var _swing_time: float = 0.0


func _physics_process(delta: float) -> void:
	if _attack_cooldown > 0.0:
		_attack_cooldown -= delta
	if _swing_time > 0.0:
		_swing_time -= delta
		if _swing_time <= 0.0:
			queue_redraw()
	var direction := Input.get_vector(
		"mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	if direction != Vector2.ZERO:
		facing = direction.normalized()
		queue_redraw()
	velocity = direction * GameState.config.player_speed
	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("acao"):
		try_interact()
	elif event.is_action_pressed("atacar"):
		try_attack()
	elif event.is_action_pressed("trocar_arma"):
		GameState.cycle_weapon()
	elif event.is_action_pressed("usar_comida"):
		GameState.use_food()
	elif event.is_action_pressed("usar_agua"):
		GameState.use_water()
	elif event.is_action_pressed("usar_kit"):
		GameState.use_medkit()


## Aciona o objeto interativo mais proximo. Retorna false se nao ha nenhum.
func try_interact() -> bool:
	var target := get_nearest_interactable()
	if target == null:
		return false
	target.interact(self)
	return true


## Ataca com a arma equipada. Retorna false se nao deu para atacar (sem arma,
## em recarga ou jogador morto). A durabilidade so gasta se o golpe acertar.
func try_attack() -> bool:
	if GameState.is_dead or _attack_cooldown > 0.0:
		return false
	var weapon := GameState.get_equipped_weapon_data()
	if weapon == null:
		return false
	_attack_cooldown = weapon.attack_cooldown
	_swing_time = SWING_DURATION
	queue_redraw()
	var targets := _find_targets(weapon)
	for vampire in targets:
		vampire.take_damage(weapon.damage)
	if not targets.is_empty():
		GameState.wear_equipped_weapon()
	attacked.emit(targets.size())
	return true


## Vampiros que o golpe atinge: os que estao dentro da casa, no alcance e na
## frente do jogador, mais o PRIMEIRO da fila de uma janela com barricada
## (golpe pelas frestas).
func _find_targets(weapon: WeaponData) -> Array[Vampire]:
	var result: Array[Vampire] = []
	for node in get_tree().get_nodes_in_group("vampires"):
		var vampire := node as Vampire
		if vampire == null or not vampire.is_inside_house():
			continue
		var offset := vampire.global_position - global_position
		var dist := offset.length()
		if dist <= weapon.reach and (dist < 4.0 or facing.dot(offset / dist) >= ARC_DOT):
			result.append(vampire)
	for node in get_tree().get_nodes_in_group("windows"):
		var window := node as HouseWindow
		if window == null or not window.has_barricade():
			continue
		var to_window := window.global_position - global_position
		if to_window.length() > WINDOW_REACH:
			continue
		if facing.dot(to_window.normalized()) < 0.5:
			continue
		var first := window.get_first_in_queue() as Vampire
		if first != null and not first.is_inside_house() and not result.has(first):
			result.append(first)
	return result


func register_interactable(node: Node2D) -> void:
	if not _interactables.has(node):
		_interactables.append(node)


func unregister_interactable(node: Node2D) -> void:
	_interactables.erase(node)


func get_nearest_interactable() -> Node2D:
	var best: Node2D = null
	var best_dist := INF
	for node in _interactables:
		if not is_instance_valid(node):
			continue
		var d := global_position.distance_squared_to(node.global_position)
		if d < best_dist:
			best_dist = d
			best = node
	return best


func _draw() -> void:
	draw_circle(Vector2.ZERO, 5.0, Color(0.85, 0.85, 0.8))
	draw_line(Vector2.ZERO, facing * 8.0, Color(0.9, 0.3, 0.2), 1.5)
	if _swing_time > 0.0:
		var reach := 24.0
		var weapon := GameState.get_equipped_weapon_data()
		if weapon != null:
			reach = weapon.reach
		draw_arc(Vector2.ZERO, reach, facing.angle() - 0.9, facing.angle() + 0.9, 12, Color(1, 1, 1, 0.8), 1.5)
