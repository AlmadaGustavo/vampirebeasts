class_name GameMenu
extends CanvasLayer
## Menu inicial e menu de pausa (mesmo codigo, dois modos). So texto e botoes,
## PROVISORIO. Pausa: retomar, comandos, voltar ao menu inicial, sair.
## Inicial: novo jogo, continuar, comandos, opcoes (audio), sair.

signal new_game_requested
signal continue_requested
signal resume_requested
signal quit_to_menu_requested
signal quit_requested

enum Mode { MAIN, PAUSE }

## Defina ANTES de adicionar a cena.
var mode: Mode = Mode.MAIN

## Botoes por chave ("new", "continue", "resume", "controls", "options", "menu",
## "quit"), usados nos testes.
var buttons: Dictionary = {}
## Sliders de volume por chave ("geral", "musica", "efeitos").
var sliders: Dictionary = {}
var new_game_confirming: bool = false

var _panels: Dictionary = {}
var _current_panel: String = "root"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.88)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var holder := Control.new()
	center.add_child(holder)

	_panels["root"] = _build_root()
	_panels["controls"] = _build_controls()
	_panels["options"] = _build_options()
	for key in _panels:
		holder.add_child(_panels[key])
	_show_panel("root")


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _current_panel != "root":
		_show_panel("root")
	elif mode == Mode.PAUSE:
		resume_requested.emit()
	get_viewport().set_input_as_handled()


func _build_root() -> VBoxContainer:
	var box := _make_box()
	box.add_child(_make_label("Projeto Lenda" if mode == Mode.MAIN else "Pausa", 16))
	if mode == Mode.MAIN:
		_add_button(box, "new", "Novo jogo", _on_new_pressed)
		_add_button(box, "continue", "Continuar", func(): continue_requested.emit())
		buttons["continue"].disabled = not SaveSystem.has_save()
		_add_button(box, "controls", "Controles", func(): _show_panel("controls"))
		_add_button(box, "options", "Opções", func(): _show_panel("options"))
		_add_button(box, "quit", "Sair", func(): quit_requested.emit())
	else:
		_add_button(box, "resume", "Retomar", func(): resume_requested.emit())
		_add_button(box, "controls", "Comandos", func(): _show_panel("controls"))
		_add_button(box, "menu", "Menu inicial", func(): quit_to_menu_requested.emit())
		_add_button(box, "quit", "Sair do jogo", func(): quit_requested.emit())
	return box


func _build_controls() -> VBoxContainer:
	var box := _make_box()
	box.add_child(_make_label("Comandos", 14))
	box.add_child(_make_label(ControlsText.TEXT, 10))
	_add_button(box, "controls_back", "Voltar", func(): _show_panel("root"))
	return box


func _build_options() -> VBoxContainer:
	var box := _make_box()
	box.add_child(_make_label("Opções", 14))
	for pair in [["geral", "Volume geral"], ["musica", "Música"], ["efeitos", "Efeitos"]]:
		var row := HBoxContainer.new()
		var label := _make_label(pair[1], 10)
		label.custom_minimum_size = Vector2(90, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(150, 0)
		slider.value = AudioManager.volumes[pair[0]]
		var key: String = pair[0]
		slider.value_changed.connect(func(v: float): AudioManager.set_volume(key, v))
		row.add_child(slider)
		box.add_child(row)
		sliders[key] = slider
	_add_button(box, "options_back", "Voltar", func(): _show_panel("root"))
	return box


func _on_new_pressed() -> void:
	# Com partida salva, pede uma confirmacao antes de apagar o progresso.
	if SaveSystem.has_save() and not new_game_confirming:
		new_game_confirming = true
		buttons["new"].text = "Confirmar: apagar o salvamento e começar"
		return
	new_game_requested.emit()


func _show_panel(panel_name: String) -> void:
	_current_panel = panel_name
	for key in _panels:
		_panels[key].visible = (key == panel_name)
	new_game_confirming = false
	if buttons.has("new"):
		buttons["new"].text = "Novo jogo"
	var first_key: String = {"root": "new" if mode == Mode.MAIN else "resume", "controls": "controls_back", "options": "options_back"}[panel_name]
	if mode == Mode.MAIN and panel_name == "root" and SaveSystem.has_save():
		first_key = "continue"
	if buttons.has(first_key) and not buttons[first_key].disabled:
		buttons[first_key].grab_focus()


func _make_box() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.position = Vector2(-130, -80)
	box.custom_minimum_size = Vector2(260, 0)
	return box


func _make_label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	return label


func _add_button(box: VBoxContainer, key: String, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(action)
	box.add_child(button)
	buttons[key] = button
