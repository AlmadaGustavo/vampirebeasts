class_name MapData
extends Resource
## Dados de um mapa de coleta. Cada mapa e um arquivo em data/maps/.
## Todos os valores sao PROVISORIOS (tamanhos e quantidades de itens).

@export var id: String = ""
@export var display_name: String = ""
## Horas de jogo que a ida consome (a volta consome o mesmo).
@export var travel_hours: float = 1.0
## Tamanho da sala provisoria, em pixels.
@export var room_size: Vector2 = Vector2(240, 150)
## Itens do mapa. Cada entrada: {"kind": "item" ou "weapon", "id": String,
## "amount": int, "container": bool}. O loot e FINITO: nao se renova.
@export var loot: Array = []
