extends Node
# Teste automatico da etapa 6: fome, sede, dano por fome/sede e itens de cura.

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("OK   ", msg)
	else:
		print("FAIL ", msg)
		fails += 1

func near(a: float, b: float, tol: float = 0.01) -> bool:
	return absf(a - b) <= tol

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	var eb = get_node("/root/EventBus")
	gs.reset_run()
	gs.running = false   # o teste chama _tick_status na mao
	var cfg = gs.config
	var cycle: float = cfg.day_duration_seconds + cfg.night_duration_seconds   # 600 s

	check(gs.health == 100.0 and gs.hunger == 100.0 and gs.thirst == 100.0, "comeca com tudo cheio")

	# --- queda com o tempo ---
	for i in 600:
		gs._tick_status(1.0)
	check(near(gs.hunger, 75.0), "fome cai 25 em uma rodada (%.2f)" % gs.hunger)
	check(near(gs.thirst, 65.0), "sede cai 35 em uma rodada (%.2f)" % gs.thirst)
	check(gs.health == 100.0, "sem dano enquanto fome e sede > 0")

	# --- sinais ---
	var fome_sig := [0]
	eb.fome_mudou.connect(func(_v): fome_sig[0] += 1)
	for i in 60:
		gs._tick_status(1.0)
	check(fome_sig[0] > 0 and fome_sig[0] < 60, "sinal fome_mudou so quando o valor inteiro muda (%d)" % fome_sig[0])

	# --- fome em zero causa dano gradual ---
	gs.reset_run(); gs.running = false
	gs.hunger = 0.0
	for i in 10:
		gs._tick_status(1.0)
	check(near(gs.health, 95.0), "fome em zero: -0.5/s => 95 apos 10 s (%.2f)" % gs.health)
	gs.thirst = 0.0
	for i in 10:
		gs._tick_status(1.0)
	check(near(gs.health, 85.0), "fome E sede em zero: -1/s => 85 apos mais 10 s (%.2f)" % gs.health)

	# --- morte por sede (so sede em zero) ---
	gs.reset_run(); gs.running = false
	gs.thirst = 0.0
	var cause := [""]
	eb.jogador_morreu.connect(func(c): cause[0] = c)
	for i in 250:
		gs._tick_status(1.0)
	check(gs.is_dead and cause[0] == "sede", "morre de sede ('%s')" % cause[0])
	var h: float = gs.hunger
	gs._tick_status(10.0)
	check(gs.hunger == h, "jogador morto nao gasta mais fome")

	# --- itens ---
	gs.reset_run(); gs.running = false
	check(not gs.use_food(), "sem comida nao come")
	gs.add_item("comida", 2); gs.add_item("agua", 2); gs.add_item("kit_vida", 2)

	check(not gs.use_food(), "comida nao e gasta com fome e vida cheias")
	check(gs.get_item_count("comida") == 2, "item preservado")

	gs.hunger = 40.0; gs.thirst = 40.0; gs.health = 60.0
	check(gs.use_food(), "come")
	check(near(gs.hunger, 70.0) and near(gs.health, 65.0), "comida: fome +30 e vida +5 (%.0f / %.0f)" % [gs.hunger, gs.health])
	check(gs.get_item_count("comida") == 1, "gastou 1 comida")

	check(gs.use_water(), "bebe")
	check(near(gs.thirst, 70.0) and near(gs.health, 70.0), "agua: sede +30 e vida +5 (%.0f / %.0f)" % [gs.thirst, gs.health])

	check(gs.use_medkit(), "usa kit")
	check(near(gs.health, 100.0), "kit cura 50, limitado ao maximo (%.0f)" % gs.health)
	check(not gs.use_medkit(), "kit nao e gasto com vida cheia")
	check(gs.get_item_count("kit_vida") == 1, "restou 1 kit")

	# kit cura mais que comida/agua
	check(cfg.medkit_heal > cfg.food_heal and cfg.medkit_heal > cfg.water_heal, "kit cura mais que comida e agua (regra do GDD)")

	# fome nao passa de 100
	gs.hunger = 95.0
	gs.use_food()
	check(gs.hunger == 100.0, "fome limitada a 100")

	# morto nao usa item
	gs.add_item("kit_vida", 1)
	gs.health = 10.0
	gs.take_damage(100.0)
	check(not gs.use_medkit(), "jogador morto nao usa item")

	# --- teclas 1, 2, 3 no jogador ---
	gs.reset_run(); gs.running = false
	var house = load("res://scenes/night/house.tscn").instantiate()
	house.debug_start_barricades = 0
	house.debug_start_weapons = false
	get_tree().root.add_child(house)
	await get_tree().physics_frame
	check(gs.get_item_count("comida") == 3 and gs.get_item_count("kit_vida") == 2, "casa de teste entrega comida, agua e kits")
	var player: Player = house.get_node("Player")
	gs.hunger = 50.0; gs.thirst = 50.0; gs.health = 50.0
	for pair in [[KEY_1, "comida"], [KEY_2, "agua"], [KEY_3, "kit_vida"]]:
		var e := InputEventKey.new()
		e.physical_keycode = pair[0]
		e.pressed = true
		player._unhandled_input(e)
		check(gs.get_item_count(pair[1]) < (2 if pair[1] == "kit_vida" else 3), "tecla %s usa '%s'" % [OS.get_keycode_string(pair[0]), pair[1]])

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
