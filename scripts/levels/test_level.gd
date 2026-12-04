extends Node2D
## Fase de teste da movimentação, dos checkpoints e do respawn.
## Independente da cena principal (game.tscn).
##
## Teclas: K = matar o jogador | R = respawn manual (só se estiver morto)

const PlayerScript = preload("res://scripts/player/player.gd")

@onready var player: PlayerScript = $Player
@onready var kill_zone: Area2D = $KillZone
@onready var debug_label: Label = $UI/DebugLabel


func _ready() -> void:
	kill_zone.body_entered.connect(_on_kill_zone_body_entered)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_K:
			player.die()
		elif event.keycode == KEY_R and player.state == PlayerScript.State.DEAD:
			# Útil para testar com auto_respawn desligado.
			player.respawn()


func _process(_delta: float) -> void:
	# Painel de depuração.
	var point: Vector2 = player.respawn_position
	debug_label.text = "Estado: %s\nPulos restantes: %d\nPonto de respawn: (%d, %d)\nRespawn automático: %s" % [
		PlayerScript.State.keys()[player.state],
		player.jumps_left,
		int(point.x), int(point.y),
		"ligado" if player.auto_respawn else "desligado",
	]


func _on_kill_zone_body_entered(body: Node2D) -> void:
	# A zona de queda só pede a morte; quem decide o resto é o jogador.
	if body.has_method("die"):
		body.call("die")
