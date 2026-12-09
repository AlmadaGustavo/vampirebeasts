class_name HouseWindow
extends Node2D
## Janela da casa com barricada. Uma unica cena, usada 4 vezes na casa.
## Visual PROVISORIO (retangulos). A barricada tem durabilidade em golpes.
## Os vampiros vao chamar take_hit() quando existirem (etapa futura).

signal barricade_changed(window: HouseWindow)
signal barricade_broken(window: HouseWindow)

## true para janelas em paredes laterais (so muda o desenho).
@export var vertical: bool = false
## Direcao que aponta para FORA da casa (por onde os vampiros chegam).
@export var outward: Vector2 = Vector2.UP
## Posicao do texto de ajuda em relacao a janela.
@export var label_offset: Vector2 = Vector2(-40, 10)

## Distancia da janela ate o primeiro lugar da fila, do lado de fora (px).
const OUTSIDE_OFFSET := 14.0
## Distancia entre um vampiro e o proximo na fila (px).
const QUEUE_SPACING := 14.0
## Distancia da janela ate o ponto onde o vampiro fica ao entrar (px).
const INSIDE_OFFSET := 16.0

## Fila de vampiros do lado de fora. O indice 0 e o primeiro.
var queue: Array[Node2D] = []

## Durabilidade atual da barricada. 0 = sem barricada (ou quebrada).
var barricade_hp: float = 0.0

var _player_near: bool = false
var _label: Label


func _ready() -> void:
	add_to_group("windows")
	# O texto fica numa camada propria, para a escuridao da noite nao apagar.
	var label_layer := CanvasLayer.new()
	label_layer.layer = 2
	add_child(label_layer)
	_label = Label.new()
	_label.position = global_position + label_offset
	_label.add_theme_font_size_override("font_size", 8)
	_label.visible = false
	label_layer.add_child(_label)

	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 20.0
	shape.shape = circle
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	EventBus.inventario_mudou.connect(_refresh)
	_refresh()


## Entra no fim da fila. Retorna a posicao na fila.
func join_queue(vampire: Node2D) -> int:
	if not queue.has(vampire):
		queue.append(vampire)
	return queue.find(vampire)


func leave_queue(vampire: Node2D) -> void:
	queue.erase(vampire)


## O primeiro vampiro da fila (o unico que o jogador alcanca pela fresta).
func get_first_in_queue() -> Node2D:
	return queue[0] if not queue.is_empty() else null


## Posicao (global) de um lugar na fila. Indice 0 e o primeiro.
func get_queue_position(index: int) -> Vector2:
	return global_position + outward.normalized() * (OUTSIDE_OFFSET + index * QUEUE_SPACING)


## Ponto (global) dentro da casa onde o vampiro aparece ao entrar.
func get_inside_point() -> Vector2:
	return global_position - outward.normalized() * INSIDE_OFFSET


## Ponto (global) longe da janela, usado para criar vampiros nos testes.
func get_spawn_position() -> Vector2:
	return global_position + outward.normalized() * (OUTSIDE_OFFSET + 90.0)


func get_max_hp() -> float:
	return float(GameState.config.barricade_max_hits)


func has_barricade() -> bool:
	return barricade_hp > 0.0


## Vida da barricada em porcentagem (0 a 100).
func get_percent() -> int:
	return int(ceil(barricade_hp / get_max_hp() * 100.0))


## Coloca uma barricada nova, gastando um item. Retorna false se ja existe
## uma barricada ou se o jogador nao tem o item.
func place_barricade() -> bool:
	if has_barricade():
		return false
	if not GameState.remove_item(GameState.ITEM_BARRICADE):
		return false
	barricade_hp = get_max_hp()
	barricade_changed.emit(self)
	_refresh()
	return true


## Repara uma barricada danificada, gastando um item. Retorna false se nao ha
## barricada, se ela ja esta inteira ou se o jogador nao tem o item.
func repair_barricade() -> bool:
	if not has_barricade() or barricade_hp >= get_max_hp():
		return false
	if not GameState.remove_item(GameState.ITEM_BARRICADE):
		return false
	barricade_hp = minf(barricade_hp + float(GameState.config.barricade_repair_hits), get_max_hp())
	barricade_changed.emit(self)
	_refresh()
	return true


## Restaura a vida da barricada (usado ao continuar uma partida salva).
func restore_barricade(hp: float) -> void:
	barricade_hp = clampf(hp, 0.0, get_max_hp())
	barricade_changed.emit(self)
	_refresh()


## Aplica dano a barricada (chamado pelos vampiros, em etapa futura).
func take_hit(damage: float = 1.0) -> void:
	if not has_barricade():
		return
	barricade_hp = maxf(barricade_hp - damage, 0.0)
	EventBus.barricada_atingida.emit()
	barricade_changed.emit(self)
	if barricade_hp <= 0.0:
		barricade_broken.emit(self)
	_refresh()


## Chamado pelo jogador ao apertar o botao de acao perto da janela.
## Sem barricada: coloca uma. Com barricada danificada: repara.
func interact(_player: Player) -> void:
	if has_barricade():
		repair_barricade()
	else:
		place_barricade()


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player_near = true
		body.register_interactable(self)
		_refresh()


func _on_body_exited(body: Node) -> void:
	if body is Player:
		_player_near = false
		body.unregister_interactable(self)
		_refresh()


func _refresh() -> void:
	if _label == null:
		return
	_label.visible = _player_near
	var itens := GameState.get_item_count(GameState.ITEM_BARRICADE)
	if has_barricade():
		_label.text = "Barricada %d%%" % get_percent()
		if barricade_hp < get_max_hp() and itens > 0:
			_label.text += "\n[E] reparar (%d)" % itens
	elif GameState.get_item_count(GameState.ITEM_BARRICADE) > 0:
		_label.text = "[E] barricar (%d)" % GameState.get_item_count(GameState.ITEM_BARRICADE)
	else:
		_label.text = "Sem barricada"
	queue_redraw()


func _draw() -> void:
	var size := Vector2(6, 24) if vertical else Vector2(24, 6)
	draw_rect(Rect2(-size / 2.0, size), Color(0.25, 0.35, 0.5))
	if has_barricade():
		var bsize := Vector2(10, 28) if vertical else Vector2(28, 10)
		var alpha := 0.35 + 0.65 * (barricade_hp / get_max_hp())
		draw_rect(Rect2(-bsize / 2.0, bsize), Color(0.45, 0.28, 0.12, alpha))
