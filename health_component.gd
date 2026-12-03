class_name HealthComponent
extends Node
## Componente de vida reutilizável.
## Adicione como nó filho de qualquer personagem que possa receber dano
## (protagonista, inimigos, objetos destrutíveis...).

## Emitido sempre que a vida muda (dano, cura ou alteração da vida máxima).
signal health_changed(current_health: int, max_health: int)
## Emitido quando o personagem recebe dano. "amount" é o dano realmente aplicado.
signal damaged(amount: int)
## Emitido quando o personagem é curado. "amount" é a cura realmente aplicada.
signal healed(amount: int)
## Emitido uma única vez, quando a vida chega a zero.
signal died

## Quantidade máxima de vida (editável no Inspetor do Godot).
@export var max_health: int = 100
## Enquanto verdadeiro, o personagem ignora qualquer dano.
@export var invulnerable: bool = false

var current_health: int = 0
var _is_dead: bool = false


func _ready() -> void:
	max_health = maxi(1, max_health)
	current_health = max_health
	health_changed.emit(current_health, max_health)


## Aplica dano. Valores negativos ou zero são ignorados.
func take_damage(amount: int) -> void:
	if _is_dead or invulnerable or amount <= 0:
		return

	var old_health := current_health
	current_health = clampi(current_health - amount, 0, max_health)
	var applied := old_health - current_health

	damaged.emit(applied)
	health_changed.emit(current_health, max_health)

	if current_health == 0:
		_is_dead = true
		died.emit()


## Recupera vida, sem ultrapassar a vida máxima. Não funciona em personagem morto.
func heal(amount: int) -> void:
	if _is_dead or amount <= 0:
		return

	var old_health := current_health
	current_health = clampi(current_health + amount, 0, max_health)
	var applied := current_health - old_health

	if applied > 0:
		healed.emit(applied)
		health_changed.emit(current_health, max_health)


## Altera a vida máxima. Se "fill" for verdadeiro, enche a vida até o novo máximo.
func set_max_health(value: int, fill: bool = false) -> void:
	max_health = maxi(1, value)
	if fill and not _is_dead:
		current_health = max_health
	else:
		current_health = mini(current_health, max_health)
	health_changed.emit(current_health, max_health)


## Traz o personagem de volta com a vida cheia (útil para respawn).
func revive() -> void:
	_is_dead = false
	current_health = max_health
	health_changed.emit(current_health, max_health)


# --- Consultas para outros sistemas (HUD, IA, save, etc.) ---

func is_dead() -> bool:
	return _is_dead


func is_alive() -> bool:
	return not _is_dead


## Vida atual de 0.0 a 1.0, prático para barras de vida.
func get_health_percent() -> float:
	return float(current_health) / float(max_health)
