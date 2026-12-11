class_name InputState
extends RefCounted
## Intenções de input publicadas pelo InputComponent (ADR-0002).
##
## Este objeto não lê dispositivos. Ele é o contrato entre o leitor único de
## input e os consumidores (estados, câmera, movimento, interação, luz). Campos
## persistentes refletem o estado do frame; campos *_pressed são one-shot e
## limpos ao fim do pipeline por clear_one_shot().


## Eixo de movimento local: x = strafe, y = forward.
var move: Vector2 = Vector2.ZERO
## Delta de look acumulado desde o último consumo (mouse + analógico).
var look_delta: Vector2 = Vector2.ZERO
## Corrida segurada neste frame.
var run: bool = false
## Interação pressionada neste frame (one-shot).
var interact_pressed: bool = false
## Interação segurada (hold), usada para interações contínuas.
var interact_held: bool = false
## Pausa pressionada neste frame (intenção, não pausa efetiva).
var pause_pressed: bool = false
## Status/objetivos pressionado neste frame (one-shot).
var status_pressed: bool = false
## Lanterna alternada neste frame (one-shot).
var flashlight_pressed: bool = false
## Zoom segurado neste frame.
var zoom_held: bool = false


## Limpa apenas as intenções one-shot (pressed). Deve ser chamado ao fim do
## pipeline de física para que cada pressionamento seja consumido uma vez.
func clear_one_shot() -> void:
	interact_pressed = false
	pause_pressed = false
	status_pressed = false
	flashlight_pressed = false


## Zera todo o estado, incluindo campos persistentes. Usado quando o gameplay é
## desabilitado, para não deixar intenções residuais moverem o personagem.
func reset() -> void:
	move = Vector2.ZERO
	look_delta = Vector2.ZERO
	run = false
	zoom_held = false
	clear_one_shot()
	interact_held = false
