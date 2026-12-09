extends Node2D
## Casa (cena de noite). O LAYOUT E PROVISORIO: um quarto retangular com
## 4 janelas e a porta lacrada. A planta real depende dos sprites escolhidos.

const VAMPIRE_SCENE := preload("res://scenes/entities/vampire.tscn")
## Cor do ambiente a noite. PROVISORIO: escuro, mas ainda jogavel.
const NIGHT_COLOR := Color(0.22, 0.24, 0.34)
## Posicoes das luzes (lamparinas) dentro da casa. PROVISORIAS.
## Cor do fundo (fora da casa) de dia e de noite. PROVISORIAS.
const DAY_CLEAR_COLOR := Color(0.3, 0.3, 0.3)
const NIGHT_CLEAR_COLOR := Color(0.04, 0.04, 0.06)
const LAMP_POSITIONS := [Vector2(180, 118), Vector2(300, 178)]

## So para testar: itens de barricada que o jogador ganha ao abrir esta cena.
@export var debug_start_barricades: int = 4
## So para testar: o jogador ganha uma de cada arma ao abrir esta cena.
@export var debug_start_weapons: bool = true
## So para testar: comida, agua e kits de vida iniciais.
@export var debug_start_supplies: bool = true


func _ready() -> void:
	add_child(NightSpawner.new())
	_setup_lighting()
	if debug_start_barricades > 0 \
			and GameState.get_item_count(GameState.ITEM_BARRICADE) == 0:
		GameState.add_item(GameState.ITEM_BARRICADE, debug_start_barricades)
	if debug_start_supplies and GameState.get_item_count(GameState.ITEM_FOOD) == 0 \
			and GameState.get_item_count(GameState.ITEM_WATER) == 0 \
			and GameState.get_item_count(GameState.ITEM_MEDKIT) == 0:
		GameState.add_item(GameState.ITEM_FOOD, 3)
		GameState.add_item(GameState.ITEM_WATER, 3)
		GameState.add_item(GameState.ITEM_MEDKIT, 2)
	if debug_start_weapons and GameState.weapons.is_empty():
		for weapon_id in ["pedaco_de_pau", "cano", "taco"]:
			GameState.add_weapon(weapon_id)


## So para testar: tecla H aplica 1 golpe na barricada da janela mais proxima,
## simulando um vampiro (os vampiros ainda nao existem).
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return   # teclas de teste existem so no editor, nao no jogo exportado
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_V:
		spawn_vampire(null, GameState.get_round_data(GameState.round_number))
		return
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_H:
		var player := get_tree().get_first_node_in_group("player") as Player
		if player == null:
			return
		var nearest: HouseWindow = null
		var best := INF
		for child in get_children():
			if child is HouseWindow:
				var d := player.global_position.distance_to(child.global_position)
				if d < best:
					best = d
					nearest = child
		if nearest != null and best < 40.0:
			nearest.take_hit(1.0)


var _ambient: CanvasModulate
var _lamps: Array[PointLight2D] = []


## Escuridao da noite (CanvasModulate) e pequenas luzes dentro da casa. De dia
## tudo fica claro e as luzes apagadas. Os textos de ajuda ficam fora do efeito.
func _setup_lighting() -> void:
	_ambient = CanvasModulate.new()
	_ambient.color = NIGHT_COLOR if GameState.is_night() else Color.WHITE
	RenderingServer.set_default_clear_color(NIGHT_CLEAR_COLOR if GameState.is_night() else DAY_CLEAR_COLOR)
	add_child(_ambient)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 128
	texture.height = 128
	for pos in LAMP_POSITIONS:
		var lamp := PointLight2D.new()
		lamp.texture = texture
		lamp.color = Color(1.0, 0.78, 0.5)
		lamp.energy = 0.9
		lamp.texture_scale = 1.4
		lamp.position = pos
		lamp.enabled = GameState.is_night()
		add_child(lamp)
		_lamps.append(lamp)
	EventBus.noite_comecou.connect(func(_r: int): _fade_ambient(NIGHT_COLOR, true))
	EventBus.dia_comecou.connect(func(_r: int): _fade_ambient(Color.WHITE, false))


func _fade_ambient(target: Color, lamps_on: bool) -> void:
	for lamp in _lamps:
		lamp.enabled = lamps_on
	RenderingServer.set_default_clear_color(NIGHT_CLEAR_COLOR if lamps_on else DAY_CLEAR_COLOR)
	if is_inside_tree():
		create_tween().tween_property(_ambient, "color", target, 1.5)
	else:
		_ambient.color = target


## Cria um vampiro fora de uma janela (aleatoria se nao for indicada). Se vier
## com dados de rodada, usa a vida, o dano, a velocidade e o tamanho dela.
func spawn_vampire(window: HouseWindow = null, round_data: RoundData = null) -> Vampire:
	if window == null:
		var windows := get_windows()
		if windows.is_empty():
			return null
		window = windows.pick_random()
	var vampire := VAMPIRE_SCENE.instantiate() as Vampire
	vampire.global_position = window.get_spawn_position()
	add_child(vampire)
	if round_data != null:
		vampire.apply_round(round_data)
	vampire.setup(window)
	return vampire


func get_windows() -> Array[HouseWindow]:
	var windows: Array[HouseWindow] = []
	for child in get_children():
		if child is HouseWindow:
			windows.append(child)
	return windows


## So para testar (tecla V): vampiro com os dados da rodada atual.
func spawn_vampire_debug(window: HouseWindow = null) -> Vampire:
	return spawn_vampire(window, null)
