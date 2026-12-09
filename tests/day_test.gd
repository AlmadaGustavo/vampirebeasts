extends Node
# Teste automatico da etapa 8: porta, menu de destino, mapas, coleta, mochila,
# viagem, volta e morte por atraso ou pela noite.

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

func near(a: float, b: float, tol: float = 0.06) -> bool:
	return absf(a - b) <= tol

func restart(main) -> void:
	main.start_new_run()
	await frames(2)

func open_menu_and_go(main, house, map_id: String) -> void:
	var player: Player = house.get_node("Player")
	player.position = Vector2(240, 222)
	await frames(3)
	player.try_interact()
	await frames(2)
	main._destination_menu.option_buttons[map_id].pressed.emit()
	await frames(2)

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	get_node("/root/SaveSystem").delete_save()
	var main = load("res://scenes/main.tscn").instantiate()
	main.show_menu = false
	main.show_tutorial = false
	get_tree().root.add_child(main)
	await frames(2)
	var house = main._house
	var player: Player = house.get_node("Player")

	# --- mapas e dados ---
	var sizes := []
	for id in gs.MAP_IDS:
		var d = gs.get_map_data(id)
		check(d != null and d.loot.size() > 0, "mapa '%s' carrega (%d entradas, ida %.0fh)" % [id, d.loot.size(), d.travel_hours])
		sizes.append(d.room_size.x)
	check(sizes[0] < sizes[1] and sizes[1] < sizes[2], "mapa mais longe e maior")
	check(gs.get_map_data("perto").travel_hours == 1.0 and gs.get_map_data("medio").travel_hours == 2.0 and gs.get_map_data("longe").travel_hours == 3.0, "custos de ida: 1h, 2h, 3h")
	var kits := []
	for id in gs.MAP_IDS:
		for e in gs.get_map_data(id).loot:
			if e["id"] == "kit_vida":
				kits.append(e["amount"])
	check(kits[0] < kits[1] and kits[1] < kits[2], "quantidade de kits cresce com a distancia (%s)" % str(kits))

	# --- porta da casa ---
	var door: HouseDoor = house.get_node("HouseDoor")
	player.position = Vector2(240, 222)
	await frames(3)
	check(player.get_nearest_interactable() == door, "jogador perto da porta")
	check(door.get_prompt() == "[E] Sair", "de dia a porta oferece sair")

	# --- menu de destino ---
	player.try_interact()
	await frames(2)
	check(main._destination_menu != null and get_tree().paused, "E na porta abre o menu e pausa o jogo")
	check(main._destination_menu.option_buttons.size() == 3, "menu com 3 destinos")
	main._destination_menu.cancel_button.pressed.emit()
	await frames(2)
	check(main._destination_menu == null and not get_tree().paused, "cancelar fecha o menu e despausa")
	check(near(gs.game_hour, 6.0, 0.1), "cancelar nao gasta tempo (%.2f)" % gs.game_hour)

	# --- viagem ao mapa perto ---
	var wa: HouseWindow = house.get_node("WindowTopA")
	gs.add_item("barricada", 1)
	player.position = Vector2(150, 70)
	await frames(3)
	player.try_interact()
	wa.take_hit(3.0)
	check(wa.get_percent() == 70, "barricada da casa em 70%")
	await open_menu_and_go(main, house, "perto")
	check(main._map != null and main._map.data.id == "perto", "chegou no mapa perto")
	check(not house.is_inside_tree(), "a casa sai da tela mas fica guardada")
	check(near(gs.game_hour, 7.0, 0.1), "ida consumiu 1h (%.2f)" % gs.game_hour)
	var map: DayMap = main._map
	var mplayer: Player = map.player
	check(mplayer != null and map.spots.size() == gs.get_map_data("perto").loot.size(), "mapa tem jogador e %d pontos de loot" % map.spots.size())

	# --- posicoes dentro da sala e estaveis ---
	var rect := map.get_room_rect()
	var inside := true
	var positions := []
	for s in map.spots:
		positions.append(s.position)
		if not rect.grow(-10).has_point(s.position):
			inside = false
	check(inside, "todo o loot fica dentro da sala")

	# --- coleta ---
	var first: LootSpot = null
	for s in map.spots:
		if s.entry["id"] == "pedaco_de_pau":
			first = s
	var first_index: int = first.index
	mplayer.position = first.position + Vector2(4, 0)
	await frames(3)
	check(mplayer.get_nearest_interactable() == first, "perto do item ele fica interativo")
	check(first.get_prompt().contains("Pegar"), "texto de ajuda: %s" % first.get_prompt())
	var weapons_before: int = gs.weapons.size()
	mplayer.try_interact()
	check(gs.weapons.size() == weapons_before + 1, "pegou a arma")
	check(first.get_remaining() == 0, "ponto esgotado")

	var container: LootSpot = null
	var plank: LootSpot = null
	var food: LootSpot = null
	for s in map.spots:
		if s.entry["container"]:
			container = s
		elif s.entry["id"] == "barricada":
			plank = s
		elif s.entry["id"] == "comida":
			food = s
	check(container.get_prompt().contains("Vasculhar"), "container pede vasculhar")
	var kits_before: int = gs.get_item_count("kit_vida")
	container.interact(mplayer)
	check(gs.get_item_count("kit_vida") == kits_before + 1, "vasculhou e achou o kit")
	check(container.get_prompt() == "Vazio", "container fica vazio")

	# --- mochila limitada ---
	gs.inventory.clear(); gs.weapons.clear()
	check(gs.get_backpack_used() == 0 and gs.get_free_space() == gs.config.backpack_capacity, "mochila vazia")
	gs.add_item("comida", 10)
	check(gs.get_free_space() == 2, "capacidade 12: sobram 2")
	plank.interact(mplayer)   # barricada x2 => cabe
	check(gs.get_item_count("barricada") == 2 and gs.get_free_space() == 0, "mochila cheia")
	gs.set_spot_remaining("perto", plank.index, 2)
	plank.interact(mplayer)
	check(plank.get_remaining() == 2 and plank.get_prompt() == "Mochila cheia", "cheia: nada entra e avisa")
	gs.inventory.erase("comida")
	gs.add_item("comida", 9)
	plank.interact(mplayer)
	check(gs.get_item_count("barricada") == 3 and plank.get_remaining() == 1, "pegou so o que coube e deixou 1 no chao (restam %d)" % plank.get_remaining())
	check(not gs.try_add_weapon("taco"), "arma nao entra com a mochila cheia")

	# --- voltar para casa ---
	gs.inventory.clear()
	var exit: ExitDoor = map.exit_door
	mplayer.position = exit.position + Vector2(0, -8)
	await frames(3)
	check(mplayer.get_nearest_interactable() == exit, "perto da saida do mapa")
	check(exit.get_prompt().contains("Voltar"), "texto: %s" % exit.get_prompt())
	var hour_before: float = gs.game_hour
	mplayer.try_interact()
	await frames(2)
	check(main._map == null and house.is_inside_tree(), "voltou para a casa")
	check(near(gs.game_hour, hour_before + 1.0, 0.1), "volta consumiu mais 1h (%.2f)" % gs.game_hour)
	check(wa.get_percent() == 70, "a barricada da casa continua em 70%")
	check(gs.get_map_data("perto").loot.size() > 0 and gs.get_spot_remaining("perto", first_index, 1) == 0, "o que foi pego continua pego")

	# --- segunda visita: loot nao renova, posicoes iguais ---
	await open_menu_and_go(main, house, "perto")
	var map2: DayMap = main._map
	var same := true
	for i in map2.spots.size():
		if map2.spots[i].position != positions[i]:
			same = false
	check(same, "as posicoes do loot sao as mesmas na 2a visita")
	check(map2.spots[first_index].get_remaining() == 0, "loot pego nao reaparece")
	check(not gs.is_map_exhausted(gs.get_map_data("perto")), "mapa ainda tem itens")
	for i in gs.get_map_data("perto").loot.size():
		gs.set_spot_remaining("perto", i, 0)
	check(gs.is_map_exhausted(gs.get_map_data("perto")), "mapa esgotado")
	map2.exit_door.interact(map2.player)
	await frames(2)
	check(main._map == null, "voltou (mapa esgotado)")
	player = house.get_node("Player")
	player.position = Vector2(240, 222)
	await frames(3)
	player.try_interact()
	await frames(2)
	check(main._destination_menu.option_buttons["perto"].text.contains("esgotado"), "menu marca o mapa esgotado")
	main._destination_menu.cancel_button.pressed.emit()
	await frames(2)

	# --- ir para o mapa longe (3h) ---
	await restart(main)
	house = main._house
	var h0: float = gs.game_hour
	await open_menu_and_go(main, house, "longe")
	check(near(gs.game_hour, h0 + 3.0, 0.1), "longe: ida consome 3h (%.2f)" % gs.game_hour)
	check(main._map.data.id == "longe", "no mapa longe")

	# --- atraso: volta passa das 19h ---
	gs.advance_hours(11.0)   # passa das 19h com o jogador dentro do mapa
	await frames(2)
	check(gs.is_dead and main._end_screen.detail_label.text.contains("noite"), "noite chega com o jogador no mapa: morre")

	await restart(main)
	house = main._house
	await open_menu_and_go(main, house, "perto")
	gs.advance_hours(10.3)   # chega a ~17h20 dentro do mapa
	check(gs.is_day() and not gs.is_dead, "ainda de dia no mapa (%.2f)" % gs.game_hour)
	gs.advance_hours(0.7)   # ~18h
	var m: DayMap = main._map
	m.exit_door.interact(m.player)   # volta 1h => passa das 19h
	await frames(2)
	check(gs.is_dead and main._end_screen != null, "voltar tarde: morreu")
	check(main._end_screen.detail_label.text.contains("tempo"), "causa: nao chegou a tempo (%s)" % main._end_screen.detail_label.text)

	# --- limite exato: sair as 18h de um mapa perto chega as 19h => morre; 17h59 chega ---
	await restart(main)
	house = main._house
	await open_menu_and_go(main, house, "perto")
	var m2: DayMap = main._map
	gs.advance_hours(10.9)   # ~17h54
	check(gs.get_clock_hour() < 18.0 and not gs.is_dead, "17h54: ainda cabe voltar")
	m2.exit_door.interact(m2.player)
	await frames(2)
	check(not gs.is_dead and main._map == null, "voltou a tempo (%s)" % gs.get_time_string())

	# --- a noite chega com o jogador fora (tempo real) ---
	await restart(main)
	house = main._house
	await open_menu_and_go(main, house, "perto")
	gs.advance_hours(11.8)   # ~18h48 dentro do mapa
	check(gs.is_day() and not gs.is_dead, "18h48 ainda e dia")
	for i in 8:
		gs._process(1.0)
	await frames(2)
	check(gs.is_dead and main._end_screen.detail_label.text.contains("noite"), "19h fora de casa: morte (%s)" % main._end_screen.detail_label.text)

	# --- ida que ultrapassa 19h: chega e morre ---
	await restart(main)
	house = main._house
	gs.advance_hours(11.5)   # ~17h30 em casa
	await open_menu_and_go(main, house, "longe")   # 3h de ida => 20h30
	await frames(2)
	check(gs.is_dead, "ida que passa das 19h: morre ao chegar")

	# --- a noite nao tem botao de sair ---
	await restart(main)
	house = main._house
	gs.advance_hours(20.0)
	check(gs.is_night(), "e noite")
	var d2: HouseDoor = house.get_node("HouseDoor")
	check(d2.get_prompt() == "", "a noite a porta nao oferece nada")
	d2.interact(house.get_node("Player"))
	await frames(2)
	check(main._destination_menu == null and not get_tree().paused, "a noite o menu nao abre")

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
