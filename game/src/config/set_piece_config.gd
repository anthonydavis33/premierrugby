class_name SetPieceConfig
extends Resource
## Scrums and lineouts. Metres and ticks (60 per second).

@export_group("Who")
## Places in the team, counting from 0. Three forwards, one of whom throws, and whoever plays it from the base.
@export var forwards: PackedInt32Array = [0, 1, 2]
@export var thrower: int = 1
@export var half: int = 3

@export_group("Timing")
## A press this far from the right moment is worth nothing, and exactly right is worth 1.
@export var press_window: int = 14
## The closing ring appears this long before the moment. Presses before that are ignored.
@export var ring_ticks: int = 40
## Pause between winning and the ball being playable.
@export var release_ticks: int = 20
@export var stoppage_ticks: int = 150

@export_group("Scrum")
@export var hit_at: int = 60
## The push comes this long after the hit, and up to feed_vary later, so it cannot be learnt by heart.
@export var feed_after: int = 55
@export var feed_vary: int = 30
## Head start for the side putting it in. About 75% of scrums when both people are equally good.
@export var scrum_edge: float = 0.2
## Everyone else stays this far back until the ball is out.
@export var scrum_hold: float = 5.0

@export_group("Lineout")
## How long there is to choose where to throw or jump.
@export var throw_at: int = 90
@export var flight_ticks: int = 40
@export var flight_vary: int = 15
## Jumping in the wrong place costs the defenders this much. In the right place it is an even contest.
@export var wrong_guess: float = 0.25
## Front, middle and back, in from touch.
@export var zones: PackedFloat32Array = [5.0, 8.5, 12.0]
@export var lineout_hold: float = 10.0
@export var jump_ticks: int = 30

@export_group("Shape")
## Where the front row binds: sideways, and back on their own side.
@export var scrum_slots: PackedVector2Array = [Vector2(-0.95, 0.75), Vector2(0, 0.75), Vector2(0.95, 0.75)]
@export var ball_depth: float = 2.4
@export var base_depth: float = 3.2
