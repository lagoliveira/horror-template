class_name PhysicsLayers
extends RefCounted
## Tabela canônica de camadas de física 3D (ADR-0001, seção 6).
##
## Nomes semânticos são resolvidos para bits aqui. Nenhum script ou cena deve
## usar números de camada soltos. As camadas 7–32 ficam livres; não reservar sem
## ADR. Os nomes também devem estar registrados em project.godot [layer_names].


const WORLD := 1
const PLAYER := 2
const INTERACTABLE := 3
const TRIGGER := 4
const ITEM := 5
const NPC := 6

## Mapa nome semântico -> número do bit (1-based) usado por layer_value/mask_for.
const LAYER_BITS: Dictionary = {
	&"world": WORLD,
	&"player": PLAYER,
	&"interactable": INTERACTABLE,
	&"trigger": TRIGGER,
	&"item": ITEM,
	&"npc": NPC,
}


## Retorna o bit (1-based) da camada. Nome desconhecido registra erro e retorna 0,
## que os chamadores tratam como camada inválida.
static func layer_bit(layer_name: StringName) -> int:
	var bit: int = LAYER_BITS.get(layer_name, 0)

	if bit == 0:
		push_error("Camada de física desconhecida: %s" % layer_name)

	return bit


## Retorna o valor de máscara (1 << (bit - 1)) para uma única camada. Nome
## desconhecido resulta em 0 (sem bits) após o erro de layer_bit().
static func layer_value(layer_name: StringName) -> int:
	var bit := layer_bit(layer_name)

	if bit == 0:
		return 0

	return 1 << (bit - 1)


## Combina várias camadas por OR em uma máscara. Nomes inválidos contribuem com 0
## (e registram erro via layer_value), sem interromper as demais.
static func mask_for(layer_names: Array) -> int:
	var mask := 0

	for layer_name in layer_names:
		mask |= layer_value(StringName(layer_name))

	return mask
