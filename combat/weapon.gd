class_name Weapon
extends Node2D
## Cena base para armas. A apresentação pode ser substituída por arte/animação.

signal attack_started
signal attack_finished
signal throw_requested

@export var data: WeaponData
@onready var hitbox: Hitbox = $Hitbox
@onready var visual: ColorRect = $Visual
var is_thrown: bool = false

func _ready() -> void:
	if data != null:
		set_reach(data.reach)

func set_reach(value: float) -> void:
	hitbox.position.x = value * 0.5
	var shape := hitbox.get_node("CollisionShape2D") as CollisionShape2D
	var rectangle := shape.shape as RectangleShape2D
	rectangle.size = Vector2(value, 24.0)
	visual.size.x = minf(value, 48.0)

func perform_attack() -> void:
	if data == null:
		push_warning("Weapon sem WeaponData atribuído.")
		return
	attack_started.emit()
	is_thrown = false
	set_reach(data.attack_reach)
	var tween := create_tween()
	visual.scale.x = 0.25
	hitbox.begin_swing(data.damage, get_parent())
	tween.tween_property(visual, "scale:x", 1.0, 0.12)
	tween.tween_interval(0.18)
	tween.tween_callback(hitbox.end_swing)
	tween.tween_callback(func() -> void: attack_finished.emit())

func extend_attack() -> void:
	if data == null:
		return
	attack_started.emit()
	is_thrown = false
	set_reach(data.reach)
	visual.scale.x = 0.05
	hitbox.begin_swing(data.damage, get_parent())
	var tween := create_tween()
	tween.tween_property(visual, "scale:x", 1.0, 0.18 / data.extension_speed)
	tween.tween_interval(0.2)
	tween.tween_property(visual, "scale:x", 0.05, 0.18 / data.retract_speed)
	tween.tween_callback(hitbox.end_swing)
	tween.tween_callback(func() -> void: attack_finished.emit())

func request_throw() -> void:
	# Estrutura inicial: movimento/projétil e recuperação ficam para uma etapa futura.
	if is_thrown:
		return
	is_thrown = true
	throw_requested.emit()
