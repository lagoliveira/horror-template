class_name Player
extends CharacterBase
## Protagonista: instância concreta de CharacterBase (ADR-0001).
##
## Não adiciona comportamento próprio; toda capacidade vem dos componentes e da
## HSM da cena. A única responsabilidade extra é anunciar o spawn via EventBus
## após a inicialização do personagem.


## Hook do CharacterBase chamado ao fim da inicialização: anuncia que o Player
## está pronto para consumidores que dependem do sinal EventBus.player_spawned.
func _on_character_initialized() -> void:
	EventBus.player_spawned.emit(self)
