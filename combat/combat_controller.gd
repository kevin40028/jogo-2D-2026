class_name CombatController
extends Node
## Controlador desacoplado do Player; basta conectá-lo a uma arma Weapon.

signal attacking_changed(attacking: bool)
signal attack_performed(weapon_name: String)

@export var weapon: Weapon
@export var attack_action: StringName = &"attack"
@export var extend_action: StringName = &"extend_attack"
@onready var cooldown_timer: Timer = $CooldownTimer
var is_attacking: bool = false
var _busy: bool = false

func _ready() -> void:
	cooldown_timer.one_shot = true
	if weapon != null:
		weapon.attack_finished.connect(_on_attack_finished)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(attack_action):
		attack(false)
	elif event.is_action_pressed(extend_action):
		attack(true)

func attack(extended: bool = false) -> void:
	if _busy or weapon == null or weapon.data == null:
		return
	_busy = true
	is_attacking = true
	attacking_changed.emit(true)
	attack_performed.emit(weapon.data.weapon_name)
	var audio_manager: Node = get_node_or_null("/root/AudioManager")
	if audio_manager != null and audio_manager.has_method("play_sfx"):
		audio_manager.call("play_sfx", weapon.data.attack_sfx)
	if extended:
		weapon.extend_attack()
	else:
		weapon.perform_attack()
	cooldown_timer.start(weapon.data.cooldown)

func _on_attack_finished() -> void:
	is_attacking = false
	attacking_changed.emit(false)

func _process(_delta: float) -> void:
	if _busy and cooldown_timer.is_stopped() and not is_attacking:
		_busy = false
