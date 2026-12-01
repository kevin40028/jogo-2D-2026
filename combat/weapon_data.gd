class_name WeaponData
extends Resource
## Dados ajustáveis de arma, sem dependência do personagem.

@export var weapon_name: String = "weapon"
@export_range(0.0, 999.0, 0.1) var damage: float = 10.0
@export_range(8.0, 1000.0, 1.0) var attack_reach: float = 48.0
@export_range(8.0, 1000.0, 1.0) var reach: float = 48.0
@export_range(0.05, 10.0, 0.05) var cooldown: float = 0.45
@export_range(0.01, 10.0, 0.01) var extension_speed: float = 4.0
@export_range(0.01, 10.0, 0.01) var retract_speed: float = 4.0
@export_range(0.0, 999.0, 1.0) var throw_speed: float = 400.0
@export var attack_sfx: String = "player_attack"
