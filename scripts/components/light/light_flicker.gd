extends OmniLight3D
## Flicker sutil e barato para luzes estáticas de ambiente.
##
## Modula light_energy em torno de um valor base com ruído senoidal
## determinístico (sem RandomNumberGenerator por frame). Desligável por export.
## Não usa Timer/Node extra por frame; custo é um cálculo por frame por luz.

@export var enabled: bool = true
## Amplitude relativa da oscilação (0.08 = ±8%).
@export_range(0.0, 0.5, 0.01) var flicker_amount: float = 0.08
## Velocidade da oscilação.
@export_range(0.1, 20.0, 0.1) var flicker_speed: float = 5.5
## Força de um "apagão" curto ocasional (0 = sem apagão).
@export_range(0.0, 1.0, 0.05) var dip_strength: float = 0.15

var _base_energy: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	_base_energy = light_energy
	# Fase por posição para luzes não piscarem em sincronia perfeita.
	_phase = global_position.x * 1.7 + global_position.z * 2.3


func _process(delta: float) -> void:
	if not enabled:
		return
	_phase += delta * flicker_speed
	# Combinação de senos para um padrão irregular mas suave (barato).
	var wave := sin(_phase) * 0.7 + sin(_phase * 2.37 + 1.1) * 0.3
	var dip := 0.0
	if dip_strength > 0.0:
		# "Dip" raro e suave baseado em seno lento.
		dip = maxf(0.0, sin(_phase * 0.31))
		dip = pow(dip, 12.0) * dip_strength
	light_energy = maxf(0.0, _base_energy * (1.0 + wave * flicker_amount - dip))
