extends Node
## Autoload global de sinais (Observer / Event-Driven Architecture).
## Nenhum nó deve conhecer diretamente quem emite ou escuta estes sinais:
## a UI, a Capsule e os sistemas de estado se comunicam apenas por aqui.

# --- Intenções vindas da UI (painel de navegação) ---
signal request_move_forward
signal request_move_backward
signal request_rotate_left
signal request_rotate_right
signal request_sonar_ping

# --- Intenções vindas de objetos interativos da cabine (Interactable) ---
## Abre o visualizador de texto (anotações, etiquetas, equipamentos).
signal request_show_note(title: String, body: String)
## Senta no posto de comando: troca do controle em 1ª pessoa para o controle da cápsula.
signal request_enter_navigation

# --- Fatos do jogador em 1ª pessoa / modos de controle ---
## O que está sob a mira mudou ("" = nada interativo).
signal interaction_prompt_changed(prompt: String)
## O visualizador de texto foi fechado.
signal note_closed
## true = controlando a cápsula pelo painel; false = andando em 1ª pessoa.
signal navigation_mode_changed(active: bool)

# --- Intenções vindas da UI (fluxo de partida e menus) ---
## Recomeça a partida atual (labirinto novo). Tratado pelo GameState (zera o
## estado) e pelo SceneFlow (recarrega a cena com fade).
signal request_restart
## Menu principal → partida nova.
signal request_new_game
## Volta ao menu principal (pausa ou tela de fim). Partida em andamento vira abandono.
signal request_main_menu
## Fecha o jogo.
signal request_quit

# --- Fatos de fluxo / menus ---
## O menu de pausa abriu (true) ou fechou (false). A árvore fica pausada; o
## AudioManager (que roda sempre) congela os efeitos de jogo.
signal game_paused(paused: bool)
## A cena da partida vai ser descarregada (reinício ou volta ao menu), com a tela
## já preta. Autoloads desligam o que tocava da partida (sirene, rangido...).
signal session_ended
## Alguma opção do Settings mudou (volumes, sensibilidade, legendas, tela cheia).
signal settings_changed

# --- Intenções vindas do painel físico (botões 3D do posto de comando) ---
## Knob "silenciar alarme": alterna o mudo da sirene/bipe (a luz continua piscando).
signal request_toggle_alarm_mute

# --- Manobras da Capsule (cada ação leva um tempo; o resultado só sai no fim) ---
## Uma manobra começou. `kind`: &"forward", &"backward", &"rotate_left",
## &"rotate_right" ou &"sonar". Enquanto durar, novos pedidos são ignorados.
## Apresentação (som, câmera, teclas) usa isto; regras usam os fatos abaixo.
signal maneuver_started(kind: StringName, duration: float)
## A manobra terminou (já emitidos os fatos dela: moved/collided/rotated/sonar_pinged).
signal maneuver_finished(kind: StringName)

# --- Fatos emitidos pela Capsule após executar uma ação ---
signal capsule_moved(new_position: Vector2i, direction: Vector2i)
signal capsule_rotated(new_direction: Vector2i)
## Tentou andar para uma célula bloqueada (parede ou fora do labirinto); a cápsula não se moveu.
signal capsule_collided(blocked_cell: Vector2i, direction: Vector2i)
## Entrou na célula de saída. Emitido ANTES de capsule_moved desse mesmo passo,
## para que chegar à saída tenha prioridade sobre o custo de oxigênio do passo.
signal capsule_reached_exit(exit_cell: Vector2i)
## Pulso de sonar emitido de `origin`: `hits` traz o primeiro obstáculo atingido
## em cada uma das 4 direções (pode estar fora dos limites do labirinto).
signal sonar_pinged(origin: Vector2i, hits: Array[Vector2i])

# --- Fatos emitidos pelo Enemy ---
## Distância (em passos pelo labirinto) entre o inimigo e a cápsula, após cada turno.
## -1 = sem caminho entre os dois.
signal enemy_proximity_changed(steps: int)
## Um pulso de sonar passou pelo inimigo antes de atingir uma parede: eco não identificado.
signal enemy_detected(cell: Vector2i)
## A criatura golpeou o casco (encostada ou trombada). O GameState desconta o
## casco e responde com capsule_attacked (não letal) ou capsule_caught (letal).
signal enemy_attacked(cell: Vector2i)
## Um pulso de sonar chamou a atenção do inimigo (ele passa a caçar a origem).
## `steps`: distância dele até a cápsula pelo labirinto (-1 = sem caminho).
signal enemy_heard_sonar(steps: int)
## O sonar foi usado com a criatura perto (≤ raio de carga do perfil de dificuldade): ela vem direto, e o
## ataque é garantido. Ouvido pelo rádio (fala sonar_charge) e pela telemetria.
signal enemy_charging(cell: Vector2i)
## Encostada na cápsula, a criatura jogou o dado e hesitou (não atacou neste turno).
signal enemy_hesitated(cell: Vector2i)

# --- Apresentação: golpes no casco ---
## Algo atingiu a cápsula com força (0..1): câmera dá um tranco, casco estala.
## Emitido pelas sequências de apresentação (CaughtSequence, EndingSequence).
signal cabin_impact(strength: float)

# --- Apresentação: cenas de fim de partida (EndingSequence) ---
## A câmera vai, em `duration` s, para uma inclinação persistente (euler em rad:
## x = cabeça para cima/baixo, y = lado, z = rolar). Volta com Vector3.ZERO.
signal camera_drift(offset: Vector3, duration: float)
## Vibração contínua da cabine (mesma escala do tremor de impacto), atingida em
## `duration` s e mantida até outro pedido. 0 desliga.
signal cabin_rumble(strength: float, duration: float)
## Vitória: o cabo de resgate travou e a cápsula começou a ser puxada para cima.
signal ascent_started
## Vitória: profundidade atual da subida, em metros (para o registro do monitor).
signal ascent_depth_changed(depth_m: int)

# --- Fatos emitidos pelo RadioSystem (rádio do comandante) ---
## Uma fala começou. `duration` em segundos (do áudio, ou estimada pelo texto
## quando o arquivo não existe). Legendas e mixagem (ducking) escutam isto.
signal radio_line_started(id: StringName, subtitle: String, duration: float)
## A fala terminou ou foi cortada por uma fala de fim de partida.
signal radio_line_finished(id: StringName)
## true = há fala tocando, na fila ou agendada (ex.: a fala final logo após o
## game_over). A tela de fim espera o rádio ficar livre antes de aparecer.
signal radio_busy_changed(busy: bool)

# --- Fatos emitidos pelo AlarmSystem ---
## `reason`: &"enemy" (inimigo próximo) ou &"low_oxygen" (oxigênio baixo).
signal alarm_started(reason: StringName)
signal alarm_stopped(reason: StringName)
## O som do alarme foi silenciado (true) ou rearmado (false). Um novo perigo rearma sozinho.
signal alarm_muted_changed(muted: bool)

# --- Fatos emitidos por sistemas de estado/recursos ---
signal oxygen_changed(current: float, maximum: float)
## Integridade do casco mudou (pontos atuais / máximo).
signal hull_changed(current: int, maximum: int)
## Golpe da criatura que o casco aguentou. `hull_left` ≥ 1. Apresentação: tranco,
## falha curta de luzes, registro no monitor.
signal capsule_attacked(hull_left: int)
## O casco cedeu ao último golpe (derrota por contato). Emitido pelo GameState
## logo antes do game_over.
signal capsule_caught(cell: Vector2i)
## Fim da partida: vitória (chegou à saída) ou derrota (oxigênio esgotado).
signal game_over(won: bool)
