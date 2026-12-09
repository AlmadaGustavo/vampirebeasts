extends Control
## Cena de teste da etapa 1: mostra o relogio, a fase e a rodada.
## Segure F para acelerar o tempo 10x (apenas para testar).

@onready var label: Label = $Label


func _process(_delta: float) -> void:
	GameState.debug_speed = 10.0 if Input.is_key_pressed(KEY_F) else 1.0
	var fase := "DIA" if GameState.is_day() else "NOITE"
	var texto := "Rodada %d / %d\n%s\n%s" % [
		GameState.round_number,
		GameState.config.total_rounds,
		fase,
		GameState.get_time_string(),
	]
	if not GameState.running:
		texto += "\n(fim das rodadas)"
	texto += "\n\n[F] acelera x10 (teste)"
	label.text = texto
