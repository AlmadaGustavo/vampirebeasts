extends Node
# Teste automatico da etapa 5: armas, ataque, durabilidade e golpe pelas frestas.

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

func wait_cooldown() -> void:
	await frames(60)   # 1 s: maior que qualquer recarga

# cria um vampiro ja dentro da casa, perseguindo, numa posicao fixa
func make_inside(house: Node, pos: Vector2, hp: float = 3.0) -> Vampire:
	var v: Vampire = load("res://scenes/entities/vampire.tscn").instantiate()
	v.global_position = pos
	house.add_child(v)
	v.window = house.get_node("WindowTopA")
	v.state = Vampire.State.CHASE
	v.hp = hp
	v.set_process(false)   # fica parado para medir o golpe
	return v

func _ready() -> void:
	await get_tree().process_frame
	var gs = get_node("/root/GameState")
	var eb = get_node("/root/EventBus")
	gs.reset_run()
	gs.running = false

	var house = load("res://scenes/night/house.tscn").instantiate()
	house.debug_start_barricades = 0
	house.debug_start_weapons = false
	get_tree().root.add_child(house)
	await frames(2)
	var player: Player = house.get_node("Player")
	player.position = Vector2(240, 145)

	# --- dados das armas ---
	for wid in ["pedaco_de_pau", "cano", "taco"]:
		var d = gs.get_weapon_data(wid)
		check(d != null and d.damage > 0 and d.max_durability > 0, "arma '%s' carrega (dano %.0f, durab. %d)" % [wid, d.damage, d.max_durability])

	# --- sem arma ---
	check(not player.try_attack(), "sem arma nao ataca")

	# --- ataque acerta quem esta na frente ---
	gs.add_weapon("pedaco_de_pau")
	check(gs.get_equipped_weapon()["durability"] == 8, "arma nova com durabilidade cheia (8)")
	player.facing = Vector2.RIGHT
	var front := make_inside(house, Vector2(255, 145))
	var behind := make_inside(house, Vector2(225, 145))
	var far := make_inside(house, Vector2(300, 145))
	check(player.try_attack(), "ataque realizado")
	check(front.hp == 2.0, "acertou o vampiro na frente (hp %.0f)" % front.hp)
	check(behind.hp == 3.0, "nao acertou o que esta atras")
	check(far.hp == 3.0, "nao acertou o que esta longe")
	check(gs.get_equipped_weapon()["durability"] == 7, "durabilidade 8 -> 7 apos acertar")

	# --- recarga ---
	check(not player.try_attack(), "durante a recarga nao ataca")
	await wait_cooldown()

	# --- golpe no vazio nao gasta durabilidade ---
	player.facing = Vector2.UP
	check(player.try_attack(), "golpe no vazio acontece")
	check(gs.get_equipped_weapon()["durability"] == 7, "golpe no vazio nao gasta durabilidade")
	await wait_cooldown()

	# --- varios alvos num golpe gastam 1 so ---
	front.queue_free(); behind.queue_free(); far.queue_free()
	await frames(2)
	var a := make_inside(house, Vector2(255, 140))
	var b := make_inside(house, Vector2(255, 150))
	player.facing = Vector2.RIGHT
	player.try_attack()
	check(a.hp == 2.0 and b.hp == 2.0, "um golpe atinge 2 vampiros")
	check(gs.get_equipped_weapon()["durability"] == 6, "gastou so 1 de durabilidade")
	await wait_cooldown()

	# --- matar ---
	var died := [0]
	a.died.connect(func(_v): died[0] += 1)
	player.try_attack(); await wait_cooldown()
	player.try_attack(); await wait_cooldown()
	await frames(2)
	check(died[0] == 1, "vampiro morre depois de 3 golpes do pau")
	check(not is_instance_valid(a), "vampiro morto sai da cena")
	if is_instance_valid(b): b.queue_free()

	# --- golpe pelas frestas ---
	var wa: HouseWindow = house.get_node("WindowTopA")
	gs.add_item("barricada", 1)
	player.position = Vector2(150, 72)
	await frames(3)
	player.try_interact()
	check(wa.has_barricade(), "barricada na janela")
	var v1: Vampire = house.spawn_vampire_debug(wa)
	var v2: Vampire = house.spawn_vampire_debug(wa)
	v1.global_position = wa.get_queue_position(0)
	v2.global_position = wa.get_queue_position(1)
	v1.set_process(false); v2.set_process(false)
	player.facing = Vector2.UP
	var dur_before: int = gs.get_equipped_weapon()["durability"]
	player.try_attack()
	check(v1.hp == 2.0, "golpe pela fresta atinge o PRIMEIRO da fila")
	check(v2.hp == 3.0, "o segundo da fila NAO e atingido")
	check(gs.get_equipped_weapon()["durability"] == dur_before - 1, "golpe pela fresta gasta durabilidade")
	await wait_cooldown()

	player.facing = Vector2.DOWN
	player.try_attack()
	check(v1.hp == 2.0, "virado para outro lado nao acerta pela fresta")
	await wait_cooldown()

	player.position = Vector2(150, 110)
	player.facing = Vector2.UP
	player.try_attack()
	check(v1.hp == 2.0, "longe da janela nao acerta pela fresta")
	await wait_cooldown()

	wa.take_hit(100.0)   # barricada quebrada
	player.position = Vector2(150, 72)
	player.facing = Vector2.UP
	player.try_attack()
	check(v1.hp == 2.0, "sem barricada nao ha golpe pela fresta")
	v1.queue_free(); v2.queue_free()
	await wait_cooldown()

	# --- quebra de arma, troca e sem arma ---
	var broke := [""]
	eb.arma_quebrou.connect(func(id): broke[0] = id)
	gs.weapons.clear(); gs.equipped_index = 0
	gs.add_weapon("pedaco_de_pau"); gs.add_weapon("taco")
	gs.weapons[0]["durability"] = 1
	check(gs.get_equipped_weapon()["id"] == "pedaco_de_pau", "pau equipado")
	player.position = Vector2(240, 145); player.facing = Vector2.RIGHT
	var t := make_inside(house, Vector2(255, 145), 10.0)
	player.try_attack()
	check(broke[0] == "pedaco_de_pau", "arma quebra ao chegar a 0 (sinal arma_quebrou)")
	check(gs.weapons.size() == 1 and gs.get_equipped_weapon()["id"] == "taco", "taco passa a ser a arma equipada")
	await wait_cooldown()

	# dano do taco maior
	var hp0 := t.hp
	player.try_attack()
	check(hp0 - t.hp == 3.0, "taco causa 3 de dano")
	await wait_cooldown()

	# troca de arma
	gs.add_weapon("cano")
	gs.cycle_weapon()
	check(gs.get_equipped_weapon()["id"] == "cano", "Q troca para a proxima arma")
	gs.cycle_weapon()
	check(gs.get_equipped_weapon()["id"] == "taco", "e volta ao dar a volta na lista")

	# gastar tudo
	gs.weapons.clear(); gs.equipped_index = 0
	check(not player.try_attack(), "sem armas nao ataca")

	# morto nao ataca
	gs.add_weapon("taco")
	await wait_cooldown()
	gs.take_damage(1000.0)
	check(not player.try_attack(), "jogador morto nao ataca")

	print("FALHAS: ", fails)
	get_tree().quit(1 if fails > 0 else 0)
