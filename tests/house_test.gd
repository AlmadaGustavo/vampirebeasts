extends Node
# Teste automatico das etapas 2 e 3: jogador, colisao, janela e barricada.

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

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	gs.reset_run()
	gs.running = false  # congela o relogio durante o teste

	var house = load("res://scenes/night/house.tscn").instantiate()
	get_tree().root.add_child(house)
	await frames(2)

	var player: Player = house.get_node("Player")
	var wins: Array = []
	for c in house.get_children():
		if c is HouseWindow:
			wins.append(c)
	check(wins.size() == 4, "a casa tem 4 janelas (%d)" % wins.size())
	check(gs.get_item_count("barricada") == 4, "jogador comeca com 4 barricadas de teste")
	check(house.get_node("Walls/WallBottom/SealedDoor") != null, "porta lacrada existe")

	# --- movimento ---
	var start := player.position
	Input.action_press("mover_direita")
	await frames(30)
	Input.action_release("mover_direita")
	var moved := player.position.x - start.x
	check(moved > 25.0 and moved < 40.0, "andou ~35 px em 0.5 s (%.1f)" % moved)

	# diagonal nao e mais rapida
	player.position = Vector2(240, 145)
	Input.action_press("mover_direita")
	Input.action_press("mover_baixo")
	await frames(30)
	Input.action_release("mover_direita")
	Input.action_release("mover_baixo")
	var diag := (player.position - Vector2(240, 145)).length()
	check(diag > 25.0 and diag < 40.0, "diagonal tem a mesma velocidade (%.1f)" % diag)

	# --- colisao com paredes ---
	player.position = Vector2(390, 145)
	Input.action_press("mover_direita")
	await frames(90)
	Input.action_release("mover_direita")
	check(player.position.x <= 405.5 + 0.5, "parede direita bloqueia (x=%.1f)" % player.position.x)

	player.position = Vector2(240, 210)
	Input.action_press("mover_baixo")
	await frames(120)
	Input.action_release("mover_baixo")
	check(player.position.y <= 229.5, "parede de baixo (porta lacrada) bloqueia (y=%.1f)" % player.position.y)

	player.position = Vector2(240, 80)
	Input.action_press("mover_cima")
	await frames(120)
	Input.action_release("mover_cima")
	check(player.position.y >= 60.5, "parede de cima bloqueia (y=%.1f)" % player.position.y)

	# --- interacao com a janela ---
	var w: HouseWindow = house.get_node("WindowTopA")
	player.position = Vector2(150, 70)
	await frames(3)
	check(player.get_nearest_interactable() == w, "janela detecta o jogador por perto")
	check(not w.has_barricade(), "janela comeca sem barricada")

	var ok := player.try_interact()
	check(ok and w.has_barricade(), "botao de acao coloca barricada")
	check(gs.get_item_count("barricada") == 3, "consumiu 1 item (restam %d)" % gs.get_item_count("barricada"))
	check(w.get_percent() == 100, "barricada nova = 100%%")

	player.try_interact()
	check(gs.get_item_count("barricada") == 3, "nao gasta item se ja ha barricada")

	# --- dano ---
	for i in 3:
		w.take_hit(1.0)
	check(w.get_percent() == 70, "3 golpes de 10 = 70%% (%d)" % w.get_percent())

	var broke := [false]
	w.barricade_broken.connect(func(_x): broke[0] = true)
	for i in 7:
		w.take_hit(1.0)
	check(not w.has_barricade(), "barricada quebra ao chegar a 0")
	check(broke[0], "sinal barricade_broken emitido")
	check(w.get_percent() == 0, "porcentagem 0 apos quebrar")

	# --- reconstruir ---
	player.try_interact()
	check(w.has_barricade() and gs.get_item_count("barricada") == 2, "reconstruiu gastando outro item")

	# --- reparar ---
	gs.inventory.clear()
	gs.add_item("barricada", 2)
	w.take_hit(4.0)
	check(w.get_percent() == 60, "barricada danificada em 60%% (%d)" % w.get_percent())
	player.try_interact()
	check(w.get_percent() == 100, "E repara a barricada danificada (%d%%)" % w.get_percent())
	check(gs.get_item_count("barricada") == 1, "reparo gastou 1 item (restam %d)" % gs.get_item_count("barricada"))
	player.try_interact()
	check(gs.get_item_count("barricada") == 1, "nao gasta item ao tentar reparar barricada inteira")
	gs.inventory.clear()
	w.take_hit(3.0)
	player.try_interact()
	check(w.get_percent() == 70, "sem item nao ha reparo (%d%%)" % w.get_percent())
	gs.add_item("barricada", 2)
	w.take_hit(100.0)
	gs.inventory.clear()
	gs.add_item("barricada", 2)

	# --- sem item ---
	gs.inventory.clear()
	w.take_hit(100.0)
	check(not w.has_barricade(), "quebrou de novo")
	var placed := w.place_barricade()
	check(not placed and not w.has_barricade(), "sem item nao da para barricar")

	# --- sair do alcance ---
	player.position = Vector2(240, 145)
	await frames(3)
	check(player.get_nearest_interactable() == null, "longe da janela nada e interativo")

	# --- tecla H de teste ---
	gs.add_item("barricada", 1)
	player.position = Vector2(330, 70)
	await frames(3)
	var wb: HouseWindow = house.get_node("WindowTopB")
	player.try_interact()
	var before := wb.barricade_hp
	var h := InputEventKey.new()
	h.physical_keycode = KEY_H
	h.pressed = true
	house._unhandled_input(h)
	check(wb.barricade_hp == before - 1.0, "tecla H de teste bate na janela mais proxima")

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
