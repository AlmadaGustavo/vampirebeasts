extends CanvasLayer
## HUD PROVISORIO (formas simples, sem sprites): relogio no canto direito,
## barras de vida, fome e sede no canto esquerdo, arma equipada e itens
## embaixo. O HUD final vem com os sprites.

@onready var clock_label: Label = $ClockLabel
@onready var weapon_label: Label = $WeaponLabel
@onready var items_label: Label = $ItemsLabel
@onready var health_bar: StatBar = $HealthBar
@onready var hunger_bar: StatBar = $HungerBar
@onready var thirst_bar: StatBar = $ThirstBar


func _ready() -> void:
	for label in [clock_label, weapon_label, items_label]:
		label.add_theme_font_size_override("font_size", 10)
	EventBus.hora_mudou.connect(_on_hora_mudou)
	EventBus.vida_mudou.connect(_on_vida_mudou)
	EventBus.fome_mudou.connect(func(v: float): hunger_bar.value = v)
	EventBus.sede_mudou.connect(func(v: float): thirst_bar.value = v)
	EventBus.arma_mudou.connect(_on_arma_mudou)
	EventBus.inventario_mudou.connect(_on_inventario_mudou)
	_on_hora_mudou(GameState.get_clock_hour())
	_on_vida_mudou(GameState.health)
	hunger_bar.value = GameState.hunger
	thirst_bar.value = GameState.thirst
	_on_arma_mudou()
	_on_inventario_mudou()


func _on_hora_mudou(_hora: float) -> void:
	clock_label.text = GameState.get_time_string()


func _on_vida_mudou(valor: float) -> void:
	health_bar.value = valor / GameState.config.max_health * 100.0
	health_bar.label_text = "Vida %d%s" % [int(ceil(valor)), "  (morreu)" if valor <= 0.0 else ""]


func _on_arma_mudou() -> void:
	var equipped := GameState.get_equipped_weapon()
	if equipped.is_empty():
		weapon_label.text = "Sem arma"
		return
	var data := GameState.get_weapon_data(equipped["id"])
	weapon_label.text = "%s  %d/%d" % [data.display_name, equipped["durability"], data.max_durability]
	if GameState.weapons.size() > 1:
		weapon_label.text += "  [Q] troca"


func _on_inventario_mudou() -> void:
	items_label.text = "[1] comida %d   [2] água %d   [3] kit %d   barricadas %d" % [
		GameState.get_item_count(GameState.ITEM_FOOD),
		GameState.get_item_count(GameState.ITEM_WATER),
		GameState.get_item_count(GameState.ITEM_MEDKIT),
		GameState.get_item_count(GameState.ITEM_BARRICADE),
	]
