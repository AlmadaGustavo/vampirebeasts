class_name ProximityInteractable
extends Node2D
## Base para objetos em que o jogador aperta o botao de acao quando esta perto
## (porta, saida do mapa, itens para pegar). Mostra um texto de ajuda
## enquanto o jogador esta no alcance. Visual PROVISORIO.

## Posicao do texto de ajuda em relacao ao objeto.
@export var label_offset: Vector2 = Vector2(-40, -20)
## Alcance, em pixels, para o jogador poder interagir.
@export var radius: float = 16.0

var _player_near: bool = false
var _label: Label


func _ready() -> void:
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
	circle.radius = radius
	shape.shape = circle
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)

	EventBus.inventario_mudou.connect(refresh_prompt)
	EventBus.arma_mudou.connect(refresh_prompt)
	EventBus.dia_comecou.connect(func(_r: int): refresh_prompt())
	EventBus.noite_comecou.connect(func(_r: int): refresh_prompt())
	refresh_prompt()


## Texto de ajuda atual. Vazio = nao mostra nada. Sobrescreva nas filhas.
func get_prompt() -> String:
	return ""


## Chamado quando o jogador aperta o botao de acao. Sobrescreva nas filhas.
func interact(_player: Player) -> void:
	pass


func refresh_prompt() -> void:
	if _label == null:
		return
	var text := get_prompt()
	_label.text = text
	_label.visible = _player_near and not text.is_empty()
	queue_redraw()


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_player_near = true
		body.register_interactable(self)
		refresh_prompt()


func _on_body_exited(body: Node) -> void:
	if body is Player:
		_player_near = false
		body.unregister_interactable(self)
		refresh_prompt()
