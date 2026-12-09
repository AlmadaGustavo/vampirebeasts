extends Node
## Autosave ao fim de cada rodada, so para RETOMAR uma partida interrompida.
## A morte (ou o fim do jogo) apaga o salvamento. As configuracoes (audio,
## teclas) ficarao em arquivo separado.

const SAVE_PATH := "user://savegame.json"


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## Grava a partida. `barricades` e um dicionario nome-da-janela -> vida.
func save_run(barricades: Dictionary) -> bool:
	var data := GameState.to_save_dict()
	data["barricades"] = barricades
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveSystem: nao foi possivel gravar %s" % SAVE_PATH)
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	return true


## Le a partida salva. Retorna um dicionario vazio se nao ha salvamento ou se
## o arquivo esta invalido.
func load_run() -> Dictionary:
	if not has_save():
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	var parsed = json.data
	if parsed is Dictionary and parsed.has("round"):
		return parsed
	return {}


## Apaga o salvamento (chamado quando o jogador morre ou termina o jogo).
func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
