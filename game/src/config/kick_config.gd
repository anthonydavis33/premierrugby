class_name KickConfig
extends Resource
## Kicking tuning. Metres, seconds, and ticks (60 per second).

@export_group("From hand")
## Holding a kick button this long gives full distance.
@export var full_power_ticks: int = 45
@export var punt_min: float = 10.0
@export var punt_max: float = 38.0
@export var grubber_min_speed: float = 11.0
@export var grubber_max_speed: float = 19.0
@export var drop_min: float = 14.0
@export var drop_max: float = 42.0
## Running speed while holding a kick button.
@export var charge_speed_scale: float = 0.55
## A drop goal aims at the posts but sways this far either side, in degrees. Let go when it lines up.
@export var drop_sway: float = 8.0
@export var drop_sway_ticks: int = 70

@export_group("Flight")
@export var gravity: float = 14.0
## Time in the air for a very short kick, and how much each metre adds.
@export var hang_base: float = 1.1
@export var hang_per_metre: float = 0.03
@export var grubber_hop: float = 2.0
## Players can reach a ball up to this high.
@export var reach_height: float = 1.6
## A ball skidding along faster than this can only be stopped from this close.
@export var skid_speed: float = 9.0
@export var skid_reach: float = 0.65
## The kicker cannot touch it again for this long.
@export var kicker_lock_ticks: int = 25
## Follow-through: how long the kicker takes to get going again. Stops chips to yourself being free metres.
@export var follow_through_ticks: int = 3

@export_group("Bounce")
## Largest change of direction on a bounce, in degrees.
@export var bounce_angle: float = 20.0
@export var grubber_bounce_angle: float = 7.0
## How much speed and height a bounce keeps.
@export var bounce_speed: float = 0.5
@export var grubber_bounce_speed: float = 0.9
@export var bounce_height: float = 0.4
## Height varies by this fraction either way.
@export var bounce_variation: float = 0.35
## Slower than this off the ground and it just rolls.
@export var roll_below: float = 1.3

@export_group("Kickoff")
@export var kickoff_min: float = 7.0
@export var kickoff_max: float = 36.0
@export var kickoff_must_travel: float = 10.0
## Furthest from straight ahead it can be aimed, in degrees.
@export var kickoff_aim: float = 55.0
## The kick is taken for you after this long.
@export var kickoff_limit_ticks: int = 480

@export_group("Posts")
@export var post_half_width: float = 2.8
@export var bar_height: float = 3.0
@export var conversion_points: int = 2
@export var drop_goal_points: int = 3

@export_group("Conversion")
## Distance back from the try line in front of the posts, and extra for each metre out wide.
@export var conversion_distance: float = 18.0
@export var conversion_extra: float = 0.35
@export var aim_sweep: float = 13.0
@export var aim_sweep_ticks: int = 100
@export var power_sweep_ticks: int = 90
## The green part of the power bar, 0 to 1. Below it falls short, above it swings wide.
@export var power_low: float = 0.6
@export var power_high: float = 0.86
## Degrees off line at the very top of the bar.
@export var overhit_angle: float = 18.0
@export var conversion_limit_ticks: int = 600
