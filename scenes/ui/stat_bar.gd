class_name StatBar
extends Control
## Barra simples de status (PROVISORIA, sem sprites). Valor de 0 a 100.

@export var fill_color: Color = Color(0.8, 0.2, 0.2)
@export var label_text: String = ""

var value: float = 100.0:
	set(v):
		value = clampf(v, 0.0, 100.0)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * value / 100.0, size.y)), fill_color)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.5), false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(size.x + 4.0, size.y), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8)
