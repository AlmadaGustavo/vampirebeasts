extends Node
# Teste automatico da etapa 9 (parte 2): autosave ao fim de cada rodada e
# continuar a partida.

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("OK   ", msg)
	else:
		print("FAIL ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func make_main(auto: bool):
	var m = load("res://scenes/main.tscn").instantiate()
	m.show_menu = false
	m.show_tutorial = false
	get_tree().root.add_child(m)
	if auto and get_node("/root/SaveSystem").has_save():
		m.continue_run()
	return m

func run_one_round(gs) -> void:
	gs.config.day_duration_seconds = 4.0
	gs.config.night_duration_seconds = 4.0
	gs.running = true
	for i in 8:
		gs._process(1.0)
	gs.running = false
	gs.config.day_duration_seconds = 300.0
	gs.config.night_duration_seconds = 300.0

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	var save = get_node("/root/SaveSystem")
	save.delete_save()
	var main = make_main(false)
	await frames(2)
	gs.running = false
	var house = main._house
	check(not save.has_save(), "comeca sem salvamento")
	check(gs.round_number == 1, "rodada 1")

	# estado para guardar
	gs.add_item("comida", 5)
	gs.add_item("barricada", 2)
	gs.add_weapon("pedaco_de_pau")
	gs.add_weapon("cano")
	gs.weapons[0]["durability"] = 5
	gs.equipped_index = 1
	gs.hunger = 60.0
	gs.health = 80.0
	gs.set_spot_remaining("perto", 1, 0)
	gs.set_spot_remaining("medio", 2, 1)
	house.get_node("WindowTopA").restore_barricade(6.0)
	house.get_node("WindowRight").restore_barricade(10.0)

	# --- fim da rodada 1 => autosave ---
	run_one_round(gs)
	await frames(2)
	check(gs.round_number == 2, "chegou a rodada 2")
	check(save.has_save(), "autosave ao amanhecer da rodada 2")
	var data: Dictionary = save.load_run()
	check(int(data["round"]) == 2, "salvou a rodada 2")
	check(int(data["inventory"]["comida"]) == 5, "salvou a comida")
	check(data["barricades"]["WindowTopA"] == 6.0, "salvou a barricada da janela A (6)")
	check(not data["barricades"].has("WindowLeft") or data["barricades"]["WindowLeft"] == 0.0, "janela sem barricada salva como vazia")
	var hunger_saved: float = gs.hunger
	var health_saved: float = gs.health

	# --- fechar e abrir de novo: continua sozinho ---
	main.free()
	gs.reset_run()    # simula abrir o jogo de novo
	gs.running = false
	check(gs.round_number == 1 and gs.get_item_count("comida") == 0, "estado zerado antes de abrir")
	var main2 = make_main(true)
	await frames(2)
	gs.running = false
	check(gs.round_number == 2 and gs.is_day() and near_hour(gs), "retomou a rodada 2, de dia, as 6h")
	check(gs.get_item_count("comida") == 5 and gs.get_item_count("barricada") == 2, "mochila restaurada")
	check(gs.weapons.size() == 2 and gs.weapons[0]["durability"] == 5 and gs.equipped_index == 1, "armas, durabilidade e arma equipada restauradas")
	check(absf(gs.hunger - hunger_saved) < 0.5 and absf(gs.health - health_saved) < 0.01, "vida e fome restauradas (%.1f / %.1f)" % [gs.health, gs.hunger])
	check(gs.get_spot_remaining("perto", 1, 99) == 0 and gs.get_spot_remaining("medio", 2, 99) == 1, "loot ja coletado continua coletado (chaves inteiras)")
	var h2 = main2._house
	check(h2.get_node("WindowTopA").barricade_hp == 6.0 and h2.get_node("WindowRight").barricade_hp == 10.0, "barricadas restauradas")
	check(not h2.get_node("WindowLeft").has_barricade(), "janela sem barricada continua sem")
	check(main2._banner.text.contains("retomada"), "aviso de partida retomada (%s)" % main2._banner.text)

	# --- retomar nao grava de novo por cima sem querer ---
	var before := FileAccess.get_modified_time(save.SAVE_PATH)
	await frames(3)
	check(FileAccess.get_modified_time(save.SAVE_PATH) == before, "retomar nao reescreve o salvamento")

	# --- proxima rodada sobrescreve ---
	run_one_round(gs)
	await frames(2)
	check(int(save.load_run()["round"]) == 3, "fim da rodada 2: salvou a rodada 3")

	# --- morte apaga o salvamento ---
	gs.take_damage(1000.0)
	await frames(2)
	check(not save.has_save(), "a morte apaga o salvamento")
	main2._end_screen.restart_button.pressed.emit()
	await frames(2)
	check(gs.round_number == 1 and not save.has_save(), "recomecou do zero, sem salvamento")

	# --- F8 apaga o salvamento e recomeca ---
	gs.running = false
	run_one_round(gs)
	await frames(2)
	check(save.has_save() and gs.round_number == 2, "novo autosave na rodada 2")
	var f8 := InputEventKey.new()
	f8.physical_keycode = KEY_F8
	f8.pressed = true
	main2._unhandled_input(f8)
	await frames(2)
	check(not save.has_save() and gs.round_number == 1, "F8 apaga o salvamento e recomeca")

	# --- arquivo corrompido ---
	var f := FileAccess.open(save.SAVE_PATH, FileAccess.WRITE)
	f.store_string("isto nao e json")
	f.close()
	check(save.load_run().is_empty(), "salvamento invalido e ignorado")
	main2.free()
	var main3 = make_main(true)
	await frames(2)
	gs.running = false
	check(gs.round_number == 1 and not main3._house == null, "com salvamento invalido, comeca do zero")
	save.delete_save()

	# --- fim da 7a noite apaga o salvamento ---
	run_one_round(gs)
	await frames(2)
	check(save.has_save(), "salvamento de novo")
	get_node("/root/EventBus").ultima_noite_terminou.emit()
	await frames(2)
	check(not save.has_save(), "terminar o jogo apaga o salvamento")

	save.delete_save()
	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)

func near_hour(gs) -> bool:
	return absf(gs.game_hour - 6.0) < 0.1
