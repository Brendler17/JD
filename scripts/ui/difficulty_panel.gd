class_name DifficultyPanel
extends PanelContainer
## Escolha da dificuldade, aberta pelo "Novo jogo" do menu principal. Montado em
## código (herda o tema do menu). Um botão por DifficultyProfile, com nome e
## descrição, todos iguais (nenhum vem pré-selecionado). Clicar salva em
## Settings.difficulty e emite `chosen` (o menu pede o novo jogo). "Voltar" emite `closed`.

signal chosen(index: int)
signal closed

const ACCENT := Color(1, 0.62, 0.28)
const MUTED := Color(0.62, 0.58, 0.52)


func _ready() -> void:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 14)
	add_child(rows)

	var title := Label.new()
	title.text = "DIFICULDADE"
	title.add_theme_font_size_override(&"font_size", 34)
	title.add_theme_color_override(&"font_color", ACCENT)
	rows.add_child(title)

	for i in DifficultyProfile.PATHS.size():
		var profile := DifficultyProfile.get_profile(i)
		var button := Button.new()
		button.text = profile.display_name
		button.focus_mode = Control.FOCUS_NONE
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override(&"font_size", 26)
		button.pressed.connect(_choose.bind(i))
		rows.add_child(button)

		var description := Label.new()
		description.text = profile.description
		description.custom_minimum_size = Vector2(560, 0)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.add_theme_font_size_override(&"font_size", 18)
		description.add_theme_color_override(&"font_color", MUTED)
		rows.add_child(description)

	var back := Button.new()
	back.text = "Voltar"
	back.focus_mode = Control.FOCUS_NONE
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	back.add_theme_font_size_override(&"font_size", 22)
	back.pressed.connect(closed.emit)
	rows.add_child(back)


func _choose(index: int) -> void:
	Settings.set_value("difficulty", index)
	chosen.emit(index)
