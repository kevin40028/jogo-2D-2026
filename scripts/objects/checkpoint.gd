extends Area2D
## Checkpoint: ao ser tocado pelo jogador, vira o novo ponto de respawn.
##
## O estado existe só durante a execução da fase (nada é salvo em disco).

## Emitido quando este checkpoint é ativado.
signal activated

# O visual é pintado com "modulate", então funciona com ColorRect ou com
# qualquer sprite que o artista colocar no nó Visual.
const INACTIVE_TINT: Color = Color(0.5, 0.5, 0.5)
const ACTIVE_TINT: Color = Color(0.3, 1.0, 0.4)

## Verdadeiro se este for o checkpoint atual.
var is_active: bool = false

@onready var visual: CanvasItem = $Visual
@onready var respawn_point: Marker2D = $RespawnPoint


func _ready() -> void:
	# Todos os checkpoints ficam no grupo "checkpoints" para que só um
	# apareça ativo por vez.
	add_to_group("checkpoints")
	body_entered.connect(_on_body_entered)
	_update_visual()


func _on_body_entered(body: Node2D) -> void:
	if is_active:
		return
	# Só reage a quem sabe guardar um ponto de respawn (o jogador).
	if not body.has_method("set_respawn_point"):
		return

	body.call("set_respawn_point", respawn_point.global_position)

	# Apaga o visual de todos os checkpoints e acende apenas este.
	get_tree().call_group("checkpoints", "deactivate")
	is_active = true
	_update_visual()
	activated.emit()


## Desativa o checkpoint (apenas visualmente; o jogador mantém o último ponto).
func deactivate() -> void:
	is_active = false
	_update_visual()


func _update_visual() -> void:
	visual.modulate = ACTIVE_TINT if is_active else INACTIVE_TINT
