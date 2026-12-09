class_name ExitDoor
extends ProximityInteractable
## Saida do mapa, no inicio dele. O jogador precisa caminhar ate aqui e apertar
## o botao de acao para voltar para casa (consome as horas da volta).

var map_data: MapData


func get_prompt() -> String:
	var hours := int(map_data.travel_hours) if map_data != null else 0
	return "[E] Voltar para casa (%dh)" % hours


func interact(_player: Player) -> void:
	EventBus.volta_pedida.emit()


func _draw() -> void:
	draw_rect(Rect2(-12, -4, 24, 8), Color(0.1, 0.35, 0.2))
