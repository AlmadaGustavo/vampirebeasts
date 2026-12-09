extends Node
# Teste automatico da etapa 7: fluxo da partida (noite, amanhecer, morte,
# fim da 7a noite e reinicio).

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("OK   ", msg)
	else:
		print("FAIL ", msg)
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	var save = get_node("/root/SaveSystem")
	gs.config.day_duration_seconds = 4.0
	gs.config.night_duration_seconds = 4.0

	get_node("/root/SaveSystem").delete_save()
	var main = load("res://scenes/main.tscn").instantiate()
	main.show_menu = false
	main.show_tutorial = false
	get_tree().root.add_child(main)
	await frames(2)
	var house = main._house
	check(house != null and house.name == "House", "Main cria a casa")
	check(gs.round_number == 1 and gs.is_day(), "comeca na rodada 1, de dia")
	check(main._banner.text.contains("Rodada 1"), "aviso de rodada 1 (%s)" % main._banner.text)
	check(not get_tree().paused, "jogo nao esta pausado")

	# --- anoitece ---
	gs.running = true
	for i in 4:
		gs._process(1.0)
	check(gs.is_night(), "anoiteceu")
	check(main._banner.text == "Noite 1", "aviso de noite (%s)" % main._banner.text)

	# --- vampiros somem ao amanhecer ---
	var wa: HouseWindow = house.get_node("WindowTopA")
	var v1: Vampire = house.spawn_vampire_debug(wa)
	var v2: Vampire = house.spawn_vampire_debug(wa)
	await frames(1)
	check(get_tree().get_nodes_in_group("vampires").size() == 2 and wa.queue.size() == 2, "2 vampiros na fila")
	for i in 4:
		gs._process(1.0)
	await frames(2)
	check(gs.is_day() and gs.round_number == 2, "amanheceu: rodada 2")
	check(get_tree().get_nodes_in_group("vampires").is_empty(), "vampiros somem ao amanhecer")
	check(wa.queue.is_empty(), "fila da janela esvaziada")
	check(main._banner.text.contains("Rodada 2"), "aviso de rodada 2")

	# --- vai ate o fim da 7a noite ---
	var guard := 0
	while gs.running and guard < 200:
		gs._process(1.0)
		guard += 1
	await frames(2)
	check(gs.round_number == 7 and not gs.running, "relogio parou na rodada 7")
	check(main._end_screen != null and get_tree().paused, "tela de conclusao aberta e jogo pausado")
	check(main._end_screen.title_label.text.contains("Fim"), "titulo da conclusao (%s)" % main._end_screen.title_label.text)
	check(not gs.is_dead, "sobreviveu (nao morreu)")

	# --- reiniciar ---
	main._end_screen.restart_button.pressed.emit()
	await frames(2)
	check(not get_tree().paused and main._end_screen == null, "reiniciar fecha a tela e despausa")
	check(gs.round_number == 1 and gs.health == 100.0 and not gs.is_dead, "partida recomecou do zero")
	check(main._house != house and is_instance_valid(main._house), "casa nova criada")
	check(not is_instance_valid(house), "casa antiga removida")
	check(gs.get_item_count("barricada") == 0 and gs.weapons.is_empty(), "nova partida comeca de maos vazias")

	# --- morte por vampiro ---
	var f := FileAccess.open(save.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{}")
	f.close()
	check(save.has_save(), "salvamento de teste criado")
	gs.take_damage(1000.0)
	await frames(2)
	check(main._end_screen != null and get_tree().paused, "morte abre a tela e pausa o jogo")
	check(main._end_screen.title_label.text.contains("morreu"), "titulo: morreu")
	check(main._end_screen.detail_label.text.contains("vampiros"), "causa: vampiros (%s)" % main._end_screen.detail_label.text)
	check(not save.has_save(), "a morte apaga o salvamento")

	main._end_screen.restart_button.pressed.emit()
	await frames(2)
	check(gs.health == 100.0 and not gs.is_dead and not get_tree().paused, "recomecou depois da morte")

	# --- morte por fome ---
	gs.take_damage(1000.0, "fome")
	await frames(2)
	check(main._end_screen.detail_label.text.contains("fome"), "causa: fome (%s)" % main._end_screen.detail_label.text)
	main._end_screen.restart_button.pressed.emit()
	await frames(2)

	# --- uma morte so abre uma tela ---
	gs.take_damage(1000.0)
	await frames(1)
	var screen = main._end_screen
	gs.is_dead = false
	gs.take_damage(1000.0)
	await frames(1)
	check(main._end_screen == screen, "nao abre duas telas de fim")

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
