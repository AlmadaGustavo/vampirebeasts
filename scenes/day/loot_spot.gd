class_name LootSpot
extends ProximityInteractable
## Item no chao (pegar) ou container (vasculhar). O loot e FINITO e guardado no
## GameState, entao continua esgotado nas proximas visitas.
## Visual PROVISORIO: quadrados coloridos.

const COLORS := {
	"comida": Color(0.9, 0.6, 0.2),
	"agua": Color(0.3, 0.55, 0.95),
	"kit_vida": Color(0.9, 0.25, 0.3),
	"barricada": Color(0.5, 0.33, 0.15),
}

var map_id: String = ""
var index: int = 0
var entry: Dictionary = {}

var _full_message: bool = false


func setup(p_map_id: String, p_index: int, p_entry: Dictionary) -> void:
	map_id = p_map_id
	index = p_index
	entry = p_entry


func get_remaining() -> int:
	return GameState.get_spot_remaining(map_id, index, int(entry["amount"]))


func get_prompt() -> String:
	var remaining := get_remaining()
	if remaining <= 0:
		return "Vazio" if bool(entry["container"]) else ""
	if _full_message:
		return "Mochila cheia"
	var name := GameState.get_display_name(entry["kind"], entry["id"])
	if bool(entry["container"]):
		return "[E] Vasculhar (%s x%d)" % [name, remaining]
	return "[E] Pegar %s x%d" % [name, remaining]


func interact(_player: Player) -> void:
	var remaining := get_remaining()
	if remaining <= 0:
		return
	var taken := 0
	if entry["kind"] == "weapon":
		for i in remaining:
			if not GameState.try_add_weapon(entry["id"]):
				break
			taken += 1
	else:
		taken = GameState.try_add_item(entry["id"], remaining)
	_full_message = taken < remaining
	if taken > 0:
		GameState.set_spot_remaining(map_id, index, remaining - taken)
	refresh_prompt()


func _draw() -> void:
	if get_remaining() <= 0:
		if bool(entry["container"]):
			draw_rect(Rect2(-7, -5, 14, 10), Color(0.25, 0.2, 0.15))
		return
	if bool(entry["container"]):
		draw_rect(Rect2(-7, -5, 14, 10), Color(0.45, 0.32, 0.2))
		draw_rect(Rect2(-7, -5, 14, 10), Color(0.8, 0.7, 0.5), false, 1.0)
	elif entry["kind"] == "weapon":
		draw_rect(Rect2(-6, -2, 12, 4), Color(0.75, 0.75, 0.8))
	else:
		draw_rect(Rect2(-4, -4, 8, 8), COLORS.get(entry["id"], Color.WHITE))
