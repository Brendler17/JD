extends SceneTree
## Simulação de balanceamento: um bot joga N partidas por dificuldade usando o
## Enemy e o GameState REAIS (a cápsula é emulada emitindo os mesmos sinais, na
## mesma ordem). Não grava telemetria nem settings.
## Uso: godot-4 --path . --headless --script tools/sim_balance.gd -- N [bot ...] [0|1|2 ...] [campo=valor ...]
## Ex.: ... -- 300 medio 2 sonar_cost=5.0   (300 partidas do bot médio no Difícil, sonar 5)
## Saída: CSV com ";" no console. ~10 s por 100 partidas.

const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

## Perfis de jogador.
##  extra_ping: chance de usar sonar ao chegar numa casa nova mesmo sem precisar.
##  respect_alarm: chance de NÃO usar sonar com o alarme ligado (criatura a ≤ 4).
##  unknown_cost: peso de casas desconhecidas no planejamento (otimismo).
##  blind_move: chance de arriscar andar no desconhecido sem sonar.
const BOTS := {
	"novato": {"extra_ping": 0.25, "respect_alarm": 0.4, "unknown_cost": 1.0, "blind_move": 0.15},
	"medio": {"extra_ping": 0.15, "respect_alarm": 0.75, "unknown_cost": 1.2, "blind_move": 0.1},
	"experiente": {"extra_ping": 0.05, "respect_alarm": 1.0, "unknown_cost": 1.5, "blind_move": 0.05},
}

var bus: Node
var gs: Node
var settings: Node
var enemy_scene: PackedScene
var _prox := -1
var _st := {}
## Mantém os perfis sobrescritos vivos no cache de recursos.
var _keep: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	bus = root.get_node("EventBus")
	gs = root.get_node("GameState")
	settings = root.get_node("Settings")
	enemy_scene = load("res://scenes/entities/enemy.tscn")
	bus.enemy_proximity_changed.connect(func(s: int) -> void: _prox = s)
	bus.enemy_attacked.connect(func(_c: Vector2i) -> void: _st.golpes += 1)
	bus.enemy_charging.connect(func(_c: Vector2i) -> void: _st.cargas += 1)

	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 200
	# Demais argumentos: nomes de bot, índices de dificuldade (0/1/2) e
	# sobrescritas campo=valor aplicadas em memória ao(s) perfil(is) escolhido(s).
	var bots: Array = []
	var diffs: Array = []
	var overrides := {}
	var label := ""
	for a: String in args.slice(1):
		if BOTS.has(a): bots.append(a)
		elif a.is_valid_int(): diffs.append(int(a))
		elif "=" in a:
			overrides[a.get_slice("=", 0)] = str_to_var(a.get_slice("=", 1))
			label += a + " "
	if bots.is_empty(): bots = BOTS.keys()
	if diffs.is_empty(): diffs = [0, 1, 2]
	for d in diffs:
		var prof := DifficultyProfile.get_profile(d)
		for k in overrides: prof.set(k, overrides[k])
		_keep.append(prof)
	var original: int = settings.difficulty
	print("bot;dificuldade;partidas;vitoria%;criatura%;o2%;acoes;sonares;colisoes;golpes;cargas;o2_final_vit;visitadas;caminho_otimo;" + label)
	for bot: String in bots:
		for diff in diffs:
			settings.difficulty = diff
			var agg := {"n": 0, "win": 0, "cria": 0, "o2": 0, "acoes": 0.0, "sonares": 0.0,
				"colisoes": 0.0, "golpes": 0.0, "cargas": 0.0, "o2win": 0.0, "visit": 0.0, "otimo": 0.0}
			for i in n:
				seed(hash([bot, diff, i]))
				var r := _play(BOTS[bot], 10007 * diff + i)
				agg.n += 1
				for k in ["acoes", "sonares", "colisoes", "golpes", "cargas", "visit", "otimo"]:
					agg[k] += r[k]
				if r.result == "V":
					agg.win += 1
					agg.o2win += r.o2
				elif r.result == "C":
					agg.cria += 1
				else:
					agg.o2 += 1
			var N := float(agg.n)
			print("%s;%s;%d;%.0f;%.0f;%.0f;%.1f;%.1f;%.1f;%.2f;%.2f;%.0f;%.1f;%.1f" % [
				bot, gs.profile.id, agg.n, 100 * agg.win / N, 100 * agg.cria / N, 100 * agg.o2 / N,
				agg.acoes / N, agg.sonares / N, agg.colisoes / N, agg.golpes / N, agg.cargas / N,
				agg.o2win / maxf(agg.win, 1), agg.visit / N, agg.otimo / N])
	settings.difficulty = original
	quit()


func _play(bot: Dictionary, maze_seed: int) -> Dictionary:
	bus.session_ended.emit()  # GameState._start_run() com o perfil atual
	var p: DifficultyProfile = gs.profile
	var maze := MazeGenerator.generate(Vector2i(15, 15), maze_seed, 0.08, p.exit_path_range)
	var enemy: Node3D = enemy_scene.instantiate()
	enemy.maze = maze
	root.add_child(enemy)
	_prox = -1
	_st = {"golpes": 0, "cargas": 0}

	var cell := maze.start_cell
	var facing := Vector2i.UP
	var known := {cell: true}  # true = livre, false = parede
	var pinged := {}
	var visited := {cell: true}
	var acoes := 0
	var sonares := 0
	var colisoes := 0
	var optimal: int = maze.get_distances_from(maze.start_cell)[maze.exit_cell]
	var arrived_new := true

	while gs.state == gs.State.PLAYING and acoes < 600:
		var alarm: bool = _prox >= 0 and _prox <= 4
		var sonar_ok: bool = not (alarm and randf() < bot.respect_alarm)
		# Sonar "de garantia" ao chegar numa casa nova.
		if arrived_new and not pinged.has(cell) and sonar_ok and randf() < bot.extra_ping:
			_sonar(maze, cell, known, pinged); sonares += 1; acoes += 1
			arrived_new = false
			continue
		arrived_new = false
		var next := _plan_next(maze, cell, known, bot.unknown_cost)
		if not known.has(next) and not pinged.has(cell) and sonar_ok and randf() >= bot.blind_move:
			_sonar(maze, cell, known, pinged); sonares += 1; acoes += 1
			continue
		var dir := next - cell
		# Girar até ficar de frente ou de costas (ré).
		if dir != facing and dir != -facing:
			var idx := DIRS.find(facing)
			facing = DIRS[(idx + (1 if DIRS[(idx + 1) % 4] == dir else 3)) % 4]
			bus.capsule_rotated.emit(facing)
			acoes += 1
			continue
		acoes += 1
		if not maze.is_walkable(next):
			known[next] = false
			colisoes += 1
			bus.capsule_collided.emit(next, dir)
			continue
		known[next] = true
		cell = next
		if not visited.has(cell):
			arrived_new = true
		visited[cell] = true
		if maze.is_exit(cell):
			bus.capsule_reached_exit.emit(cell)
		bus.capsule_moved.emit(cell, dir)

	var result := "V" if gs.state == gs.State.WON else ("C" if gs.end_reason == gs.EndReason.CAUGHT else "O")
	var out := {"result": result, "acoes": acoes, "sonares": sonares, "colisoes": colisoes,
		"golpes": _st.golpes, "cargas": _st.cargas, "o2": gs.oxygen, "visit": visited.size(), "otimo": optimal}
	root.remove_child(enemy)
	enemy.free()
	return out


func _sonar(maze: MazeGrid, origin: Vector2i, known: Dictionary, pinged: Dictionary) -> void:
	pinged[origin] = true
	var hits: Array[Vector2i] = []
	for d in DIRS:
		var c := origin + d
		while maze.is_walkable(c):
			known[c] = true
			c += d
		known[c] = false
		hits.append(c)
	bus.sonar_pinged.emit(origin, hits)


## Dijkstra até a saída: livre conhecida custa 1, desconhecida `unknown_cost`,
## parede conhecida bloqueia. Devolve a próxima casa do caminho.
func _plan_next(maze: MazeGrid, from: Vector2i, known: Dictionary, unknown_cost: float) -> Vector2i:
	var dist := {maze.exit_cell: 0.0}
	var open: Array = [[0.0, maze.exit_cell]]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if open[i][0] < open[best][0]:
				best = i
		var item: Array = open.pop_at(best)
		var c: Vector2i = item[1]
		if item[0] > dist[c]:
			continue
		if c == from:
			break
		for d in DIRS:
			var n2 := c + d
			if not maze.is_inside(n2) or known.get(n2, true) == false:
				continue
			var cost: float = item[0] + (1.0 if known.has(c) else unknown_cost)
			if cost < dist.get(n2, INF):
				dist[n2] = cost
				open.append([cost, n2])
	var best_next := from
	var best_cost := INF
	for d in DIRS:
		var n2 := from + d
		if dist.has(n2) and dist[n2] < best_cost:
			best_cost = dist[n2]
			best_next = n2
	return best_next
