class_name MovementConfig
extends Resource
## Player movement tuning. Metres, seconds. Stamina runs from 0 to 1.

@export var jog_speed: float = 6.5
@export var sprint_speed: float = 9.5
@export var acceleration: float = 32.0
@export var deceleration: float = 42.0

@export_group("Stamina")
@export var sprint_drain: float = 0.2
@export var jog_regen: float = 0.07
@export var idle_regen: float = 0.15
## A player who runs out cannot sprint again until stamina is back above this.
@export var recover_threshold: float = 0.25

@export_group("Bodies")
@export var body_radius: float = 0.55

@export_group("Switching")
## Cosine of the half angle searched when a direction is held. 0.35 is about 70 degrees.
@export var switch_cone_cos: float = 0.35
