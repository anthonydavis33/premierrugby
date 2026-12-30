class_name SetKick
extends RefCounted
## A kickoff or conversion being taken. Only meaningful in those phases.

enum Stage { AIM, POWER, FLYING }

var team: int = 0
var kicker: int = 0
var spot: Vector2 = Vector2.ZERO
var ticks: int = 0
var stage: Stage = Stage.AIM
## When the current stage began.
var stage_at: int = 0
## Where the aim line was stopped, in radians off the middle of the posts.
var aim: float = 0.0
## What a kick at goal is worth.
var points: int = 0


func begin(kicking: int, who: int, where: Vector2) -> void:
	copy_from(SetKick.new())
	team = kicking
	kicker = who
	spot = where


func next_stage(to: Stage) -> void:
	stage = to
	stage_at = ticks


func copy_from(o: SetKick) -> void:
	team = o.team
	kicker = o.kicker
	spot = o.spot
	ticks = o.ticks
	stage = o.stage
	stage_at = o.stage_at
	aim = o.aim
	points = o.points
