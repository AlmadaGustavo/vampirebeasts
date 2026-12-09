extends CanvasLayer
## Menu de inventario PROVISORIO (so texto). E aqui que fica o botao de pular
## o dia, em dois passos (pular + confirmar) para evitar toque acidental.
## O jogo fica pausado enquanto o menu esta aberto.

signal skip_confirmed
signal closed

var skip_button: Button
var confirm_button: Button
var close_button: Button

@onready var title_label: Label = $Dim/Center/VBox/Title
@onready var content_label: Label = $Dim/Center/VBox/Content
@onready var vbox: VBoxContainer = $Dim/Center/VBox


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_label.add_theme_font_size_override("font_size", 14)
	content_label.add_theme_font_size_override("font_size", 10)
	skip_button = _make_button("Pular o dia")
	confirm_button = _make_button("Confirmar: pular o dia")
	close_button = _make_button("Fechar")
	confirm_button.visible = false
	skip_button.pressed.connect(func():
		skip_button.visible = false
		confirm_button.visible = true
		confirm_button.grab_focus())
	confirm_button.pressed.connect(func(): skip_confirmed.emit())
	close_button.pressed.connect(func(): closed.emit())
	_refresh_text()


## `can_skip`: se o botao de pular o dia fica disponivel.
func open(can_skip: bool) -> void:
	skip_button.disabled = not can_skip
	skip_button.visible = true
	confirm_button.visible = false
	_refresh_text()
	if can_skip:
		skip_button.grab_focus()
	else:
		close_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("inventario"):
		closed.emit()
		get_viewport().set_input_as_handled()


func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 10)
	vbox.add_child(button)
	return button


func _refresh_text() -> void:
	title_label.text = "Mochila  %d / %d" % [GameState.get_backpack_used(), GameState.config.backpack_capacity]
	var lines: Array[String] = []
	for item_id in ["comida", "agua", "kit_vida", "barricada"]:
		lines.append("%s: %d" % [GameState.get_display_name("item", item_id), GameState.get_item_count(item_id)])
	if GameState.weapons.is_empty():
		lines.append("Armas: nenhuma")
	for i in GameState.weapons.size():
		var w: Dictionary = GameState.weapons[i]
		var data := GameState.get_weapon_data(w["id"])
		var mark := "  (equipada)" if i == GameState.equipped_index else ""
		lines.append("%s  %d/%d%s" % [data.display_name, w["durability"], data.max_durability, mark])
	content_label.text = "\n".join(lines)
