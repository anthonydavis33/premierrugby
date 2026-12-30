class_name MatchSim
extends RefCounted
## The whole game simulation. No nodes, scenes or networking, so tests can run it headless.

const TICK_RATE: int = 60
const DT: float = 1.0 / TICK_RATE

var config: MatchConfig
var state: MatchState
## Only phases listed here can be entered. Each milestone adds more.
var _rules: Dictionary[MatchPhase.Id, PhaseRules] = {}


func _init(match_config: MatchConfig) -> void:
	config = match_config
	state = MatchState.new(config.team_size)
	_rules[MatchPhase.Id.OPEN_PLAY] = OpenPlayRules.new()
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
	_rules[state.phase].step(self, inputs, -1)
	_finish_tick(inputs, -1)


## Client prediction: advances only one team. The other team stays where the last snapshot put it.
func step_predicted(team: int, input: InputFrame) -> void:
	var inputs: Array[InputFrame] = [input, input]
	_rules[state.phase].step(self, inputs, team)
	_finish_tick(inputs, team)


func _finish_tick(inputs: Array[InputFrame], only_team: int) -> void:
	for team in MatchState.TEAMS:
		if only_team == -1 or only_team == team:
			state.prev_buttons[team] = inputs[team].buttons
	state.tick += 1


func pressed(team: int, input: InputFrame, button: int) -> bool:
	return input.held(button) and (state.prev_buttons[team] & button) == 0


func step_team_movement(team: int, input: InputFrame) -> void:
	if pressed(team, input, InputFrame.SWITCH):
		var focus := state.players[state.controlled[team]].pos
		state.controlled[team] = PlayerSwitcher.pick(state, team, input.move(), focus, config.movement)
	var first := state.first_of(team)
	for i in range(first, first + state.team_size):
		var mine := i == state.controlled[team]
		PlayerMotor.step(state.players[i], input.move() if mine else Vector2.ZERO,
				mine and input.held(InputFrame.SPRINT), config.movement, DT)


## Pushes overlapping players apart and keeps everyone on the grass.
func resolve_bodies() -> void:
	var min_dist := config.movement.body_radius * 2.0
	var count := state.players.size()
	for a in count:
		var pa := state.players[a]
		for b in range(a + 1, count):
			var pb := state.players[b]
			var diff := pb.pos - pa.pos
			var dist_sq := diff.length_squared()
			if dist_sq >= min_dist * min_dist:
				continue
			var dist := sqrt(dist_sq)
			var normal := diff / dist if dist > 0.001 else Vector2.DOWN
			var push := normal * (min_dist - dist) * 0.5
			pa.pos -= push
			pb.pos += push
	var limit := config.pitch.half_extents_with_runoff()
	for p in state.players:
		p.pos = p.pos.clamp(-limit, limit)
