class_name BotConfig
extends Resource
## How good the AI opponent is. Ticks are 1/60 of a second.

## How old its view of your players is. Higher is easier.
@export var reaction_ticks: int = 12
## How long it takes to go for someone who has just caught the ball, picked between these each time.
## Below the catch window (24) the tackle can force a knock-on.
@export var notice_ticks_min: int = 14
@export var notice_ticks_max: int = 36
## Largest error when aiming a tackle, in degrees. Higher is easier.
@export var tackle_error_degrees: float = 22.0
## It lunges when it thinks the carrier is this close, in metres.
@export var tackle_range: float = 2.8
@export var tackle_cooldown_ticks: int = 45
## It looks to pass when a defender is this close, in metres.
@export var pressure_distance: float = 5.0
## It only passes to someone with this much room, in metres.
@export var receiver_space: float = 6.0
@export var pass_cooldown_ticks: int = 35
@export var switch_cooldown_ticks: int = 30
