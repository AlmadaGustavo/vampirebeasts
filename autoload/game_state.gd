extends Node
## Estado global da partida e relogio do jogo.
## Todos os tempos vem de data/game_config.tres.

enum Phase { DAY, NIGHT }

const CONFIG_PATH := "res://data/game_config.tres"

# Ids de itens
const ITEM_BARRICADE := "barricada"
const MAP_IDS := ["perto", "medio", "longe"]
const ITEM_NAMES := {
	"barricada": "Barricada",
	"comida": "Comida",
	"agua": "Água",
	"kit_vida": "Kit de vida",
}
const ITEM_FOOD := "comida"
const ITEM_WATER := "agua"
const ITEM_MEDKIT := "kit_vida"

var config: GameConfig

var round_number: int = 1
var phase: Phase = Phase.DAY
## Hora de jogo. De dia vai de day_start a day_end. De noite continua a
## partir de day_end e pode passar de 24 (use get_clock_hour() para exibir).
var game_hour: float = 6.0

var health: float = 100.0
var hunger: float = 100.0
var thirst: float = 100.0
## Reservado para a v2. Na v1 nao tem efeito algum.
var sanity: float = 100.0
## true depois que a vida chega a zero. A tela de morte vem em etapa futura.
var is_dead: bool = false

## Itens que o jogador carrega: id do item -> quantidade.
var inventory: Dictionary = {}
## Armas que o jogador carrega. Cada uma: {"id": String, "durability": int}.
var weapons: Array[Dictionary] = []
var equipped_index: int = 0
## Loot que ainda resta em cada mapa: id do mapa -> {indice da entrada ->
## quantidade restante}. Entrada ausente = intacta. NAO se renova.
var loot_remaining: Dictionary = {}

## Quando false, o relogio fica parado (menus, tutorial, fim do jogo).
var running: bool = true
## Apenas para testes. Multiplica a velocidade do relogio.
var debug_speed: float = 1.0

var _day_elapsed: float = 0.0
var _night_elapsed: float = 0.0
var _last_minute: int = -1


func _ready() -> void:
	config = load(CONFIG_PATH) as GameConfig
	if config == null:
		push_error("GameState: nao foi possivel carregar %s" % CONFIG_PATH)
		config = GameConfig.new()
	reset_run()


## Reinicia a partida do zero (rodada 1, 6h, status cheios).
func reset_run() -> void:
	round_number = 1
	phase = Phase.DAY
	game_hour = config.day_start_hour
	health = config.max_health
	hunger = 100.0
	thirst = 100.0
	sanity = 100.0
	is_dead = false
	EventBus.vida_mudou.emit(health)
	EventBus.fome_mudou.emit(hunger)
	EventBus.sede_mudou.emit(thirst)
	inventory.clear()
	weapons.clear()
	equipped_index = 0
	loot_remaining.clear()
	_day_elapsed = 0.0
	_night_elapsed = 0.0
	_last_minute = -1
	running = true
	EventBus.dia_comecou.emit(round_number)


func _process(delta: float) -> void:
	if not running:
		return
	delta *= debug_speed
	_tick_status(delta)
	if phase == Phase.DAY:
		_tick_day(delta)
	else:
		_tick_night(delta)
	_emit_hour_if_minute_changed()


## Fome e sede caem com o tempo. Em zero, causam dano gradual a vida.
func _tick_status(delta: float) -> void:
	if is_dead:
		return
	var cycle := config.day_duration_seconds + config.night_duration_seconds
	_set_hunger(hunger - config.hunger_loss_per_round / cycle * delta)
	_set_thirst(thirst - config.thirst_loss_per_round / cycle * delta)
	if hunger <= 0.0:
		take_damage(config.starvation_damage_per_second * delta, "fome")
	if thirst <= 0.0:
		take_damage(config.dehydration_damage_per_second * delta, "sede")


func _set_hunger(value: float) -> void:
	value = clampf(value, 0.0, 100.0)
	var changed := int(ceil(value)) != int(ceil(hunger))
	hunger = value
	if changed:
		EventBus.fome_mudou.emit(hunger)


func _set_thirst(value: float) -> void:
	value = clampf(value, 0.0, 100.0)
	var changed := int(ceil(value)) != int(ceil(thirst))
	thirst = value
	if changed:
		EventBus.sede_mudou.emit(thirst)


## Mata o jogador na hora (ex.: fora de casa quando a noite chega).
func kill(cause: String) -> void:
	if is_dead:
		return
	health = 0.0
	is_dead = true
	EventBus.vida_mudou.emit(health)
	EventBus.jogador_morreu.emit(cause)


# --- mochila ---

## Quantos itens a mochila carrega agora (armas contam como 1 cada).
func get_backpack_used() -> int:
	var total := weapons.size()
	for amount in inventory.values():
		total += int(amount)
	return total


func get_free_space() -> int:
	return maxi(0, config.backpack_capacity - get_backpack_used())


## Adiciona ate onde cabe na mochila. Retorna quantos entraram.
func try_add_item(item_id: String, amount: int = 1) -> int:
	var added := mini(amount, get_free_space())
	if added > 0:
		add_item(item_id, added)
	return added


## Adiciona uma arma se couber. Retorna false se a mochila esta cheia.
func try_add_weapon(weapon_id: String) -> bool:
	if get_free_space() < 1:
		return false
	add_weapon(weapon_id)
	return true


# --- mapas e loot ---

func get_map_data(map_id: String) -> MapData:
	return load("res://data/maps/%s.tres" % map_id) as MapData


func get_spot_remaining(map_id: String, index: int, full_amount: int) -> int:
	var spots: Dictionary = loot_remaining.get(map_id, {})
	return int(spots.get(index, full_amount))


func set_spot_remaining(map_id: String, index: int, amount: int) -> void:
	if not loot_remaining.has(map_id):
		loot_remaining[map_id] = {}
	loot_remaining[map_id][index] = amount


## true se nao sobrou nenhum item no mapa.
func is_map_exhausted(map: MapData) -> bool:
	for i in map.loot.size():
		if get_spot_remaining(map.id, i, int(map.loot[i]["amount"])) > 0:
			return false
	return true


## Nome para mostrar de um item ou arma.
func get_display_name(kind: String, item_id: String) -> String:
	if kind == "weapon":
		var data := get_weapon_data(item_id)
		return data.display_name if data != null else item_id
	return ITEM_NAMES.get(item_id, item_id)


## Cura vida, sem passar do maximo.
func heal(amount: float) -> void:
	if is_dead:
		return
	health = minf(health + amount, config.max_health)
	EventBus.vida_mudou.emit(health)


## Come: recupera fome e cura um pouco. Retorna false (sem gastar o item) se
## nao ha comida, se o jogador morreu ou se nao ha nada a recuperar.
func use_food() -> bool:
	if is_dead or get_item_count(ITEM_FOOD) < 1:
		return false
	if hunger >= 100.0 and health >= config.max_health:
		return false
	remove_item(ITEM_FOOD)
	_set_hunger(hunger + config.food_hunger_restore)
	heal(config.food_heal)
	return true


## Bebe agua: recupera sede e cura um pouco. Mesmas regras de use_food().
func use_water() -> bool:
	if is_dead or get_item_count(ITEM_WATER) < 1:
		return false
	if thirst >= 100.0 and health >= config.max_health:
		return false
	remove_item(ITEM_WATER)
	_set_thirst(thirst + config.water_thirst_restore)
	heal(config.water_heal)
	return true


## Usa um kit de vida: cura bastante. Nao gasta se a vida ja esta cheia.
func use_medkit() -> bool:
	if is_dead or get_item_count(ITEM_MEDKIT) < 1:
		return false
	if health >= config.max_health:
		return false
	remove_item(ITEM_MEDKIT)
	heal(config.medkit_heal)
	return true


## Tira vida do jogador. Ao chegar a zero, emite jogador_morreu uma unica vez.
func take_damage(amount: float, cause: String = "vampiro") -> void:
	if is_dead:
		return
	health = maxf(health - amount, 0.0)
	EventBus.vida_mudou.emit(health)
	if health <= 0.0:
		is_dead = true
		EventBus.jogador_morreu.emit(cause)


## Estado da partida para o salvamento (sem as barricadas, que ficam na casa).
func to_save_dict() -> Dictionary:
	return {
		"version": 1,
		"round": round_number,
		"health": health,
		"hunger": hunger,
		"thirst": thirst,
		"sanity": sanity,
		"inventory": inventory.duplicate(),
		"weapons": weapons.duplicate(true),
		"equipped_index": equipped_index,
		"loot_remaining": loot_remaining.duplicate(true),
	}


## Restaura uma partida salva: comeca o DIA da rodada salva, as 6h.
func apply_save_dict(data: Dictionary) -> void:
	round_number = int(data.get("round", 1))
	phase = Phase.DAY
	game_hour = config.day_start_hour
	_day_elapsed = 0.0
	_night_elapsed = 0.0
	_last_minute = -1
	is_dead = false
	health = float(data.get("health", config.max_health))
	hunger = float(data.get("hunger", 100.0))
	thirst = float(data.get("thirst", 100.0))
	sanity = float(data.get("sanity", 100.0))
	inventory.clear()
	for key in data.get("inventory", {}):
		inventory[key] = int(data["inventory"][key])
	weapons.clear()
	for w in data.get("weapons", []):
		weapons.append({"id": String(w["id"]), "durability": int(w["durability"])})
	equipped_index = int(data.get("equipped_index", 0))
	if equipped_index >= weapons.size():
		equipped_index = 0
	loot_remaining.clear()
	for map_id in data.get("loot_remaining", {}):
		loot_remaining[map_id] = {}
		for index in data["loot_remaining"][map_id]:
			loot_remaining[map_id][int(index)] = int(data["loot_remaining"][map_id][index])
	running = true
	EventBus.vida_mudou.emit(health)
	EventBus.fome_mudou.emit(hunger)
	EventBus.sede_mudou.emit(thirst)
	EventBus.inventario_mudou.emit()
	EventBus.arma_mudou.emit()
	EventBus.dia_comecou.emit(round_number)


## Dados da rodada (vampiros). Retorna null se nao existir.
func get_round_data(round: int) -> RoundData:
	var path := "res://data/rounds/round_%d.tres" % round
	if not ResourceLoader.exists(path):
		return null
	return load(path) as RoundData


## Pula o dia: o relogio vai ate skip_day_target_hour (18h30) e fome e sede
## caem como se o tempo tivesse passado (sanidade seria conservada, v2).
## Retorna false se nao e dia ou se ja passou desse horario.
func skip_day() -> bool:
	if phase != Phase.DAY or is_dead or game_hour >= config.skip_day_target_hour:
		return false
	var hours := config.skip_day_target_hour - game_hour
	var hours_per_second := (config.day_end_hour - config.day_start_hour) / config.day_duration_seconds
	var seconds := hours / hours_per_second
	advance_hours(hours)
	_tick_status(seconds * config.skip_day_status_factor)
	return true


## Carrega os dados de uma arma pelo id (arquivo em data/weapons/).
func get_weapon_data(weapon_id: String) -> WeaponData:
	return load("res://data/weapons/%s.tres" % weapon_id) as WeaponData


## Adiciona uma arma nova, com a durabilidade cheia.
func add_weapon(weapon_id: String) -> void:
	var data := get_weapon_data(weapon_id)
	if data == null:
		push_error("GameState: arma desconhecida '%s'" % weapon_id)
		return
	weapons.append({"id": weapon_id, "durability": data.max_durability})
	EventBus.arma_mudou.emit()


## Dicionario da arma equipada, ou vazio se nao ha nenhuma.
func get_equipped_weapon() -> Dictionary:
	if weapons.is_empty():
		return {}
	return weapons[equipped_index]


func get_equipped_weapon_data() -> WeaponData:
	var equipped := get_equipped_weapon()
	if equipped.is_empty():
		return null
	return get_weapon_data(equipped["id"])


## Troca para a proxima arma da lista.
func cycle_weapon() -> void:
	if weapons.size() < 2:
		return
	equipped_index = (equipped_index + 1) % weapons.size()
	EventBus.arma_mudou.emit()


## Gasta 1 de durabilidade da arma equipada. Se chegar a zero, ela quebra,
## sai da lista e a proxima (se houver) fica equipada.
func wear_equipped_weapon() -> void:
	if weapons.is_empty():
		return
	var weapon := weapons[equipped_index]
	weapon["durability"] = int(weapon["durability"]) - 1
	if weapon["durability"] <= 0:
		var broken_id: String = weapon["id"]
		weapons.remove_at(equipped_index)
		if equipped_index >= weapons.size():
			equipped_index = 0
		EventBus.arma_quebrou.emit(broken_id)
	EventBus.arma_mudou.emit()


## Quantidade de um item na mochila.
func get_item_count(item_id: String) -> int:
	return int(inventory.get(item_id, 0))


func add_item(item_id: String, amount: int = 1) -> void:
	inventory[item_id] = get_item_count(item_id) + amount
	EventBus.inventario_mudou.emit()


## Remove itens. Retorna false (sem remover nada) se nao houver o bastante.
func remove_item(item_id: String, amount: int = 1) -> bool:
	if get_item_count(item_id) < amount:
		return false
	var restante := get_item_count(item_id) - amount
	if restante == 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = restante
	EventBus.inventario_mudou.emit()
	return true


## Hora do relogio em 0-24, pronta para exibir.
func get_clock_hour() -> float:
	return fmod(game_hour, 24.0)


## Texto "HH:MM" do relogio.
func get_time_string() -> String:
	var total_minutes := _clock_minute()
	return "%02d:%02d" % [total_minutes / 60, total_minutes % 60]


func is_day() -> bool:
	return phase == Phase.DAY


func is_night() -> bool:
	return phase == Phase.NIGHT


## Fracao (0 a 1) da noite ja decorrida.
func get_night_progress() -> float:
	return clampf(_night_elapsed / config.night_duration_seconds, 0.0, 1.0)


func _tick_day(delta: float) -> void:
	_day_elapsed += delta
	_apply_day_progress()


## Avanca o relogio do dia em horas de jogo (viagem de ida e volta).
## Se passar das 19h, a noite comeca. Nao faz nada a noite.
func advance_hours(hours: float) -> void:
	if phase != Phase.DAY:
		return
	var hours_per_second := (config.day_end_hour - config.day_start_hour) / config.day_duration_seconds
	_day_elapsed += hours / hours_per_second
	_apply_day_progress()
	_emit_hour_if_minute_changed()


func _apply_day_progress() -> void:
	var progress := clampf(_day_elapsed / config.day_duration_seconds, 0.0, 1.0)
	game_hour = config.day_start_hour + progress * (config.day_end_hour - config.day_start_hour)
	if _day_elapsed >= config.day_duration_seconds:
		_begin_night()


func _tick_night(delta: float) -> void:
	_night_elapsed += delta
	var night_span_hours := (24.0 - config.day_end_hour) + config.day_start_hour
	game_hour = config.day_end_hour + get_night_progress() * night_span_hours
	if _night_elapsed >= config.night_duration_seconds:
		_end_night()


func _begin_night() -> void:
	phase = Phase.NIGHT
	game_hour = config.day_end_hour
	_night_elapsed = 0.0
	EventBus.noite_comecou.emit(round_number)


func _end_night() -> void:
	if round_number >= config.total_rounds:
		running = false
		EventBus.ultima_noite_terminou.emit()
		return
	round_number += 1
	phase = Phase.DAY
	game_hour = config.day_start_hour
	_day_elapsed = 0.0
	_night_elapsed = 0.0
	EventBus.dia_comecou.emit(round_number)


func _emit_hour_if_minute_changed() -> void:
	var minute := _clock_minute()
	if minute != _last_minute:
		_last_minute = minute
		EventBus.hora_mudou.emit(get_clock_hour())


## Minuto do dia (0-1439). O pequeno acrescimo evita que erro de ponto
## flutuante mostre 12:29 quando deveria ser 12:30.
func _clock_minute() -> int:
	return int(floor(get_clock_hour() * 60.0 + 0.001)) % 1440
