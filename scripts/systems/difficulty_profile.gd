class_name DifficultyProfile
extends Resource
## Perfil de dificuldade (GDD §9): reúne num Resource os números de balanceamento
## que antes eram constantes espalhadas por GameState, LevelSetup e Enemy.
## Os perfis ficam em `resources/difficulty/` e são editáveis no Inspector.
## Quem escolhe é o jogador no menu (Settings.difficulty, salvo em settings.cfg);
## o GameState carrega o perfil a cada partida e os sistemas o LEEM de lá.

## Ordem dos perfis no menu (índice salvo em Settings.difficulty).
const PATHS: Array[String] = [
	"res://resources/difficulty/easy.tres",
	"res://resources/difficulty/normal.tres",
	"res://resources/difficulty/hard.tres",
]
const DEFAULT_INDEX := 1

## Nome mostrado no menu.
@export var display_name := "Normal"
## Identificador curto gravado na telemetria (facil/normal/dificil).
@export var id := &"normal"
## Uma frase para o botão do menu.
@export_multiline var description := ""

@export_group("Oxigênio")
@export var max_oxygen := 240.0
@export var sonar_cost := 4.0

@export_group("Labirinto")
## Menor caminho do início até a saída, em passos (mínimo, máximo).
@export var exit_path_range := Vector2i(28, 32)

@export_group("Criatura")
## Turnos iniciais em que ela dorme (período de calma).
@export var calm_turns := 15
## Encostada na cápsula, chance de atacar em cada turno.
@export_range(0.0, 1.0) var attack_chance := 0.3
## Raio (células, em linha reta) em que o sonar a faz vir em carga.
## Deve ficar abaixo de GameState.SONAR_DETECT_RADIUS (4,5).
@export var charge_radius := 3.0
## Ao chegar a um ponto de sonar vazio, ela mergulha (alívio de 4 turnos).
## Desligado = regra do Difícil: ela fica rondando a área.
@export var dive_on_empty_pulse := true


static func get_profile(index: int) -> DifficultyProfile:
	return load(PATHS[clampi(index, 0, PATHS.size() - 1)]) as DifficultyProfile
