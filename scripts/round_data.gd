class_name RoundData
extends Resource
## Dados dos vampiros de uma rodada. Um arquivo por rodada em data/rounds/.
## TODOS os numeros sao PROVISORIOS (o GDD pede escalada por forca e
## quantidade, e o tamanho do sprite indicando a rodada).

## Quantos vampiros aparecem na noite.
@export var vampire_count: int = 3
@export var vampire_hp: float = 3.0
## Dano que cada ataque do vampiro causa ao jogador.
@export var vampire_player_damage: float = 8.0
## Dano de cada golpe do vampiro na barricada.
@export var vampire_barricade_damage: float = 1.0
@export var vampire_speed: float = 22.0
## Tamanho do sprite: 0 = pequeno, 1 = medio, 2 = grande.
@export_range(0, 2) var size_tier: int = 0
## Segundos entre um vampiro e o proximo (o primeiro vem apos 10 s).
@export var spawn_interval: float = 40.0
