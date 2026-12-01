extends Node2D
## Cena de validação: F ataca e G executa a extensão do bastão.

@onready var label: Label = $Instructions
@onready var enemy: CharacterBody2D = $DummyEnemy

func _ready() -> void:
	$DummyEnemy/Hurtbox.hit_received.connect(_on_dummy_hit)

func _on_dummy_hit(amount: float, _source: Node) -> void:
	label.text = "Acerto! Dano %.1f | Vida dummy %.1f" % [amount, enemy.health]
