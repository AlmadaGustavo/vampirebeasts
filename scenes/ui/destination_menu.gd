extends CanvasLayer
## Menu para escolher o destino ao sair de casa. PROVISORIO, so texto.
## O jogo fica pausado enquanto o menu esta aberto (decisao provisoria).

signal destination_chosen(map_id: String)
signal cancelled

## Botao de cada destino, por id do mapa (usado nos testes).
var option_buttons: Dictionary = {}
var cancel_button: Button

@onready var vbox: VBoxContainer = $Dim/Center/VBox


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var title := vbox.get_node("Title") as Label
	title.add_theme_font_size_override("font_size", 14)
	for map_id in GameState.MAP_IDS:
		var data := GameState.get_map_data(map_id)
		var button := Button.new()
		var hours := int(data.travel_hours)
		button.text = "%s  -  ida %dh, volta %dh" % [data.display_name, hours, hours]
		if GameState.is_map_exhausted(data):
			button.text += "  (esgotado)"
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(func(): destination_chosen.emit(map_id))
		vbox.add_child(button)
		option_buttons[map_id] = button
	cancel_button = Button.new()
	cancel_button.text = "Cancelar"
	cancel_button.add_theme_font_size_override("font_size", 10)
	cancel_button.pressed.connect(func(): cancelled.emit())
	vbox.add_child(cancel_button)
	(option_buttons[GameState.MAP_IDS[0]] as Button).grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		cancelled.emit()
		get_viewport().set_input_as_handled()
