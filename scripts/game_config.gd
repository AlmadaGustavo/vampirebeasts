class_name GameConfig
extends Resource
## Valores de balanceamento e de tempo da v1.
## Edite data/game_config.tres no editor da Godot (Inspetor) para ajustar,
## sem mexer em codigo.

@export_group("Rodadas")
## Numero total de rodadas (GDD: 7).
@export var total_rounds: int = 7

@export_group("Relogio")
## Hora de jogo em que o dia comeca (GDD: 6h).
@export var day_start_hour: float = 6.0
## Hora de jogo em que o dia termina e a noite comeca (GDD: 19h).
@export var day_end_hour: float = 19.0
## Duracao real do dia, em segundos (GDD: 5 min = 300 s). Valor inicial.
@export var day_duration_seconds: float = 300.0
## Duracao real da noite, em segundos (GDD: 5 min = 300 s). Valor inicial.
@export var night_duration_seconds: float = 300.0
## Hora em que o dia pulado termina (GDD: 18h30). Usado em etapa futura.
@export var skip_day_target_hour: float = 18.5

@export_group("Jogador")
## Velocidade de movimento em pixels por segundo (provisorio, a ajustar).
@export var player_speed: float = 70.0

@export_group("Barricadas")
## Quantos golpes uma barricada aguenta (GDD: "X golpes", valor pendente).
## PROVISORIO: 10 apenas para testar.
@export var barricade_max_hits: int = 10
## Quanto uma barricada recupera ao ser reparada, em golpes (gasta 1 item).
## PROVISORIO: igual ao maximo, ou seja, o reparo recupera tudo. O GDD ainda
## nao define esse valor.
@export var barricade_repair_hits: int = 10

@export_group("Vampiros")
## Todos PROVISORIOS (o GDD ainda nao define numeros). Na v1 final, forca e
## quantidade crescem por rodada.
## Velocidade em pixels por segundo (vampiros sao lentos).
@export var vampire_speed: float = 25.0
## Vida do vampiro (usada no combate, etapa 5).
@export var vampire_max_hp: float = 3.0
## Dano que cada golpe do vampiro causa na barricada (em golpes).
@export var vampire_barricade_damage: float = 1.0
## Segundos entre um golpe e outro na barricada.
@export var vampire_barricade_hit_interval: float = 1.5
## Dano que o vampiro causa ao jogador dentro da casa.
@export var vampire_player_damage: float = 10.0
## Segundos entre um ataque e outro ao jogador.
@export var vampire_player_attack_interval: float = 1.5
## Distancia (px) em que o vampiro alcanca o jogador.
@export var vampire_attack_range: float = 12.0

@export_group("Status")
## Todos PROVISORIOS (o GDD nao define os numeros de fome, sede e cura).
## Vida maxima do jogador.
@export var max_health: float = 100.0
## Quanto a fome cai por rodada completa (dia + noite), em pontos de 0 a 100.
@export var hunger_loss_per_round: float = 25.0
## Quanto a sede cai por rodada completa.
@export var thirst_loss_per_round: float = 35.0
## Dano a vida por segundo enquanto a fome esta em zero (GDD: dano gradual).
@export var starvation_damage_per_second: float = 0.5
## Dano a vida por segundo enquanto a sede esta em zero.
@export var dehydration_damage_per_second: float = 0.5
## Comida: quanto de fome recupera e quanto de vida cura (cura MENOS que o kit).
@export var food_hunger_restore: float = 30.0
@export var food_heal: float = 5.0
## Agua: quanto de sede recupera e quanto de vida cura (cura MENOS que o kit).
@export var water_thirst_restore: float = 30.0
@export var water_heal: float = 5.0
## Kit de vida: quanto cura (GDD: cura mais que comida e agua).
@export var medkit_heal: float = 50.0

@export_group("Mochila")
## Quantos itens (somando tudo, armas inclusas) o jogador carrega.
## PROVISORIO: o GDD ainda nao define a capacidade.
@export var backpack_capacity: int = 12

@export_group("Pular o dia")
## Quanto fome e sede caem ao pular o dia, em relacao ao ritmo normal do tempo
## (1.0 = o mesmo que passar o dia inteiro). PROVISORIO: o GDD ainda nao
## define esse valor.
@export var skip_day_status_factor: float = 1.0
