extends Node2D
## Cena de validação: F ataca e G executa a extensão do bastão.

@onready var label: Label = $Instructions
@onready var enemy: CharacterBody2D = $DummyEnemy

func _ready() -> void:
	# "damaged" é emitido depois que o dano é aplicado, então a vida mostrada
	# já está atualizada. (Hurtbox.hit_received chega antes do take_damage.)
	enemy.damaged.connect(_on_dummy_damaged)

func _on_dummy_damaged(amount: float, remaining_health: float) -> void:
	label.text = "Acerto! Dano %.1f | Vida dummy %.1f" % [amount, remaining_health]
