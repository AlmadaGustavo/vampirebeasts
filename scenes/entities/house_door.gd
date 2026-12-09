class_name HouseDoor
extends ProximityInteractable
## Porta lacrada da casa. De DIA e a saida: abre o menu de destino.
## A NOITE nao ha botao (GDD).


func get_prompt() -> String:
	return "[E] Sair" if GameState.is_day() else ""


func interact(_player: Player) -> void:
	if GameState.is_day():
		EventBus.menu_destino_pedido.emit()
