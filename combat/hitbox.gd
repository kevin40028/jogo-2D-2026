class_name Hitbox
extends Area2D
## Area que detecta Hurtboxes. Ative-a apenas durante a janela de ataque.

@export var damage: float = 1.0
@export var source: Node
var _already_hit: Dictionary[int, bool] = {}

func _ready() -> void:
	monitoring = false
	monitorable = false
	collision_layer = 1 << 4 # layer 5: PlayerHitboxes
	collision_mask = 1 << 3 # layer 4: Hurtboxes
	area_entered.connect(_on_area_entered)

func begin_swing(amount: float, attack_source: Node) -> void:
	damage = amount
	source = attack_source
	_already_hit.clear()
	monitoring = true
	# Abrange Hurtboxes que já estavam dentro da área ao iniciar o ataque.
	for area: Area2D in get_overlapping_areas():
		_try_hit(area)

func end_swing() -> void:
	monitoring = false

func _on_area_entered(area: Area2D) -> void:
	_try_hit(area)

func _try_hit(area: Area2D) -> void:
	if not area is Hurtbox:
		return
	var hurtbox := area as Hurtbox
	var target_id := hurtbox.get_instance_id()
	if _already_hit.has(target_id):
		return
	_already_hit[target_id] = true
	hurtbox.receive_hit(damage, source)
