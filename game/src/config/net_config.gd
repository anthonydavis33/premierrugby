class_name NetConfig
extends Resource
## Network tuning. Ticks are simulation ticks (60 per second).

@export var default_port: int = 7777
@export var snapshot_interval_ticks: int = 2
## How far in the past remote players are drawn. Must cover a couple of snapshot intervals.
@export var interpolation_delay_ticks: float = 4.0
@export var max_extrapolation_ticks: float = 6.0
## Each input packet repeats this many recent inputs.
@export var input_redundancy: int = 8
## Inputs the host keeps queued to ride out jitter.
@export var input_buffer_target: int = 2
@export var input_buffer_max: int = 8
@export var max_pending_inputs: int = 120
## Play stays frozen this long after a lost connection comes back.
@export var resume_ticks: int = 120

@export_group("Correction smoothing")
@export var smoothing_rate: float = 12.0
## Errors larger than this many metres snap instead of sliding.
@export var snap_distance: float = 4.0
