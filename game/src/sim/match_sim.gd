class_name MatchSim
extends RefCounted
## The whole game simulation. No nodes, scenes or networking, so tests can run it headless.

const TICK_RATE: int = 60
const DT: float = 1.0 / TICK_RATE

var config: MatchConfig
var state: MatchState
## Only the host decides tackles, referee calls and scores. A predicting client sets this to false.
var authority: bool = true
## Only phases listed here can be entered. Each milestone adds more.
var _rules: Dictionary[MatchPhase.Id, PhaseRules] = {}
## Recent player positions, newest last. Host only, for judging laggy tackles.
var _history: Array[PackedVector2Array] = []
## Ticks until automatic switching may act again, per team. Host only.
var switch_lock: PackedInt32Array = [0, 0]
## Ticks an offside person has been up against the carrier, per team. Host only.
var contact: PackedInt32Array = [0, 0]
## Which way the carrier was going when each player's big hit began. Host only.
var hit_heading: Dictionary[int, Vector2] = {}


func _init(match_config: MatchConfig) -> void:
	config = match_config
	state = MatchState.new(config.team_size)
	_rules[MatchPhase.Id.OPEN_PLAY] = OpenPlayRules.new()
	_rules[MatchPhase.Id.RUCK] = RuckRules.new()
	_rules[MatchPhase.Id.KICKOFF] = KickoffRules.new()
	_rules[MatchPhase.Id.CONVERSION] = ConversionRules.new()
	_rules[MatchPhase.Id.PENALTY] = PenaltyRules.new()
	_rules[MatchPhase.Id.SCRUM] = ScrumRules.new()
	_rules[MatchPhase.Id.LINEOUT] = LineoutRules.new()
	_rules[MatchPhase.Id.HALF_TIME] = BreakRules.new()
	_rules[MatchPhase.Id.FULL_TIME] = _rules[MatchPhase.Id.HALF_TIME]
	state.half_ticks = roundi(config.half_minutes * 60.0 * TICK_RATE)
	place_formation()
	enter_phase(MatchPhase.Id.OPEN_PLAY)


func enter_phase(phase: MatchPhase.Id) -> bool:
	if not _rules.has(phase):
		push_error("Match phase %s is not built yet" % MatchPhase.Id.find_key(phase))
		return false
	state.phase = phase
	_rules[phase].enter(self)
	return true


func has_phase(phase: MatchPhase.Id) -> bool:
	return _rules.has(phase)


func begin_match() -> void:
	kick_off(state.first_kicker)


## Starts a half. The clock starts when the ball is kicked.
func kick_off(team: int) -> void:
	RefereeRules.blow(self, Stoppage.Call.START, team, Vector2.ZERO, Stoppage.Next.KICKOFF)


## The same two people again, on the same connection. The other team kicks off first this time.
func rematch() -> void:
	state.scores = [0, 0]
	state.stats.fill(0)
	state.half = 1
	state.clock = 0
	state.first_kicker = 1 - state.first_kicker
	kick_off(state.first_kicker)


## Which way a pass button throws, -1 or 1 across the pitch. The buttons follow the screen, which is
## turned around in the second half.
static func pass_side(s: MatchState, button: int) -> int:
	return -1 if (button == InputFrame.LEFT) == (s.half == 1) else 1


static func pass_button(s: MatchState, side: int) -> int:
	return InputFrame.LEFT if pass_side(s, InputFrame.LEFT) == side else InputFrame.RIGHT


## Team 0 attacks up the screen, team 1 attacks down.
static func attack_dir(team: int) -> Vector2:
	return Vector2.UP if team == 0 else Vector2.DOWN


func place_formation() -> void:
	for i in state.players.size():
		var team := state.team_of(i)
		var p := state.players[i]
		p.pos = config.formation.spot_for(i - state.first_of(team), team)
		p.vel = Vector2.ZERO
		p.facing = attack_dir(team).angle()


## Advances one tick. inputs holds one frame per team.
func step(inputs: Array[InputFrame]) -> void:
	if state.frozen == 0:
		_rules[state.phase].step(self, inputs, -1)
	_finish_tick(inputs, -1)
	if authority:
		_remember()


## Client prediction: advances only one team. The other team just carries on in a straight line,
## which is enough for our own defenders to react to.
func step_predicted(team: int, input: InputFrame) -> void:
	if not state.stoppage.active() and state.frozen == 0:
		for i: int in state.members(1 - team):
			state.players[i].pos += state.players[i].vel * DT
	var inputs: Array[InputFrame] = [input, input]
	if state.frozen == 0:
		_rules[state.phase].step(self, inputs, team)
	_finish_tick(inputs, team)


func _finish_tick(inputs: Array[InputFrame], only_team: int) -> void:
	for team in MatchState.TEAMS:
		switch_lock[team] = maxi(0, switch_lock[team] - 1)
		if only_team == -1 or only_team == team:
			state.prev_buttons[team] = inputs[team].buttons
	if state.frozen > 0:
		state.frozen -= 1
	else:
		ClockRules.step(state)
	state.tick += 1


func _remember() -> void:
	var positions := PackedVector2Array()
	for p in state.players:
		positions.append(p.pos)
	_history.append(positions)
	if _history.size() > config.play.max_rewind_ticks + 1:
		_history.pop_front()


## Called mid-tick, when the newest stored entry is one tick old.
func position_ago(index: int, ticks: int) -> Vector2:
	if ticks <= 0 or _history.is_empty():
		return state.players[index].pos
	return _history[maxi(0, _history.size() - ticks)][index]


## Which way a player was running, as someone with that much lag saw it.
func velocity_ago(index: int, ticks: int) -> Vector2:
	ticks = clampi(ticks, 0, config.play.max_rewind_ticks - 3)
	return (position_ago(index, ticks) - position_ago(index, ticks + 3)) / (3.0 * DT)


func pressed(team: int, input: InputFrame, button: int) -> bool:
	return input.held(button) and (state.prev_buttons[team] & button) == 0


## Pushes overlapping players apart and keeps everyone on the grass. Players on the ground or in a
## ruck do not block, so nobody can be walled off from the ball.
func resolve_bodies() -> void:
	var min_dist := config.movement.body_radius * 2.0
	var count := state.players.size()
	for a in count:
		var pa := state.players[a]
		if not pa.on_feet():
			continue
		for b in range(a + 1, count):
			var pb := state.players[b]
			var diff := pb.pos - pa.pos
			var dist_sq := diff.length_squared()
			if dist_sq >= min_dist * min_dist or not pb.on_feet():
				continue
			var dist := sqrt(dist_sq)
			var normal := diff / dist if dist > 0.001 else Vector2.DOWN
			var push := normal * (min_dist - dist) * 0.5
			pa.pos -= push
			pb.pos += push
	var limit := config.pitch.half_extents_with_runoff()
	for p in state.players:
		p.pos = p.pos.clamp(-limit, limit)
