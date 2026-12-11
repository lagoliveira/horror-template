class_name LightComponent
extends Component
## Lanterna: liga/desliga e feixe (ADR-0002).
##
## Consome context.input_state.flashlight_pressed. Óleo e intensidade ficam
## reservados para conteúdo posterior. Não altera o estado global nem lê input
## diretamente.


## SpotLight3D que representa o feixe; ausente, o estado é mantido mas sem
## efeito visual (apenas warning).
@export var light_path: NodePath
## Estado inicial da lanterna ao inicializar.
@export var starts_on: bool = false


## Estado lógico da lanterna, independente de haver nó de luz atribuído.
var flashlight_on: bool = false

var _light: SpotLight3D


func component_id() -> StringName:
	return &"Light"


## Resolve o SpotLight3D e aplica o estado inicial. Sem luz, registra warning em
## vez de erro: o componente continua funcional como estado lógico.
func on_initialized() -> void:
	_light = get_node_or_null(light_path) as SpotLight3D

	if _light == null:
		push_warning("LightComponent sem SpotLight3D; a lanterna não terá efeito visual.")

	flashlight_on = starts_on
	_apply_state()


## Alterna a lanterna quando o input registra flashlight_pressed no frame.
## Não lê Input diretamente; consome o InputState publicado.
func update_from_context(_delta: float) -> void:
	if not is_initialized:
		return

	if context.input_state.flashlight_pressed:
		toggle()


## Inverte o estado da lanterna e aplica ao nó de luz.
func toggle() -> void:
	flashlight_on = not flashlight_on
	_apply_state()


## Sincroniza a visibilidade do nó de luz com o estado lógico.
func _apply_state() -> void:
	if _light != null:
		_light.visible = flashlight_on
