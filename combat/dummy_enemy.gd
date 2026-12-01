extends CharacterBody2D
## Dummy isolado para validar o contrato de dano.

signal damaged(amount: float, remaining_health: float)
signal died
@export var max_health: float = 60.0
var health: float

func _ready() -> void:
	health = max_health

func take_damage(amount: float, _source: Node) -> void:
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, health)
	print("Dummy recebeu ", amount, " de dano; vida: ", health)
	if health <= 0.0:
		died.emit()
		queue_free()
