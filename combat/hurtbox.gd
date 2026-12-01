class_name Hurtbox
extends Area2D
## Contrato de entrada de dano. Pode ser filho de qualquer ator.

signal hit_received(amount: float, source: Node)

func _ready() -> void:
	collision_layer = 1 << 3 # layer 4: Hurtboxes
	collision_mask = 0
	monitoring = false
	monitorable = true

func receive_hit(amount: float, source: Node) -> void:
	hit_received.emit(amount, source)
	var target: Node = get_parent()
	while target != null:
		if target.has_method("take_damage"):
			target.call("take_damage", amount, source)
			return
		target = target.get_parent()
	push_warning("Hurtbox sem ancestral com take_damage(amount, source).")
