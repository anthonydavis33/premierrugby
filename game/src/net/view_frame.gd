class_name ViewFrame
extends RefCounted
## What to draw this frame. Views read this and never see networking or the sim.

var phase: MatchPhase.Id = MatchPhase.Id.OPEN_PLAY
var team_size: int
var local_team: int
## Index of the player the local person runs.
var controlled: int
var positions: PackedVector2Array
var facings: PackedFloat32Array
var staminas: PackedFloat32Array
var exhausted: PackedByteArray
var actions: PackedByteArray
var offside: PackedByteArray
## Each team's offside line at a ruck, as a y in metres. INF when there is none.
var offside_lines: PackedFloat32Array = [INF, INF]

var ball_pos: Vector2
var ball_height: float
## Index of the carrier, or -1.
var ball_holder: int = -1
var ball_mode: BallState.Mode
var ball_kind: BallState.Kick

## Which team attacks up the screen. They swap for the second half.
var up_team: int = 0
var half: int = 1
## Seconds left on the clock, and whether it has run out with play still going on.
var clock_left: int
var time_up: bool
## Half time and full time.
var stats: PackedInt32Array
var ready: PackedInt32Array = [0, 0]
var break_time: float
var frozen: int

var scores: PackedInt32Array = [0, 0]
## The referee's call, or NONE while play is on, and who gets the ball.
var call_id: Stoppage.Call = Stoppage.Call.NONE
var call_team: int = 0
var call_next: Stoppage.Next
var call_mark: Vector2
## Who the penalty was against, or -1.
var call_offender: int = -1
## A penalty waiting for its team to choose, or null. Read only.
var penalty: SetKick
var can_kick_at_goal: bool
var seconds_left: int

## The ruck, or null outside one. Read only.
var ruck: RuckState
## ruck.ticks plus the part of a tick since, for drawing the beat smoothly.
var ruck_time: float

## The scrum or lineout, or null outside one, and which. Read only.
var set_piece: SetPiece
var set_piece_time: float
var phase_shown: MatchPhase.Id
## How far off the ground each player is, 0 to 1. Only lineout jumpers leave it.
var lifts: PackedFloat32Array

## The conversion being taken, or null. Read only.
var set_kick: SetKick
var set_kick_time: float
## Who is about to kick off, or -1.
var kickoff_team: int = -1
## Where the kick you are holding would go, and where a kicked ball will come down. INF for none.
var kick_marker: Vector2 = Vector2.INF
var kick_kind: BallState.Kick
var landing: Vector2 = Vector2.INF


func _init(size: int, team: int) -> void:
	team_size = size
	local_team = team
	controlled = team * size
	var count := size * MatchState.TEAMS
	positions.resize(count)
	facings.resize(count)
	staminas.resize(count)
	exhausted.resize(count)
	actions.resize(count)
	offside.resize(count)
	lifts.resize(count)


func copy_status(index: int, p: PlayerState) -> void:
	staminas[index] = p.stamina
	exhausted[index] = 1 if p.exhausted else 0
	actions[index] = p.action
	offside[index] = 1 if p.offside else 0


## Things that are always shown exactly as the host last said.
func copy_official(state: MatchState) -> void:
	phase = state.phase
	half = state.half
	clock_left = ceili(maxf(0.0, state.half_ticks - state.clock) / MatchSim.TICK_RATE)
	time_up = ClockRules.time_up(state)
	stats = state.stats
	ready = state.ready
	break_time = float(state.break_ticks) / MatchSim.TICK_RATE
	frozen = state.frozen
	scores = state.scores
	# A penalty call stays up while its team decides, so there is time to read why.
	var showing := state.stoppage.active() or state.phase == MatchPhase.Id.PENALTY
	call_id = state.stoppage.call_id if showing else Stoppage.Call.NONE
	call_offender = state.stoppage.offender if showing else -1
	call_team = state.stoppage.team
	call_next = state.stoppage.next
	call_mark = state.stoppage.mark


## Reads the sim in the local person's own time. input is what they are holding now.
func copy_kicks(sim: MatchSim, input: InputFrame, fraction: float) -> void:
	var s := sim.state
	var ball := s.ball
	set_kick = s.set_kick if s.phase == MatchPhase.Id.CONVERSION else null
	set_kick_time = s.set_kick.ticks - 1.0 + fraction
	kickoff_team = s.set_kick.team if s.phase == MatchPhase.Id.KICKOFF else -1
	landing = KickRules.landing(ball, sim.config.kick) if ball.mode == BallState.Mode.KICK else Vector2.INF
	penalty = s.set_kick if s.phase == MatchPhase.Id.PENALTY else null
	can_kick_at_goal = PenaltyRules.can_kick_at_goal(s.set_kick.spot, s.set_kick.team, sim.config)
	seconds_left = ceili(maxf(0.0, sim.config.penalty.choose_ticks - s.set_kick.ticks) / MatchSim.TICK_RATE)
	for team in MatchState.TEAMS:
		offside_lines[team] = OffsideRules.ruck_line(sim, team) if s.phase == MatchPhase.Id.RUCK else INF
	kick_marker = Vector2.INF
	if s.kick_kind[local_team] != 0 and input != null and ball.holder == s.controlled[local_team]:
		kick_marker = KickRules.preview(sim, local_team, input)
		kick_kind = s.kick_kind[local_team] as BallState.Kick


func copy_ruck(state: MatchState, fraction: float) -> void:
	ruck = state.ruck if state.phase == MatchPhase.Id.RUCK else null
	ruck_time = state.ruck.ticks - 1.0 + fraction


## Our own sim if there is one, otherwise the last thing the host said.
func copy_set_piece(sim: MatchSim, latest: MatchState, fraction: float) -> void:
	var s := sim.state if sim != null else latest
	set_piece = s.set_piece if SetPieceRules.is_set_piece(s.phase) else null
	phase_shown = s.phase
	set_piece_time = s.set_piece.ticks - 1.0 + fraction
	lifts.fill(0.0)
	if sim == null or s.phase != MatchPhase.Id.LINEOUT:
		return
	for team in MatchState.TEAMS:
		var who := LineoutRules.jumper(sim, team)
		var since := set_piece_time - s.set_piece.press(team, 1)
		if who != -1 and s.set_piece.press(team, 1) > 0:
			lifts[who] = sin(clampf(since / sim.config.set_piece.jump_ticks, 0.0, 1.0) * PI)


## Where to draw the ball for a given ball state, once player positions are filled in.
func ball_spot(ball: BallState, loose_pos: Vector2) -> Vector2:
	if ball.mode == BallState.Mode.CARRIED:
		return positions[ball.holder] + Vector2.from_angle(facings[ball.holder]) * 0.55
	return loose_pos


## Which way a team attacks on screen. Only correct on the frame the views get.
func attack_dir(team: int) -> Vector2:
	return Vector2.UP if team == up_team else Vector2.DOWN


## The frame as it should look on screen. In the second half that is a half turn of this one, because in
## the sim the teams never swap ends. Like changing the view transform and leaving the world alone.
func on_screen() -> ViewFrame:
	if half == 1:
		return self
	var out := ViewFrame.new(team_size, local_team)
	for prop: Dictionary in get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			out.set(prop["name"], get(prop["name"]))
	out.up_team = 1
	out.positions = PackedVector2Array()
	out.facings = PackedFloat32Array()
	for i in positions.size():
		out.positions.append(-positions[i])
		out.facings.append(facings[i] + PI)
	out.ball_pos = -ball_pos
	out.call_mark = -call_mark
	out.kick_marker = -kick_marker
	out.landing = -landing
	out.offside_lines = [-offside_lines[0], -offside_lines[1]]
	if ruck != null:
		out.ruck = RuckState.new()
		out.ruck.copy_from(ruck)
		out.ruck.mark = -ruck.mark
	if set_piece != null:
		out.set_piece = SetPiece.new()
		out.set_piece.copy_from(set_piece)
		out.set_piece.mark = -set_piece.mark
	out.set_kick = _turned_kick(set_kick)
	out.penalty = _turned_kick(penalty)
	return out


static func _turned_kick(kick: SetKick) -> SetKick:
	if kick == null:
		return null
	var out := SetKick.new()
	out.copy_from(kick)
	out.spot = -kick.spot
	return out
