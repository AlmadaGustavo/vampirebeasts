extends SceneTree
# Teste automatizado do relogio (etapa 1). Roda sem janela.

var fails := 0
var log_events: Array = []

func check(cond: bool, msg: String) -> void:
	if cond:
		print("OK   ", msg)
	else:
		print("FAIL ", msg)
		fails += 1

func _initialize() -> void:
	await process_frame
	var gs = root.get_node("GameState")
	var eb = root.get_node("EventBus")
	eb.noite_comecou.connect(func(r): log_events.append("noite:%d" % r))
	eb.dia_comecou.connect(func(r): log_events.append("dia:%d" % r))
	eb.ultima_noite_terminou.connect(func(): log_events.append("fim"))
	gs.reset_run()
	log_events.clear()

	check(gs.config != null, "config carregada do .tres")
	check(gs.config.total_rounds == 7, "7 rodadas")
	check(gs.get_time_string() == "06:00", "comeca as 06:00 (%s)" % gs.get_time_string())

	# 150 s de dia = metade -> 12:30
	for i in 150: gs._process(1.0)
	check(gs.get_time_string() == "12:30", "meio do dia = 12:30 (%s)" % gs.get_time_string())
	check(gs.is_day(), "ainda e dia")

	# restante do dia -> noite as 19:00
	for i in 150: gs._process(1.0)
	check(gs.is_night(), "virou noite as 19:00 (%s)" % gs.get_time_string())
	check(log_events.has("noite:1"), "sinal noite_comecou(1)")

	# noite de 300 s -> dia 2 as 06:00
	for i in 300: gs._process(1.0)
	check(gs.is_day() and gs.round_number == 2, "rodada 2, dia")
	check(log_events.has("dia:2"), "sinal dia_comecou(2)")
	check(gs.get_time_string() == "06:00", "rodada 2 comeca 06:00 (%s)" % gs.get_time_string())

	# durante a noite o relogio continua de 19h ate 6h
	gs.reset_run()
	for i in 300: gs._process(1.0)
	for i in 150: gs._process(1.0)
	check(gs.is_night(), "noite em andamento")
	print("     relogio no meio da noite: ", gs.get_time_string())

	# partida completa ate o fim da 7a noite
	gs.reset_run()
	log_events.clear()
	for i in 4400: gs._process(1.0)
	check(log_events.has("fim"), "sinal ultima_noite_terminou")
	check(not gs.running, "relogio parado ao fim da 7a noite")
	check(gs.round_number == 7, "parou na rodada 7 (%d)" % gs.round_number)

	# config ajustavel: dobrar duracao do dia
	gs.reset_run()
	gs.config.day_duration_seconds = 600.0
	for i in 300: gs._process(1.0)
	check(gs.get_time_string() == "12:30", "dia de 10 min: 300 s = 12:30 (%s)" % gs.get_time_string())

	print("FALHAS: ", fails)
	quit(1 if fails > 0 else 0)
