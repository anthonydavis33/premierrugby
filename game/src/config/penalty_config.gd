class_name PenaltyConfig
extends Resource
## Offside, big hits and penalties. Metres and ticks (60 per second).

@export_group("Offside")
## The line at a ruck is this far behind the last bound player, and never closer to the ball than this.
@export var line_margin: float = 0.4
@export var line_min_depth: float = 1.3
## Offside ends once the other team has carried the ball this far.
@export var carry_distance: float = 5.0
## Being ahead of a kicker by less than this is let go.
@export var kick_tolerance: float = 0.5
## An offside player pressed up against the ball carrier for this long is in the way.
@export var contact_distance: float = 1.25
@export var contact_ticks: int = 15

@export_group("Big hit")
## Still holding the tackle button this long into the dive turns it into a big hit.
@export var big_hit_after: int = 7
@export var big_hit_ticks: int = 16
@export var big_hit_speed: float = 14.0
@export var big_hit_reach: float = 1.55
@export var big_hit_recovery: int = 50
## Landing it this early knocks the ball loose.
@export var big_hit_sweet_ticks: int = 7
## Landing it this close to the end is mistimed, and high.
@export var big_hit_late_ticks: int = 4
## High if the carrier has changed direction by more than this since the big hit began, in degrees.
@export var high_turn: float = 35.0
@export var spill_speed: float = 6.0

@export_group("Penalty")
@export var points: int = 3
@export var stoppage_ticks: int = 110
@export var choose_ticks: int = 480
@export var retreat: float = 10.0
## Too far to kick at goal beyond this.
@export var goal_range: float = 38.0
