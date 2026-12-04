extends CharacterBody2D
## Jogador (Wukong): movimentação, pulo duplo, descer de plataformas, estados,
## morte e respawn.
##
## Este script cuida SOMENTE de movimento e do ciclo de morte/respawn.
## Combate, vida, HUD e áudio pertencem a outros módulos, que se conectam
## a este script pelos sinais e métodos públicos descritos abaixo.

# ---------------------------------------------------------------------------
# Estados do personagem
# ---------------------------------------------------------------------------
enum State { IDLE, WALKING, JUMPING, FALLING, DEAD }

# ---------------------------------------------------------------------------
# Sinais (pontos de integração com os outros módulos)
# ---------------------------------------------------------------------------
## Emitido quando o estado muda. Útil para trocar animações no futuro.
signal state_changed(new_state: State, old_state: State)
## Emitido quando o jogador vira (-1 = esquerda, 1 = direita).
## O bastão e o braço mecânico podem usar isso para acompanhar a direção.
signal facing_changed(new_direction: int)
## Emitido a cada pulo. Pode ser conectado ao AudioManager no futuro.
signal jumped(is_double_jump: bool)
## Emitido quando o jogador desce de uma plataforma de mão única (baixo + pulo).
signal dropped_through_platform
## Emitido quando o jogador morre. O sistema de vida (Dev 3) pode escutar.
signal died
## Emitido quando o jogador reaparece.
signal respawned

# ---------------------------------------------------------------------------
# Configurações (ajustáveis no Inspector)
# ---------------------------------------------------------------------------
@export_group("Movimento")
## Velocidade horizontal máxima, em pixels por segundo.
@export var speed: float = 260.0
## Quão rápido o jogador chega à velocidade máxima.
@export var acceleration: float = 1800.0
## Quão rápido o jogador para quando solta os controles.
@export var deceleration: float = 2200.0

@export_group("Pulo")
## Força do pulo (vale para o pulo simples e para o pulo duplo).
@export var jump_force: float = 420.0

@export_group("Plataformas")
## Layer de física das plataformas de mão única (dá para subir por baixo e
## descer com baixo + pulo). O chão firme fica fora dela, na layer World.
@export_range(1, 32) var platform_layer: int = 6
## Por quanto tempo (em segundos) o jogador ignora as plataformas ao descer.
@export var drop_through_time: float = 0.25

@export_group("Morte e respawn")
## Se verdadeiro, o jogador reaparece sozinho após `respawn_delay` segundos.
## Desligue para que outro sistema controle o respawn chamando respawn().
@export var auto_respawn: bool = true
## Tempo (em segundos) entre morrer e reaparecer.
@export var respawn_delay: float = 0.6

# ---------------------------------------------------------------------------
# Variáveis de estado (podem ser lidas por outros scripts)
# ---------------------------------------------------------------------------
## Quantidade máxima de pulos antes de tocar o chão (pulo normal + pulo duplo).
const MAX_JUMPS: int = 2

## Estado atual do personagem.
var state: State = State.IDLE
## Para onde o jogador olha: -1 = esquerda, 1 = direita.
var facing_direction: int = 1
## Pulos que ainda podem ser usados antes de tocar o chão.
var jumps_left: int = MAX_JUMPS
## Posição (global) onde o jogador reaparece quando morre.
var respawn_position: Vector2

# Controles internos
var _was_on_floor: bool = false
var _death_count: int = 0 # evita que um timer antigo faça respawn de uma morte nova

# O visual fica em um nó separado: o artista pode trocar a textura do Sprite2D
# sem mexer neste script. (Se um dia usar AnimatedSprite2D, troque só esta linha.)
@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	# O ponto inicial de respawn é onde o jogador foi colocado na fase.
	respawn_position = global_position


func _physics_process(delta: float) -> void:
	# Morto: não aplica gravidade, não pula e não se move.
	if state == State.DEAD:
		return

	_apply_gravity(delta)
	_handle_jump()
	_handle_horizontal_movement(delta)

	move_and_slide()

	_update_jump_counter()
	_update_state()


# ---------------------------------------------------------------------------
# Movimento
# ---------------------------------------------------------------------------
func _apply_gravity(delta: float) -> void:
	# get_gravity() usa a gravidade padrão do projeto (Project Settings > Physics).
	if not is_on_floor():
		velocity += get_gravity() * delta


func _handle_jump() -> void:
	if not Input.is_action_just_pressed("jump"):
		return
	# Baixo + pulo em cima de uma plataforma de mão única: desce em vez de pular.
	# Em chão firme (ou no ar), segue como um pulo normal.
	if Input.is_action_pressed("move_down") and _try_drop_through():
		return
	if jumps_left > 0:
		# Se ainda restam menos pulos que o máximo, este é o pulo duplo.
		var is_double_jump: bool = jumps_left < MAX_JUMPS
		velocity.y = -jump_force
		jumps_left -= 1
		jumped.emit(is_double_jump)


## Desce da plataforma de mão única sob os pés do jogador. Retorna false
## (e não faz nada) se ele estiver no ar ou pisando em chão firme.
func _try_drop_through() -> bool:
	if not is_on_floor() or not get_collision_mask_value(platform_layer):
		return false

	# Ignora as plataformas e testa se ainda sobra chão logo abaixo dos pés.
	set_collision_mask_value(platform_layer, false)
	if test_move(global_transform, -up_direction * 2.0):
		# Chão firme: desfaz e deixa o pulo acontecer normalmente.
		set_collision_mask_value(platform_layer, true)
		return false

	# As plataformas voltam a valer depois de um instante. A essa altura o
	# jogador já passou da superfície, e a plataforma de mão única não o
	# empurra de volta para cima.
	get_tree().create_timer(drop_through_time, false, true).timeout.connect(_end_drop_through)
	dropped_through_platform.emit()
	return true


func _end_drop_through() -> void:
	set_collision_mask_value(platform_layer, true)


func _handle_horizontal_movement(delta: float) -> void:
	# direction vale -1 (esquerda), 0 (parado) ou 1 (direita).
	var direction: float = Input.get_axis("move_left", "move_right")

	if direction != 0.0:
		# Acelera até a velocidade máxima. Ao inverter a direção, a velocidade
		# passa por zero e vai para o outro lado.
		velocity.x = move_toward(velocity.x, direction * speed, acceleration * delta)
		_set_facing(1 if direction > 0.0 else -1)
	else:
		# Sem controles: desacelera até parar (sem deslizar demais).
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)


func _update_jump_counter() -> void:
	var on_floor: bool = is_on_floor()
	if on_floor:
		# Tocou o chão: recupera os dois pulos.
		jumps_left = MAX_JUMPS
	elif _was_on_floor and velocity.y >= 0.0:
		# Saiu da borda andando (sem pular): o pulo "do chão" já foi perdido.
		# Assim o jogador nunca consegue mais de 2 pulos antes de aterrissar.
		jumps_left = mini(jumps_left, MAX_JUMPS - 1)
	_was_on_floor = on_floor


func _set_facing(new_direction: int) -> void:
	if new_direction == facing_direction:
		return
	facing_direction = new_direction
	sprite.flip_h = facing_direction < 0 # só o visual é espelhado
	facing_changed.emit(facing_direction)


# ---------------------------------------------------------------------------
# Estados
# ---------------------------------------------------------------------------
func _update_state() -> void:
	var new_state: State
	if is_on_floor():
		new_state = State.WALKING if absf(velocity.x) > 1.0 else State.IDLE
	elif velocity.y < 0.0:
		new_state = State.JUMPING
	else:
		new_state = State.FALLING
	_change_state(new_state)


func _change_state(new_state: State) -> void:
	if new_state == state:
		return
	var old_state: State = state
	state = new_state
	state_changed.emit(new_state, old_state)


# ---------------------------------------------------------------------------
# Morte e respawn (API pública)
# ---------------------------------------------------------------------------
## Pede a morte do jogador. Qualquer sistema pode chamar (zona de queda,
## sistema de vida do Dev 3, inimigos...). Ignorada se ele já estiver morto.
func die() -> void:
	if state == State.DEAD:
		return

	velocity = Vector2.ZERO
	_change_state(State.DEAD)
	_death_count += 1
	died.emit()

	if auto_respawn:
		get_tree().create_timer(respawn_delay).timeout.connect(
			_on_auto_respawn_timeout.bind(_death_count)
		)


## Reposiciona o jogador no ponto de respawn atual e devolve os controles.
func respawn() -> void:
	global_position = respawn_position
	velocity = Vector2.ZERO
	jumps_left = MAX_JUMPS
	_was_on_floor = false
	_change_state(State.IDLE) # sai do estado DEAD; o estado real é recalculado no próximo frame
	respawned.emit()


## Define onde o jogador reaparece (posição global). Os checkpoints usam isso.
func set_respawn_point(point: Vector2) -> void:
	respawn_position = point


func _on_auto_respawn_timeout(death_id: int) -> void:
	# Só reaparece se ainda for a mesma morte (outro sistema pode ter feito
	# o respawn antes, ou o jogador pode ter morrido de novo).
	if state == State.DEAD and death_id == _death_count:
		respawn()
