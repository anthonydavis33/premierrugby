class_name PlayConfig
extends Resource
## Passing, tackling and restart tuning. Metres, seconds, and ticks (60 per second).

@export_group("Passing")
@export var short_pass_speed: float = 17.0
@export var long_pass_speed: float = 24.0
## Holding a pass button this long throws the long pass.
@export var long_pass_hold_ticks: int = 12
## How much of a receiver's sideways speed a pass allows for, 0 to 1.
@export var sideways_lead: float = 0.3
## Teammates less far to the side than this, like the support runner, only get a pass if nobody is wider.
@export var min_pass_width: float = 2.0
@export var catch_radius: float = 1.2
@export var intercept_radius: float = 0.9
@export var pickup_radius: float = 1.0
## Forward speed in m/s the referee lets go.
@export var forward_tolerance: float = 1.5
## How fast a loose ball slows down, in m/s per second.
@export var ball_friction: float = 9.0
@export var carry_speed_scale: float = 0.95

@export_group("Tackling")
@export var lunge_speed: float = 12.0
@export var lunge_ticks: int = 14
@export var miss_recovery_ticks: int = 28
@export var tackle_reach: float = 1.4
@export var down_ticks: int = 60
## Being tackled this soon after a catch is a knock-on.
@export var catch_window_ticks: int = 24
## The host tests a laggy tackler against what they saw, up to this far back and this much extra distance.
@export var max_rewind_ticks: int = 24
@export var rewind_forgiveness: float = 3.0

@export_group("Tries")
@export var try_points: int = 5
@export var dive_ticks: int = 10
@export var dive_speed: float = 4.0
## A loose ball in goal this close can be grounded.
@export var ground_reach: float = 1.8

@export_group("Attacking line")
@export var line_spacing: float = 7.0
@export var line_first_depth: float = 3.0
@export var line_extra_depth: float = 1.5

@export_group("Breaks")
@export var half_time_ticks: int = 900
## Presses this soon are ignored, so nobody skips the result by accident.
@export var break_min_ticks: int = 45

@export_group("Restarts")
@export var whistle_ticks: int = 150
@export var try_ticks: int = 210
@export var start_ticks: int = 90
## How long everyone waits before walking to the restart, so the call can be read.
@export var whistle_hold_ticks: int = 40
@export var defence_distance: float = 9.0
## Rows of players waiting for a kickoff, from halfway.
@export var kickoff_front: float = 13.0
@export var kickoff_deep: float = 25.0
## Restarts are never closer than this to a line.
@export var mark_margin: float = 5.0
