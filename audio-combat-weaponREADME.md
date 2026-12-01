# Módulos Godot 4: combate, armas e áudio

## Estrutura

```text
res://
├── project.godot
├── combat/
│   ├── combat_controller.gd
│   ├── dummy_enemy.gd
│   ├── hitbox.gd
│   ├── hurtbox.gd
│   ├── staff.tscn
│   ├── staff_data.tres
│   ├── test_combate.gd
│   ├── test_combate.tscn
│   ├── weapon.gd
│   └── weapon_data.gd
└── audio/
    ├── audio_manager.gd
    ├── default_bus_layout.tres
    ├── music/
    └── sfx/{player,enemies,world}/
```

## Arquivos e branches

### `feature/sistema-de-combate`

- `combat/combat_controller.gd`: ações de entrada, estado, cooldown e sinal do ataque.
- `combat/hitbox.gd`, `combat/hurtbox.gd`: detecção e contrato modular de dano.
- `combat/dummy_enemy.gd`: dummy de teste com vida placeholder.
- `combat/test_combate.gd`, `combat/test_combate.tscn`: teste isolado.

### `feature/sistema-de-armas`

- `combat/weapon_data.gd`, `combat/staff_data.tres`: dados configuráveis do bastão.
- `combat/weapon.gd`, `combat/staff.tscn`: arma base, ataque, extensão e ponto de evolução do arremesso.

### `feature/sistema-de-audio`

- `audio/audio_manager.gd`, `audio/default_bus_layout.tres`: pool, catálogos, buses e persistência.

`project.godot` e este README dão suporte aos três módulos e devem ser combinados na branch de integração.

## Configuração

- Layers (nomes do projeto): 1 World, 2 Player, 3 Enemies, 4 Hurtboxes, 5 PlayerHitboxes. `Hitbox` usa layer 5 e máscara 4; `Hurtbox` usa layer 4 sem máscara. Corpos físicos devem usar as layers 1–3 conforme o ator.
- Input Map: `attack` (F) e `extend_attack` (G). Remapeie no projeto final conforme os controles do Player.
- Autoload: `AudioManager` está declarado no `project.godot` como `res://audio/audio_manager.gd`.
- Buses: layout `Master`, `Music`, `SFX`; Music/SFX enviam ao Master. O layout acompanha este projeto e deve ser incorporado ao layout final.
- Áudio: catálogo aponta caminhos `.ogg`; até os arquivos serem adicionados, chamadas avisam no console e retornam sem erro.
- Teste: abrir `res://combat/test_combate.tscn`; F ataca e G estende o bastão. O dummy registra dano no console. Cena selecionada como inicial do projeto exemplo.

## COMO INTEGRAR

- **Player:** adicione `CombatController` como filho, `Staff` como nó da arma, atribua `CombatController.weapon` ao Staff e preserve `attack`/`extend_attack` no Input Map. Posicione/espelhe a arma para acompanhar direção do personagem. Emita/conecte `attacking_changed` se animações do Player precisarem refletir o estado. Para pulo, dano e morte, pode chamar `/root/AudioManager.play_sfx("player_jump"|"player_damage"|"player_death")`.
- **Inimigos:** adicione um nó `Area2D` com script `Hurtbox` e `CollisionShape2D` (layer 4); alinhe sua máscara com as layers desejadas. O nó do inimigo ou um ancestral deve implementar `take_damage(amount: float, source: Node)`. Alternativamente, conecte `Hurtbox.hit_received` para outro sistema de vida.
- **Vida:** substitua `dummy_enemy.gd` e mantenha a assinatura `take_damage(amount, source)` no ator receptor, ou conecte `hit_received` ao componente oficial. `Hurtbox` não guarda vida e não depende do sistema de Vida.
- **HUD:** conecte `CombatController.attacking_changed` para indicar ataque/cooldown se desejado; conecte os sinais do sistema de Vida para exibir saúde. Os módulos não acessam nós da HUD.
- **Áudio:** demais sistemas chamam `play_sfx(nome)`, `play_music(nome)` ou `stop_music()`. Para adicionar som, inclua arquivo e entrada no dicionário de catálogo. Volume: `set_bus_volume("Music", 0.7)` (escala linear 0–1).

## Placeholders e TODOs

- `dummy_enemy.gd` é apenas vida de teste; substituir pelo componente oficial de Vida mantendo o contrato.
- Arte e animações do bastão são `ColorRect` de placeholder; trocar por `Sprite2D`/`AnimationPlayer` sem alterar o contrato Weapon.
- O arremesso só tem estado `is_thrown` e sinal `throw_requested`; projétil, ida e retorno não foram implementados.
- Catálogos de áudio usam caminhos reservados sem arquivos de áudio fornecidos.
- Não foram adicionados scripts dos sistemas Player, Inimigos, Vida, Fases ou HUD.

## Commits sugeridos

- Combate: `feat: add modular hitbox combat system`
- Armas: `feat: add configurable staff weapon and extension attack`
- Áudio: `feat: add audio manager with buses and volume settings`
