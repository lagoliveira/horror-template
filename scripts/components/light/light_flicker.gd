extends OmniLight3D
## Subtle, cheap flicker for static ambient lights.
##
## Modulates light_energy around a base value with deterministic sinusoidal noise
## (no RandomNumberGenerator per frame). Can be disabled via export.
## Does not use Timer/extra Node per frame; the cost is one calculation per frame
## per light.

@export var enabled: bool = true
## Relative oscillation amplitude (0.08 = ±8%).
@export_range(0.0, 0.5, 0.01) var flicker_amount: float = 0.08
## Oscillation speed.
@export_range(0.1, 20.0, 0.1) var flicker_speed: float = 5.5
## Strength of an occasional short "blackout" (0 = no blackout).
@export_range(0.0, 1.0, 0.05) var dip_strength: float = 0.15

var _base_energy: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	_base_energy = light_energy
	# Phase per position so lights do not flicker in perfect sync.
	_phase = global_position.x * 1.7 + global_position.z * 2.3


func _process(delta: float) -> void:
	if not enabled:
		return
	_phase += delta * flicker_speed
	# Combination of sines for an irregular but smooth pattern (cheap).
	var wave := sin(_phase) * 0.7 + sin(_phase * 2.37 + 1.1) * 0.3
	var dip := 0.0
	if dip_strength > 0.0:
		# Rare, smooth "dip" based on a slow sine.
		dip = maxf(0.0, sin(_phase * 0.31))
		dip = pow(dip, 12.0) * dip_strength
	light_energy = maxf(0.0, _base_energy * (1.0 + wave * flicker_amount - dip))
