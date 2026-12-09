class_name WeaponData
extends Resource
## Dados de uma arma branca. Cada arma e um arquivo em data/weapons/.
## TODOS os numeros sao PROVISORIOS (o GDD ainda nao define dano nem
## durabilidade das tres armas).

@export var id: String = ""
@export var display_name: String = ""
## Dano causado a cada golpe que acerta.
@export var damage: float = 1.0
## Quantos golpes que ACERTAM a arma aguenta antes de quebrar.
@export var max_durability: int = 10
## Segundos entre um ataque e outro.
@export var attack_cooldown: float = 0.5
## Alcance do golpe, em pixels (a partir do centro do jogador).
@export var reach: float = 24.0
