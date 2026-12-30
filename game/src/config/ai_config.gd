class_name AiConfig
extends Resource
## How teammates behave when nobody is controlling them. Both teams use the same values.
## Metres, metres per second, and ticks (60 per second).

@export_group("Attack")
## The support runner follows this far behind the carrier.
@export var support_depth: float = 4.5
## The line stands this much deeper when the carrier is standing still, so it can run onto the ball.
@export var standing_extra_depth: float = 2.5

@export_group("Defence")
## The line closes to this distance from the ball, then holds its ground.
@export var line_gap: float = 5.0
@export var line_spacing: float = 7.0
## How far the line slides towards the ball's side, 0 to 1.
@export var line_slide: float = 0.6
## The cover defender waits this far behind the ball.
@export var cover_depth: float = 15.0
## And drops back this far when someone shapes to kick.
@export var kick_cover_depth: float = 27.0

@export_group("Tackling")
## AI defenders only tackle a carrier this close who is running at them.
@export var tackle_range: float = 2.3
## How far off a direct line at them the carrier can be.
@export var tackle_channel: float = 1.0
@export var min_closing_speed: float = 2.0
## Shorter than a person's reach.
@export var tackle_reach: float = 1.25
## How long after a catch they react.
@export var notice_ticks: int = 10

@export_group("Auto-switching")
## Beaten: the carrier is past you by this much and at least this far away.
@export var beaten_by: float = 3.0
@export var beaten_distance: float = 5.0
## A pass caught further from you than this hands you a closer defender.
@export var pass_away_distance: float = 12.0
## Never hand over a defender this close to the carrier: there is no time to react, and it would
## cancel the tackle they were about to make.
@export var handover_distance: float = 5.0
## No automatic switch this soon after the last switch.
@export var switch_lock_ticks: int = 40
