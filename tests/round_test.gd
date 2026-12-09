extends Node
# Teste automatico da etapa 9 (parte 1): vampiros por rodada e pular o dia.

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

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	get_node("/root/SaveSystem").delete_save()

	# --- dados das 7 rodadas ---
	var prev = null
	var mono := true
	var tiers := []
	for r in range(1, 8):
		var d = gs.get_round_data(r)
		if d == null:
			mono = false
			continue
		if prev != null:
			if d.vampire_count < prev.vampire_count or d.vampire_hp < prev.vampire_hp or d.size_tier < prev.size_tier or d.spawn_interval > prev.spawn_interval:
				mono = false
		tiers.append(d.size_tier)
		prev = d
	check(tiers.size() == 7, "existem dados para as 7 rodadas")
	check(mono, "quantidade, vida e tamanho nunca diminuem; o intervalo nunca aumenta")
	check(tiers[0] == 0 and tiers[6] == 2, "comeca com vampiro pequeno e termina com grande (%s)" % str(tiers))
	check(gs.get_round_data(8) == null, "nao ha rodada 8")

	# --- spawner por rodada ---
	gs.reset_run(); gs.running = false
	var main = load("res://scenes/main.tscn").instantiate()
	main.show_menu = false
	main.show_tutorial = false
	get_tree().root.add_child(main)
	await frames(2)
	gs.running = false
	var house = main._house
	var spawner: NightSpawner = null
	for c in house.get_children():
		if c is NightSpawner:
			spawner = c
	check(spawner != null, "a casa tem um criador de vampiros")
	check(not spawner.is_active(), "de dia ele nao faz nada")

	for round_number in [1, 4, 7]:
		gs.round_number = round_number
		var rd = gs.get_round_data(round_number)
		spawner.start(round_number)
		for v in get_tree().get_nodes_in_group("vampires"):
			v.die()
		await frames(1)
		spawner.tick(5.0)
		check(get_tree().get_nodes_in_group("vampires").is_empty(), "rodada %d: nada aparece antes dos 10 s" % round_number)
		spawner.tick(5.0)
		check(get_tree().get_nodes_in_group("vampires").size() == 1, "rodada %d: o primeiro aparece aos 10 s" % round_number)
		for i in rd.vampire_count + 3:
			spawner.tick(rd.spawn_interval)
		var vs := get_tree().get_nodes_in_group("vampires")
		check(vs.size() == rd.vampire_count, "rodada %d: aparecem exatamente %d vampiros (%d)" % [round_number, rd.vampire_count, vs.size()])
		var v: Vampire = vs[0]
		var expected: float = [0.85, 1.15, 1.5][rd.size_tier]
		check(v.hp == rd.vampire_hp and v.speed == rd.vampire_speed and v.player_damage == rd.vampire_player_damage, "rodada %d: vampiros com vida %.0f, velocidade %.0f, dano %.0f" % [round_number, v.hp, v.speed, v.player_damage])
		check(near(v.size_scale, expected), "rodada %d: tamanho do sprite %.2f" % [round_number, v.size_scale])
		check(spawner.get_remaining() == 0, "rodada %d: acabaram os vampiros da noite" % round_number)

	# varias janelas sorteadas
	var windows := {}
	for v in get_tree().get_nodes_in_group("vampires"):
		windows[v.window.name] = true
	check(windows.size() >= 2, "os vampiros chegam por janelas diferentes (%d)" % windows.size())

	# --- a noite comeca e o amanhecer para tudo ---
	gs.reset_run(); gs.running = false
	for v in get_tree().get_nodes_in_group("vampires"):
		v.die()
	gs.running = true
	gs.config.day_duration_seconds = 4.0
	gs.config.night_duration_seconds = 4.0
	for i in 4:
		gs._process(1.0)
	check(gs.is_night() and spawner.is_active(), "ao anoitecer o criador comeca sozinho")
	for i in 4:
		gs._process(1.0)
	await frames(2)
	check(gs.is_day() and not spawner.is_active(), "ao amanhecer ele para")
	gs.config.day_duration_seconds = 300.0
	gs.config.night_duration_seconds = 300.0

	# --- pular o dia ---
	gs.reset_run(); gs.running = false
	check(near(gs.game_hour, 6.0, 0.01), "comeca as 6h")
	gs.hunger = 100.0; gs.thirst = 100.0
	check(gs.skip_day(), "pular o dia funciona")
	check(near(gs.game_hour, 18.5, 0.02), "relogio vai para 18h30 (%.2f)" % gs.game_hour)
	check(gs.is_day(), "ainda e dia (faltam 30 min)")
	check(near(gs.hunger, 100.0 - 25.0 * (12.5 * 23.0769 / 600.0), 0.3), "fome cai como o tempo normal (%.2f)" % gs.hunger)
	check(gs.thirst < gs.hunger, "sede cai mais que a fome (%.2f)" % gs.thirst)
	check(not gs.skip_day(), "nao da para pular de novo depois das 18h30")
	gs.running = true
	for i in 20:
		gs._process(1.0)
	gs.running = false
	check(gs.is_night(), "depois dos 30 min livres vem a noite")
	check(not gs.skip_day(), "a noite nao pode ser pulada")

	# --- menu de inventario: pular o dia em 2 passos ---
	await get_tree().process_frame
	main.start_new_run()
	await frames(2)
	gs.running = false
	var h0: float = gs.game_hour
	main._open_inventory()
	await frames(2)
	var inv = main._inventory_menu
	check(inv != null and get_tree().paused, "menu de inventario abre e pausa")
	check(inv.title_label.text.contains("0 / 12"), "mostra a mochila (%s)" % inv.title_label.text)
	check(not inv.skip_button.disabled, "de dia, em casa: pode pular")
	inv.skip_button.pressed.emit()
	check(inv.confirm_button.visible and not inv.skip_button.visible, "1o passo: aparece o botao de confirmar")
	check(near(gs.game_hour, h0, 0.01), "ainda nao pulou")
	inv.confirm_button.pressed.emit()
	await frames(2)
	check(near(gs.game_hour, 18.5, 0.05) and not get_tree().paused and main._inventory_menu == null, "2o passo: pulou o dia e despausou")

	main._open_inventory()
	await frames(2)
	check(main._inventory_menu.skip_button.disabled, "depois das 18h30 o botao fica desativado")
	main._inventory_menu.close_button.pressed.emit()
	await frames(2)
	check(main._inventory_menu == null and not get_tree().paused, "fechar despausa")

	# no mapa nao pode pular
	main.start_new_run()
	await frames(2)
	gs.running = false
	main._open_inventory()
	await frames(2)
	main._inventory_menu.close_button.pressed.emit()
	await frames(2)
	var player: Player = main._house.get_node("Player")
	player.position = Vector2(240, 222)
	await frames(3)
	player.try_interact()
	await frames(2)
	main._destination_menu.option_buttons["perto"].pressed.emit()
	await frames(2)
	main._open_inventory()
	await frames(2)
	check(main._inventory_menu.skip_button.disabled, "dentro de um mapa nao pode pular o dia")
	main._inventory_menu.close_button.pressed.emit()
	await frames(2)

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
