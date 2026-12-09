extends Node
## Controla o fluxo da partida: nova partida, sair de casa (menu de destino),
## mapas de coleta, volta, avisos de rodada, fim da noite, morte, fim da 7a
## noite e reinicio.

const HOUSE_SCENE := preload("res://scenes/night/house.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")
const END_SCREEN_SCENE := preload("res://scenes/ui/end_screen.tscn")
const DESTINATION_MENU_SCENE := preload("res://scenes/ui/destination_menu.tscn")
const INVENTORY_MENU_SCENE := preload("res://scenes/ui/inventory_menu.tscn")

## Para testar: se true, a partida comeca com itens, armas e barricadas de
## teste. Com false (padrao) o jogador comeca de maos vazias e precisa coletar.
const DEBUG_START_ITEMS := false

## Se true, o jogo abre no menu inicial. (Os testes automaticos desligam.)
@export var show_menu: bool = true
## Se true, toda partida nova mostra o mini tutorial (com botao de pular).
@export var show_tutorial: bool = true

## A casa fica guardada (fora da arvore) enquanto o jogador esta num mapa, para
## manter barricadas e o resto do estado.
var _house: Node
var _map: DayMap
var _end_screen: Node
var _destination_menu: Node
var _inventory_menu: Node
var _menu: Node
var _pause_menu: Node
var _tutorial: Node
var _banner: Label
var _hud: Node
var _returning: bool = false
var _loading: bool = false


func _ready() -> void:
	_hud = HUD_SCENE.instantiate()
	add_child(_hud)
	_build_banner()
	EventBus.jogador_morreu.connect(_on_player_died)
	EventBus.ultima_noite_terminou.connect(_on_final_night_ended)
	EventBus.dia_comecou.connect(_on_day_started)
	EventBus.noite_comecou.connect(_on_night_started)
	EventBus.menu_destino_pedido.connect(_open_destination_menu)
	EventBus.volta_pedida.connect(_on_return_requested)
	if show_menu:
		_open_main_menu()
	else:
		start_new_run()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventario"):
		_open_inventory()
	elif event.is_action_pressed("ui_cancel"):
		_open_pause_menu()
	elif OS.is_debug_build() and event is InputEventKey and event.pressed \
			and not event.echo and event.physical_keycode == KEY_F8:
		# So para testar (so no editor): apaga o salvamento e comeca do zero.
		SaveSystem.delete_save()
		start_new_run()


func _any_overlay() -> bool:
	return _end_screen != null or _destination_menu != null or _inventory_menu != null \
			or _menu != null or _pause_menu != null or _tutorial != null


# --- menu inicial, pausa e tutorial ---

func _open_main_menu() -> void:
	_teardown_game()
	var menu := GameMenu.new()
	menu.mode = GameMenu.Mode.MAIN
	add_child(menu)
	_menu = menu
	menu.new_game_requested.connect(_on_menu_new_game)
	menu.continue_requested.connect(_on_menu_continue)
	menu.quit_requested.connect(func(): get_tree().quit())


func _on_menu_new_game() -> void:
	_close_overlay("_menu")
	SaveSystem.delete_save()
	start_new_run()


func _on_menu_continue() -> void:
	_close_overlay("_menu")
	continue_run()


func _open_pause_menu() -> void:
	if _any_overlay() or _house == null:
		return
	get_tree().paused = true
	var menu := GameMenu.new()
	menu.mode = GameMenu.Mode.PAUSE
	add_child(menu)
	_pause_menu = menu
	menu.resume_requested.connect(_on_pause_resume)
	menu.quit_to_menu_requested.connect(_open_main_menu)
	menu.quit_requested.connect(func(): get_tree().quit())


func _on_pause_resume() -> void:
	_close_overlay("_pause_menu")
	get_tree().paused = false


func _open_tutorial() -> void:
	get_tree().paused = true
	var tutorial := TutorialOverlay.new()
	add_child(tutorial)
	_tutorial = tutorial
	tutorial.finished.connect(_on_tutorial_finished)


func _on_tutorial_finished() -> void:
	_close_overlay("_tutorial")
	get_tree().paused = false


## Desmonta a partida (volta ao menu inicial): fecha telas, apaga a casa e o
## mapa, para o som e para o relogio. O salvamento nao e tocado.
func _teardown_game() -> void:
	get_tree().paused = false
	for field in ["_end_screen", "_destination_menu", "_inventory_menu", "_menu", "_pause_menu", "_tutorial"]:
		_close_overlay(field)
	if _map != null:
		_map.free()
		_map = null
	if _house != null:
		_house.free()
		_house = null
	_returning = false
	AudioManager.stop_all()
	GameState.running = false
	_hud.visible = false
	RenderingServer.set_default_clear_color(Color(0.3, 0.3, 0.3))


## Retoma a partida salva (comeca o dia da rodada salva). Sem salvamento, comeca
## uma partida nova.
func continue_run() -> void:
	var data := SaveSystem.load_run()
	if data.is_empty():
		start_new_run()
		return
	start_new_run(data)
	_show_banner("Partida retomada  -  Rodada %d / %d" % [GameState.round_number, GameState.config.total_rounds])


## Comeca uma partida do zero (rodada 1), ou a partir de um salvamento.
func start_new_run(save_data: Dictionary = {}) -> void:
	get_tree().paused = false
	for field in ["_end_screen", "_destination_menu", "_inventory_menu", "_menu", "_pause_menu", "_tutorial"]:
		_close_overlay(field)
	if _map != null:
		_map.free()
		_map = null
	if _house != null:
		_house.free()
		_house = null
	_returning = false
	_hud.visible = true
	GameState.reset_run()
	_house = HOUSE_SCENE.instantiate()
	if not DEBUG_START_ITEMS:
		_house.debug_start_barricades = 0
		_house.debug_start_weapons = false
		_house.debug_start_supplies = false
	add_child(_house)
	if not save_data.is_empty():
		_loading = true
		GameState.apply_save_dict(save_data)
		_loading = false
		var barricades: Dictionary = save_data.get("barricades", {})
		for window_name in barricades:
			var window := _house.get_node_or_null(NodePath(window_name)) as HouseWindow
			if window != null:
				window.restore_barricade(float(barricades[window_name]))
	elif show_tutorial:
		_open_tutorial()


# --- inventario e pular o dia ---

func _open_inventory() -> void:
	if _any_overlay() or _house == null:
		return
	get_tree().paused = true
	_inventory_menu = INVENTORY_MENU_SCENE.instantiate()
	add_child(_inventory_menu)
	var can_skip := GameState.is_day() and _map == null \
			and GameState.game_hour < GameState.config.skip_day_target_hour
	_inventory_menu.open(can_skip)
	_inventory_menu.closed.connect(_on_inventory_closed)
	_inventory_menu.skip_confirmed.connect(_on_skip_confirmed)


func _on_inventory_closed() -> void:
	_close_overlay("_inventory_menu")
	get_tree().paused = false


func _on_skip_confirmed() -> void:
	_close_overlay("_inventory_menu")
	get_tree().paused = false
	if GameState.skip_day():
		_show_banner("Dia pulado")


# --- sair de casa e voltar ---

func _open_destination_menu() -> void:
	if _any_overlay() or _map != null:
		return
	if not GameState.is_day():
		return
	get_tree().paused = true
	_destination_menu = DESTINATION_MENU_SCENE.instantiate()
	add_child(_destination_menu)
	_destination_menu.destination_chosen.connect(_on_destination_chosen)
	_destination_menu.cancelled.connect(_on_destination_cancelled)


func _on_destination_cancelled() -> void:
	_close_overlay("_destination_menu")
	get_tree().paused = false


func _on_destination_chosen(map_id: String) -> void:
	_close_overlay("_destination_menu")
	get_tree().paused = false
	var data := GameState.get_map_data(map_id)
	# O relogio avanca as horas da ida. A tela troca sem transicao.
	GameState.advance_hours(data.travel_hours)
	remove_child(_house)
	_map = DayMap.new()
	_map.setup(data)
	add_child(_map)
	# Se a noite comecou durante a viagem, o jogador chega e morre fora de casa.
	if GameState.is_night():
		GameState.kill("noite")


func _on_return_requested() -> void:
	if _map == null or _returning:
		return
	_returning = true
	# O relogio avanca as horas da volta.
	GameState.advance_hours(_map.data.travel_hours)
	if GameState.is_night():
		# Passou das 19h: nunca chega em casa.
		GameState.kill("atraso")
		return
	_map.free()
	_map = null
	add_child(_house)
	var player := _house.get_node("Player") as Player
	player.position = Vector2(240, 214)
	_returning = false


# --- fim de partida ---

func _on_player_died(cause: String) -> void:
	if _end_screen != null:
		return
	for field in ["_destination_menu", "_inventory_menu", "_pause_menu", "_tutorial"]:
		_close_overlay(field)
	SaveSystem.delete_save()
	_open_end_screen()
	_end_screen.show_death(cause)


func _on_final_night_ended() -> void:
	if _end_screen != null:
		return
	SaveSystem.delete_save()
	_open_end_screen()
	_end_screen.show_conclusion()


func _open_end_screen() -> void:
	get_tree().paused = true
	_end_screen = END_SCREEN_SCENE.instantiate()
	add_child(_end_screen)
	_end_screen.restart_requested.connect(start_new_run)


## Amanheceu: os vampiros que sobraram somem. PROVISORIO: o GDD ainda nao diz
## o que acontece com eles ao amanhecer.
func _on_day_started(round_number: int) -> void:
	for node in get_tree().get_nodes_in_group("vampires"):
		var vampire := node as Vampire
		if vampire != null:
			vampire.die()
	_show_banner("Rodada %d / %d  -  Dia" % [round_number, GameState.config.total_rounds])
	# Autosave ao fim de cada rodada (do amanhecer da rodada 2 em diante).
	if round_number >= 2 and not _loading:
		_autosave()


func _autosave() -> void:
	if _house == null:
		return
	var barricades := {}
	for window in _house.get_windows():
		barricades[String(window.name)] = window.barricade_hp
	SaveSystem.save_run(barricades)


func _on_night_started(round_number: int) -> void:
	_show_banner("Noite %d" % round_number)
	# Se a noite chega com o jogador num mapa, ele morre fora de casa.
	if _map != null and not _returning:
		GameState.kill("noite")


func _close_overlay(field: String) -> void:
	var node: Node = get(field)
	if node != null:
		# queue_free: pode ser chamado pelo clique de um botao do proprio overlay.
		node.queue_free()
		set(field, null)


func _build_banner() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	_banner = Label.new()
	_banner.add_theme_font_size_override("font_size", 14)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 36.0
	_banner.offset_left = -150.0
	_banner.offset_right = 150.0
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	layer.add_child(_banner)
	add_child(layer)


func _show_banner(text: String) -> void:
	_banner.text = text
	_banner.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.8)
