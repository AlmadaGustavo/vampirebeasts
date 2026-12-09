extends CanvasLayer
## Tela de fim de partida. PROVISORIA, so texto: serve para a morte (game over
## comum) e como ESQUELETO da tela de conclusao da 7a rodada, cujo conteudo
## narrativo ainda esta em pausa.

signal restart_requested

const DEATH_CAUSES := {
	"vampiro": "Os vampiros pegaram você.",
	"fome": "Você morreu de fome.",
	"sede": "Você morreu de sede.",
	"noite": "A noite chegou e você estava fora de casa.",
	"atraso": "Você não chegou em casa a tempo.",
}

@onready var title_label: Label = $Dim/Center/VBox/Title
@onready var detail_label: Label = $Dim/Center/VBox/Detail
@onready var restart_button: Button = $Dim/Center/VBox/RestartButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	title_label.add_theme_font_size_override("font_size", 16)
	detail_label.add_theme_font_size_override("font_size", 10)
	restart_button.add_theme_font_size_override("font_size", 10)
	restart_button.pressed.connect(func(): restart_requested.emit())


func show_death(cause: String) -> void:
	title_label.text = "Você morreu"
	detail_label.text = DEATH_CAUSES.get(cause, "Causa: %s" % cause)
	restart_button.grab_focus()


## Esqueleto: o conteudo real da conclusao depende da narrativa (em pausa).
func show_conclusion() -> void:
	title_label.text = "Fim (tela de conclusão provisória)"
	detail_label.text = "Você sobreviveu à 7ª noite."
	restart_button.grab_focus()
