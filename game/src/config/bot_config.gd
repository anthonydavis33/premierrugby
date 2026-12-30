class_name BotConfig
extends Resource
## How good the AI opponent is. Ticks are 1/60 of a second.

## How old its view of your players is. Higher is easier.
@export var reaction_ticks: int = 12
## How long it takes to go for someone who has just caught the ball, picked between these each time.
## Below the catch window (24) the tackle can force a knock-on.
@export var notice_ticks_min: int = 18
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

@export_group("Kicking")
## Chance per second of kicking from its own half, and of a drop goal in range.
@export var punt_chance: float = 0.14
@export var grubber_chance: float = 0.08
@export var drop_goal_chance: float = 0.15
## It only starts a kick with this much room, in metres.
@export var kick_space: float = 6.5
## Largest timing error on each conversion press.
@export var conversion_error_ticks: int = 8

@export_group("Penalties")
## Chance of going for a big hit instead of a safe tackle.
@export var big_hit_chance: float = 0.3
## Chance at each ruck of creeping up offside.
@export var offside_chance: float = 0.2
## Chance of kicking at goal when it is close enough and not too wide, and of kicking to touch otherwise.
@export var goal_chance: float = 0.6
@export var touch_chance: float = 0.5

@export_group("Set pieces")
## Largest timing error on each scrum or lineout press. Higher is easier.
@export var set_piece_error_ticks: int = 7

@export_group("Rucks")
## Largest timing error when pressing on a beat. Presses more than 4 ticks out miss it. Higher is easier.
@export var beat_error_ticks: int = 7
## Chance of trying for each beat.
@export var beat_chance: float = 0.85
## Chance of answering when the other side has more players in.
@export var match_numbers_chance: float = 0.5
## Chance of sending an extra player to try to steal the ball, or to win their own ball faster.
@export var steal_chance: float = 0.4
@export var quick_ball_chance: float = 0.35
@export var base_wait_min: int = 5
@export var base_wait_max: int = 35
