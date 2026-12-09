class_name NightSpawner
extends Node
## Cria os vampiros da noite, conforme os dados da rodada (data/rounds/).
## Cada vampiro aparece fora de uma janela sorteada. Filho da casa.
## PROVISORIO: o sorteio igual entre as 4 janelas e o atraso de 10 s para o
## primeiro vampiro sao suposicoes minhas.

const FIRST_SPAWN_DELAY := 10.0

var spawned_total: int = 0

var _active: bool = false
var _remaining: int = 0
var _timer: float = 0.0
var _round_data: RoundData


func _ready() -> void:
	EventBus.noite_comecou.connect(start)
	EventBus.dia_comecou.connect(func(_r: int): stop())


func _process(delta: float) -> void:
	tick(delta * GameState.debug_speed)


## Comeca a noite da rodada indicada.
func start(round_number: int) -> void:
	_round_data = GameState.get_round_data(round_number)
	if _round_data == null:
		return
	_remaining = _round_data.vampire_count
	_timer = FIRST_SPAWN_DELAY
	spawned_total = 0
	_active = true


func stop() -> void:
	_active = false
	_remaining = 0


func is_active() -> bool:
	return _active


func get_remaining() -> int:
	return _remaining


## Avanca o relogio do spawner (chamado todo quadro; os testes chamam na mao).
func tick(delta: float) -> void:
	if not _active or _remaining <= 0 or GameState.is_dead:
		return
	_timer -= delta
	while _timer <= 0.0 and _remaining > 0:
		_spawn_one()
		_remaining -= 1
		_timer += _round_data.spawn_interval


func _spawn_one() -> void:
	var house := get_parent()
	if house != null and house.has_method("spawn_vampire"):
		house.spawn_vampire(null, _round_data)
		spawned_total += 1
