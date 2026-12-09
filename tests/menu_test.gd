extends Node
# Teste automatico da etapa 10: menu inicial, opcoes, tutorial, pausa, audio e
# iluminacao da noite.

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

func cancel_event() -> InputEventAction:
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	return e

func make_wav() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var d := PackedByteArray()
	d.resize(44100)
	wav.data = d
	return wav

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	var save = get_node("/root/SaveSystem")
	var am = get_node("/root/AudioManager")
	var eb = get_node("/root/EventBus")
	save.delete_save()

	# ================= AUDIO =================
	check(AudioServer.get_bus_index("Musica") != -1 and AudioServer.get_bus_index("Efeitos") != -1, "existem os canais Musica e Efeitos")
	check(am.get_stream("vento") == null and am.get_stream("musica_noite") == null, "sem arquivos de som ainda (estrutura pronta)")
	am.play_day_ambience()
	am.play_night_music()
	am.play_sfx("impacto_barricada")
	check(am.get_playing_loop() == "", "sem arquivos: nao toca nada e nao da erro")

	am.register_stream("vento", make_wav())
	am.register_stream("musica_noite", make_wav())
	am.register_stream("impacto_barricada", make_wav())
	am.play_day_ambience()
	check(am.get_playing_loop() == "vento", "de dia toca o vento")
	am.play_night_music()
	check(am.get_playing_loop() == "musica_noite", "de noite toca a musica e o vento para")
	eb.barricada_atingida.emit()
	var sfx_playing := false
	for p in am._sfx:
		if p.playing:
			sfx_playing = true
	check(sfx_playing, "golpe na barricada toca o impacto")
	am.stop_all()
	check(am.get_playing_loop() == "", "stop_all para tudo")
	am._streams.erase("vento"); am._streams.erase("musica_noite"); am._streams.erase("impacto_barricada")

	# volumes
	am.set_volume("musica", 0.5)
	check(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musica")) - linear_to_db(0.5)) < 0.1, "volume da musica aplicado ao canal")
	check(FileAccess.file_exists("user://settings.cfg") and not save.has_save(), "volumes ficam em settings.cfg, separado do salvamento")
	am.volumes["musica"] = 0.1
	am.load_settings()
	check(absf(am.volumes["musica"] - 0.5) < 0.001, "volume gravado e recarregado")
	am.set_volume("musica", 0.8)

	# ================= MENU INICIAL =================
	var main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(2)
	var menu = main._menu
	check(menu != null and main._house == null, "abre no menu inicial, sem partida")
	check(not gs.running, "relogio parado no menu")
	check(menu.buttons["continue"].disabled, "sem salvamento: Continuar desativado")
	check(menu.buttons.has("new") and menu.buttons.has("controls") and menu.buttons.has("options") and menu.buttons.has("quit"), "botoes: novo jogo, controles, opcoes e sair")

	menu.buttons["controls"].pressed.emit()
	check(menu._panels["controls"].visible and not menu._panels["root"].visible, "controles abre o painel de comandos")
	check(ControlsText.TEXT.contains("WASD") and ControlsText.TEXT.contains("Esc"), "painel lista os comandos")
	menu._unhandled_input(cancel_event())
	check(menu._panels["root"].visible, "Esc volta ao menu")

	menu.buttons["options"].pressed.emit()
	check(menu._panels["options"].visible and menu.sliders.size() == 3, "opcoes: 3 controles de volume")
	menu.sliders["efeitos"].value = 0.3
	check(absf(am.volumes["efeitos"] - 0.3) < 0.001, "mexer no controle muda o volume")
	am.set_volume("efeitos", 0.8)
	menu.buttons["options_back"].pressed.emit()

	# --- botao Sair (menu separado, para nao fechar o teste) ---
	var solo := GameMenu.new()
	get_tree().root.add_child(solo)
	var quit := [false]
	solo.quit_requested.connect(func(): quit[0] = true)
	solo.buttons["quit"].pressed.emit()
	check(quit[0], "Sair emite o pedido de fechar")
	solo.free()

	# ================= NOVO JOGO + TUTORIAL =================
	menu.buttons["new"].pressed.emit()
	await frames(2)
	check(main._menu == null and main._house != null, "Novo jogo cria a partida")
	check(main._tutorial != null and get_tree().paused, "o tutorial abre e pausa o jogo")
	var tut = main._tutorial
	check(tut.pages.size() >= 5, "tutorial com %d paginas" % tut.pages.size())
	check(tut.pages[1].contains("19h"), "explica o prazo das 19h")
	var all_text := " ".join(tut.pages)
	check(all_text.contains("Fome") and all_text.contains("barricada") and all_text.contains("vampiros"), "explica fome, barricadas e vampiros")
	check(not all_text.to_lower().contains("sanidade"), "nao fala de sanidade (fica para a v2)")
	check(tut.prev_button.disabled, "pagina 1: Anterior desativado")
	var hour0: float = gs.game_hour
	tut.next_button.pressed.emit()
	check(tut.page_index == 1 and not tut.prev_button.disabled, "Proximo avanca")
	tut.prev_button.pressed.emit()
	check(tut.page_index == 0, "Anterior volta")
	await frames(30)
	check(absf(gs.game_hour - hour0) < 0.001, "o relogio nao anda durante o tutorial")
	for i in tut.pages.size() - 1:
		tut.next_button.pressed.emit()
	check(tut.next_button.text == "Começar", "ultima pagina: botao Começar")
	tut.next_button.pressed.emit()
	await frames(2)
	check(main._tutorial == null and not get_tree().paused, "terminar o tutorial despausa")

	# restart mostra de novo (Opcao A) e pode pular
	gs.take_damage(1000.0)
	await frames(2)
	main._end_screen.restart_button.pressed.emit()
	await frames(2)
	check(main._tutorial != null and get_tree().paused, "partida nova mostra o tutorial de novo")
	main._tutorial.skip_button.pressed.emit()
	await frames(2)
	check(main._tutorial == null and not get_tree().paused, "pular o tutorial funciona")

	# ================= PAUSA =================
	main._unhandled_input(cancel_event())
	await frames(2)
	check(main._pause_menu != null and get_tree().paused, "Esc abre a pausa e pausa o jogo")
	var pm = main._pause_menu
	check(pm.buttons.has("resume") and pm.buttons.has("controls") and pm.buttons.has("menu") and pm.buttons.has("quit"), "pausa: retomar, comandos, menu inicial e sair")
	check(not pm.buttons.has("options"), "pausa nao tem opcoes de audio")
	pm.buttons["controls"].pressed.emit()
	check(pm._panels["controls"].visible, "pausa abre o tutorial de comandos")
	pm._unhandled_input(cancel_event())
	check(pm._panels["root"].visible, "Esc volta ao menu de pausa")
	pm.buttons["resume"].pressed.emit()
	await frames(2)
	check(main._pause_menu == null and not get_tree().paused, "Retomar despausa")

	main._unhandled_input(cancel_event())
	await frames(2)
	check(main._pause_menu != null, "Esc abre a pausa de novo")
	main._pause_menu._unhandled_input(cancel_event())
	await frames(2)
	check(main._pause_menu == null and not get_tree().paused, "Esc dentro da pausa retoma")

	# pausa nao abre por cima de outra tela
	main._open_inventory()
	await frames(2)
	main._unhandled_input(cancel_event())
	check(main._pause_menu == null, "nao abre a pausa por cima do inventario")
	main._inventory_menu.close_button.pressed.emit()
	await frames(2)

	# ================= MENU INICIAL pela pausa + CONTINUAR =================
	gs.config.day_duration_seconds = 4.0
	gs.config.night_duration_seconds = 4.0
	gs.running = true
	for i in 8:
		gs._process(1.0)
	gs.running = false
	gs.config.day_duration_seconds = 300.0
	gs.config.night_duration_seconds = 300.0
	await frames(2)
	check(save.has_save() and gs.round_number == 2, "autosave da rodada 2 existe")
	main._unhandled_input(cancel_event())
	await frames(2)
	main._pause_menu.buttons["menu"].pressed.emit()
	await frames(2)
	check(main._menu != null and main._house == null and main._pause_menu == null, "Menu inicial volta ao menu e fecha a partida")
	check(not get_tree().paused and not gs.running, "sem pausa e relogio parado")
	check(save.has_save(), "voltar ao menu nao apaga o salvamento")
	check(not main._menu.buttons["continue"].disabled, "Continuar ativo com salvamento")

	# novo jogo pede confirmacao quando ha salvamento
	main._menu.buttons["new"].pressed.emit()
	await frames(1)
	check(main._menu != null and main._menu.new_game_confirming, "com salvamento, Novo jogo pede confirmacao")
	check(main._menu.buttons["new"].text.contains("Confirmar"), "texto de confirmacao (%s)" % main._menu.buttons["new"].text)
	check(save.has_save(), "ainda nao apagou")
	main._menu._show_panel("controls")
	main._menu._show_panel("root")
	check(not main._menu.new_game_confirming, "sair do painel cancela a confirmacao")

	main._menu.buttons["continue"].pressed.emit()
	await frames(2)
	check(main._house != null and main._menu == null and gs.round_number == 2, "Continuar retoma a rodada 2")
	check(main._tutorial == null and not get_tree().paused, "continuar nao mostra o tutorial")

	# apagar com confirmacao
	main._unhandled_input(cancel_event())
	await frames(2)
	main._pause_menu.buttons["menu"].pressed.emit()
	await frames(2)
	main._menu.buttons["new"].pressed.emit()
	main._menu.buttons["new"].pressed.emit()
	await frames(2)
	check(not save.has_save() and gs.round_number == 1, "confirmar apaga o salvamento e comeca do zero")
	main._tutorial.skip_button.pressed.emit()
	await frames(2)

	# ================= ILUMINACAO =================
	var house = main._house
	var window: HouseWindow = house.get_node("WindowTopA")
	check(window._label.get_parent() is CanvasLayer, "textos de ajuda ficam fora da escuridao")
	check(house._ambient.color.is_equal_approx(Color.WHITE), "de dia: ambiente claro")
	check(house._lamps.size() == 2 and not house._lamps[0].enabled, "luzes apagadas de dia")
	gs.advance_hours(14.0)
	await frames(110)
	check(gs.is_night(), "e noite")
	check(house._ambient.color.r < 0.4 and house._ambient.color.b < 0.5, "de noite: ambiente escuro (%s)" % str(house._ambient.color))
	check(house._lamps[0].enabled and house._lamps[1].enabled, "lamparinas acesas de noite")
	gs._end_night()
	await frames(110)
	check(house._ambient.color.r > 0.95 and not house._lamps[0].enabled, "amanheceu: claro e luzes apagadas")

	save.delete_save()
	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
