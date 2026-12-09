class_name TutorialOverlay
extends CanvasLayer
## Mini tutorial da 1a rodada: paginas de texto (data/tutorial.tres), com botao
## de pular. O jogo fica pausado enquanto ele aparece. So explica a mecanica.

signal finished

const DATA_PATH := "res://data/tutorial.tres"

var page_index: int = 0
var pages: PackedStringArray = PackedStringArray()
var prev_button: Button
var next_button: Button
var skip_button: Button

var _title: Label
var _text: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 11
	var data := load(DATA_PATH) as TutorialData
	if data != null:
		pages = data.pages

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.custom_minimum_size = Vector2(380, 0)
	center.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 14)
	box.add_child(_title)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(380, 70)
	_text.add_theme_font_size_override("font_size", 10)
	box.add_child(_text)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	prev_button = _make_button(row, "Anterior", _go_prev)
	next_button = _make_button(row, "Próximo", _go_next)
	skip_button = _make_button(row, "Pular tutorial", func(): finished.emit())
	_refresh()


func _go_prev() -> void:
	page_index = maxi(0, page_index - 1)
	_refresh()


func _go_next() -> void:
	if page_index >= pages.size() - 1:
		finished.emit()
		return
	page_index += 1
	_refresh()


func _refresh() -> void:
	var total := maxi(pages.size(), 1)
	_title.text = "Como jogar  (%d / %d)" % [page_index + 1, total]
	_text.text = pages[page_index] if pages.size() > 0 else ""
	prev_button.disabled = page_index == 0
	next_button.text = "Começar" if page_index >= total - 1 else "Próximo"
	next_button.grab_focus()


func _make_button(parent: Node, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 10)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
