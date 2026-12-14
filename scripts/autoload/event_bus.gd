extends Node
## Barramento de sinais globais (ADR-0003).
##
## Contém somente declarações de sinais: sem estado, sem lógica e sem
## dependências de outros autoloads. Convenções: sinais de fato no passado
## (*_changed, *_collected, *_found, *_died) e intenções no imperativo/passado
## (*_requested). Payloads preferem IDs StringName a referências de nó.


## Emitido pelo GameManager em toda transição de estado global. previous é o
## estado anterior; current é o novo. Consumidores não devem alterar o estado
## em resposta a ele.
signal game_state_changed(previous: StringName, current: StringName)
## Emitido quando o protagonista termina a inicialização e anuncia o spawn.
signal player_spawned(player: Node)
## Emitido pelo InteractionComponent quando o alvo de foco muda. target pode ser
## null quando o foco é perdido.
signal interaction_focus_changed(target: Node)
## Emitido por ItemManager.collect() na primeira coleta bem-sucedida do item.
signal item_collected(item_id: StringName)
## Emitido por ItemManager.unlock_lore() quando uma entrada de lore é
## desbloqueada pela primeira vez.
signal lore_unlocked(lore_id: StringName)
## Emitido por GameManager.trigger_game_over() com a causa narrativa.
signal player_died(cause: StringName)
## Emitido por GameManager.trigger_ending() com o ending solicitado.
signal ending_requested(ending_id: StringName)
## Intenção de pausa publicada pelo CharacterBase a partir do InputState. Quem
## decide pausar é o GameManager.
signal pause_requested()
## Intenção de retomar o jogo. Consumida pelo GameManager.
signal resume_requested()
## Intenção de abrir a UI de status/objetivos.
signal status_requested()
## Pedido de efeito sonoro de UI. Consumido pelo SoundManager (play_ui).
signal ui_sound_requested(sound_id: StringName)
## Pedido de troca de contexto musical. Consumido pelo SoundManager.
signal music_context_changed(context: StringName)
## Pedido de troca da camada de ambiência. Consumido pelo SoundManager.
signal ambience_requested(ambience_id: StringName)
## Emitido pelo LevelManager após carregar um setor e reposicionar o Player.
signal sector_changed(sector_id: StringName)
## Pedido de legenda de acessibilidade para um som não verbal. O HUD resolve a
## chave de tradução e exibe pelo tempo indicado, sem revelar o significado do
## evento. Consumido pelo HUD; ignorado quando as legendas de sons estão off.
signal caption_requested(caption_key: StringName, duration: float)
## Pedido de vibração curta no gamepad (weak/strong em 0..1, duração em s).
## Consumido pelo SettingsManager, que respeita a preferência e os controles
## conectados. Em headless/teclado não há efeito físico.
signal haptic_requested(weak: float, strong: float, duration: float)
