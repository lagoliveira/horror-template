class_name InputState
extends RefCounted
## Input intents published by InputComponent (ADR-0002).
##
## This object does not read devices. It is the contract between the single
## input reader and consumers (states, camera, movement, interaction, light).
## Persistent fields reflect the frame state; *_pressed fields are one-shot and
## cleared at the end of the pipeline by clear_one_shot().


## Local movement axis: x = strafe, y = forward.
var move: Vector2 = Vector2.ZERO
## Look delta accumulated since the last consumption (mouse + analog).
var look_delta: Vector2 = Vector2.ZERO
## Run held in this frame.
var run: bool = false
## Interact pressed in this frame (one-shot).
var interact_pressed: bool = false
## Interact held (hold), used for continuous interactions.
var interact_held: bool = false
## Pause pressed in this frame (intent, not actual pause).
var pause_pressed: bool = false
## Status/objectives pressed in this frame (one-shot).
var status_pressed: bool = false
## Flashlight toggled in this frame (one-shot).
var flashlight_pressed: bool = false
## Zoom held in this frame.
var zoom_held: bool = false


## Clears only the one-shot intents (pressed). Must be called at the end of the
## physics pipeline so each press is consumed once.
func clear_one_shot() -> void:
	interact_pressed = false
	pause_pressed = false
	status_pressed = false
	flashlight_pressed = false


## Clears all state, including persistent fields. Used when gameplay is
## disabled, so residual intents do not move the character.
func reset() -> void:
	move = Vector2.ZERO
	look_delta = Vector2.ZERO
	run = false
	zoom_held = false
	clear_one_shot()
	interact_held = false
