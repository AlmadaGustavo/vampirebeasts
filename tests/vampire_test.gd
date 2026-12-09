extends Node
# Teste automatico da etapa 4: vampiro, fila, barricada e ataque ao jogador.

var fails := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		print("OK   ", msg)
	else:
		print("FAIL ", msg)
		fails += 1

func wait_until(cond: Callable, max_frames: int = 900) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return cond.call()

func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	var eb = get_node("/root/EventBus")
	gs.reset_run()
	gs.running = false
	# deixa tudo rapido para o teste (so na memoria)
	gs.config.vampire_speed = 400.0
	gs.config.vampire_barricade_hit_interval = 0.1
	gs.config.vampire_player_attack_interval = 0.1
	gs.config.vampire_player_damage = 25.0

	var house = load("res://scenes/night/house.tscn").instantiate()
	house.debug_start_barricades = 0
	get_tree().root.add_child(house)
	await frames(2)
	var player: Player = house.get_node("Player")
	var wa: HouseWindow = house.get_node("WindowTopA")
	var wb: HouseWindow = house.get_node("WindowLeft")

	# geometria da fila
	check(wa.get_queue_position(0).is_equal_approx(Vector2(150, 42)), "1o lugar da fila fica fora da parede (%s)" % wa.get_queue_position(0))
	check(wa.get_queue_position(1).y < wa.get_queue_position(0).y, "2o lugar fica atras do 1o")
	check(wa.get_inside_point().y > wa.global_position.y, "ponto de entrada fica dentro da casa")

	# --- vampiro vai ate a fila e bate na barricada ---
	gs.add_item("barricada", 1)
	player.position = Vector2(150, 70)
	await frames(3)
	player.try_interact()          # barricada na janela A
	check(wa.has_barricade(), "barricada colocada")
	player.position = Vector2(330, 200)  # jogador longe, para o teste da fila

	var v1: Vampire = house.spawn_vampire_debug(wa)
	check(v1 != null and wa.queue.size() == 1, "vampiro criado e na fila")
	var ok: bool = await wait_until(func(): return v1.state == Vampire.State.ATTACK_BARRICADE)
	check(ok, "o primeiro da fila chega e comeca a bater na barricada")
	check(v1.global_position.distance_to(wa.get_queue_position(0)) < 1.5, "parado no 1o lugar da fila")
	var hp0 := wa.barricade_hp
	await frames(20)
	check(wa.barricade_hp < hp0, "barricada perde vida (%.0f -> %.0f)" % [hp0, wa.barricade_hp])
	check(wa.get_first_in_queue() == v1, "get_first_in_queue devolve o vampiro")

	# --- segundo vampiro espera atras ---
	var v2: Vampire = house.spawn_vampire_debug(wa)
	ok = await wait_until(func(): return v2.global_position.distance_to(wa.get_queue_position(1)) < 1.5)
	check(ok, "o segundo espera no 2o lugar da fila")
	check(v2.state == Vampire.State.APPROACH, "o segundo NAO bate na barricada")
	check(wa.queue.size() == 2, "fila com 2 vampiros")

	# --- barricada quebra: o primeiro entra, o segundo avanca ---
	var broken := [false]
	wa.barricade_broken.connect(func(_w): broken[0] = true)
	ok = await wait_until(func(): return v1.state == Vampire.State.ENTERING or v1.state == Vampire.State.CHASE)
	check(ok and broken[0] and not wa.has_barricade(), "barricada quebrou e o primeiro entrou")
	check(wa.queue.size() == 1 and wa.queue[0] == v2, "o segundo virou o primeiro da fila")

	# --- vampiro dentro da casa persegue e ataca ---
	var death := [""]
	eb.jogador_morreu.connect(func(c): death[0] = c)
	ok = await wait_until(func(): return v1.state == Vampire.State.CHASE)
	check(ok, "vampiro dentro da casa persegue o jogador")
	ok = await wait_until(func(): return gs.health < 100.0)
	check(ok, "o ataque tira vida do jogador (%.0f)" % gs.health)
	check(v1.global_position.distance_to(player.global_position) <= gs.config.vampire_attack_range + 1.0, "ficou colado no jogador")

	# --- morte do jogador ---
	ok = await wait_until(func(): return gs.is_dead)
	check(ok and gs.health == 0.0, "vida chegou a zero")
	check(death[0] == "vampiro", "sinal jogador_morreu('vampiro') emitido")
	var emitted := [0]
	eb.jogador_morreu.connect(func(_c): emitted[0] += 1)
	gs.take_damage(10.0)
	await frames(2)
	check(emitted[0] == 0, "sinal de morte nao repete")

	# --- janela sem barricada: entra direto ---
	gs.reset_run(); gs.running = false
	var v3: Vampire = house.spawn_vampire_debug(wb)
	ok = await wait_until(func(): return v3.state == Vampire.State.CHASE)
	check(ok, "sem barricada o vampiro entra direto")

	# --- dano e morte do vampiro ---
	var killed := [false]
	v3.died.connect(func(_v): killed[0] = true)
	v3.take_damage(1.0)
	check(is_instance_valid(v3) and v3.hp == gs.config.vampire_max_hp - 1.0, "vampiro perde vida")
	v3.take_damage(100.0)
	await frames(2)
	check(killed[0], "sinal died emitido")
	check(not is_instance_valid(v3), "vampiro morto sai da cena")

	# --- vampiro morto na fila libera o lugar ---
	var v4: Vampire = house.spawn_vampire_debug(wb)
	var v5: Vampire = house.spawn_vampire_debug(wb)
	await frames(5)
	check(wb.queue.size() == 2, "2 na fila da janela esquerda")
	v4.take_damage(100.0)
	await frames(2)
	check(wb.queue.size() == 1 and wb.queue[0] == v5, "morto sai da fila e o proximo avanca")

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
