class_name RuckConfig
extends Resource
## Ruck tuning. Metres and ticks (60 per second). The contest bar runs from -1 (stolen) to 1 (kept).

@export_group("Numbers")
## Most players each side can send in, counting the automatic first one.
@export var max_committed: int = 4
## How fast each extra player moves the bar, per second.
@export var push_per_player: float = 0.45
## Head start for the side that brought the ball in, per second.
@export var attack_edge: float = 0.08

@export_group("Timing")
## Late enough that a laggy player has seen the ruck form, and that the first players have arrived.
@export var first_beat: int = 48
@export var beat_interval: int = 28
## A press this close to a beat counts as on it.
@export var beat_window: int = 4
## A press on the beat only counts if you left the button alone this long first, so mashing never hits beats by luck.
@export var beat_rest: int = 15
@export var beat_push: float = 0.28
@export var mash_push: float = 0.03
## Presses closer together than this do nothing, so a turbo button is no use.
@export var mash_gap: int = 5

@export_group("Ending")
## Nobody has pushed the bar to an end by now: whoever is ahead wins.
@export var max_ticks: int = 138
## One side being there alone for this long wins it.
@export var alone_ticks: int = 40
## Pause between winning and the ball being playable. Covers lag and stops presses meant for the contest
## from throwing a pass.
@export var release_ticks: int = 20
## The player at the base picks it up on their own after this long.
@export var auto_pickup_ticks: int = 140
## By now the ball is theirs even if something kept them from reaching it, so a ruck always ends.
@export var give_up_ticks: int = 300
## How long players who were in the ruck take to get going again.
@export var unbind_ticks: int = 45

@export_group("Shape")
## Where players bind: x is sideways, y is how far back on their own side.
@export var slots: PackedVector2Array = [Vector2(0, 0.8), Vector2(-0.95, 1.1), Vector2(0.95, 1.1), Vector2(0, 1.9)]
@export var bind_distance: float = 0.5
@export var ball_depth: float = 2.4
@export var base_depth: float = 3.0
## How close the player at the base has to be. More than two bodies wide, so standing on the ball does not block them.
@export var base_reach: float = 1.5
## How far from the ruck the AI defensive line stands.
@export var defence_gap: float = 7.0
