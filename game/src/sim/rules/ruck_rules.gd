class_name RuckRules
extends PhaseRules
## After a tackle: both sides send players in and push. The winner plays the ball from the base.
##
## Fair with lag: beats are fixed ticks, and a client's press is judged on the tick it was made for,
## because inputs reach the host before it simulates that tick.


static func begin(sim: MatchSim, team: int, where: Vector2, carrier: int = -1) -> void:
	var s := sim.state
	var limit := Vector2(sim.config.pitch.width * 0.5 - 2.0, sim.config.pitch.length * 0.5 - 1.0)
	s.ruck.begin(team, where.clamp(-limit, limit))
	s.ruck.carrier = carrier if carrier != -1 else s.controlled[team]
	BallRules.drop(sim, s.ruck.mark, Vector2.ZERO)
	for t in MatchState.TEAMS:
		s.pass_side[t] = 0
		_keep_staffed(sim, t)
	OffsideRules.clear(sim)
	sim.enter_phase(MatchPhase.Id.RUCK)


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	var s := sim.state
	var ruck := s.ruck
	ruck.ticks += 1
	for team in MatchState.TEAMS:
		if only_team != -1 and only_team != team:
			continue
		_keep_staffed(sim, team)
		_buttons(sim, team, inputs[team])
		_move_controlled(sim, team, inputs[team])
		TeamAi.move(sim, team)
	sim.resolve_bodies()
	OffsideRules.at_ruck(sim, only_team)
	if s.stoppage.active():
		return
	if ruck.contested():
		_contest(sim)
		return
	var spot := base_spot(sim, ruck.winner, sim.config.ruck.ball_depth)
	s.ball.pos = s.ball.pos.move_toward(spot, 8.0 * MatchSim.DT)
	if only_team == -1 or only_team == ruck.winner:
		play_from_base(sim, ruck.winner, ruck.ticks - ruck.won_at, sim.config.ruck.release_ticks, inputs[ruck.winner])


## Makes sure a team has its automatic first player in, and that its person has someone standing.
static func _keep_staffed(sim: MatchSim, team: int) -> void:
	var s := sim.state
	var ruck := s.ruck
	if ruck.contested() and committed(s, team) == 0:
		commit(sim, team)
	if not s.players[s.controlled[team]].on_feet():
		var next := s.nearest(team, base_spot(sim, team, sim.config.ruck.base_depth))
		if next != -1:
			s.controlled[team] = next


## Sends in the nearest free teammate, never the one being controlled.
static func commit(sim: MatchSim, team: int) -> bool:
	var s := sim.state
	var count := committed(s, team)
	if count >= mini(sim.config.ruck.max_committed, sim.config.ruck.slots.size()):
		return false
	var best := -1
	for i: int in s.members(team):
		if i != s.controlled[team] and s.players[i].is_free() and (best == -1 \
				or s.players[i].pos.distance_squared_to(s.ruck.mark) < s.players[best].pos.distance_squared_to(s.ruck.mark)):
			best = i
	if best == -1:
		return false
	# In a ruck, action_ticks is which slot they have, counting from 1.
	s.players[best].start_action(PlayerState.Action.RUCK, count + 1)
	return true


static func committed(s: MatchState, team: int) -> int:
	var count := 0
	for i: int in s.members(team):
		if s.players[i].action == PlayerState.Action.RUCK:
			count += 1
	return count


## Committed players who have arrived. Only these push.
static func bound(sim: MatchSim, team: int) -> int:
	var count := 0
	for i: int in sim.state.members(team):
		var p := sim.state.players[i]
		if p.action == PlayerState.Action.RUCK \
				and p.pos.distance_to(slot_spot(sim, i)) <= sim.config.ruck.bind_distance:
			count += 1
	return count


static func slot_spot(sim: MatchSim, index: int) -> Vector2:
	var s := sim.state
	var slots := sim.config.ruck.slots
	var slot := slots[clampi(s.players[index].action_ticks - 1, 0, slots.size() - 1)]
	return s.ruck.mark + Vector2(slot.x, 0.0) - MatchSim.attack_dir(s.team_of(index)) * slot.y


static func base_spot(sim: MatchSim, team: int, depth: float) -> Vector2:
	return sim.state.ruck.mark - MatchSim.attack_dir(team) * depth


static func on_beat(tick: int, cfg: RuckConfig) -> bool:
	var beat := maxi(0, roundi(float(tick - cfg.first_beat) / cfg.beat_interval))
	return absi(tick - cfg.first_beat - beat * cfg.beat_interval) <= cfg.beat_window


static func _buttons(sim: MatchSim, team: int, input: InputFrame) -> void:
	var s := sim.state
	var ruck := s.ruck
	if team != (ruck.team if ruck.contested() else ruck.winner) and sim.pressed(team, input, InputFrame.LEFT):
		sim.switch_lock[team] = sim.config.ai.switch_lock_ticks
		s.controlled[team] = PlayerSwitcher.pick(s, team, input.move(), s.ball.pos, sim.config.movement)
	if not ruck.contested():
		return
	if sim.pressed(team, input, InputFrame.RIGHT):
		commit(sim, team)
	if sim.pressed(team, input, InputFrame.ACTION):
		_push(sim, team)


static func _push(sim: MatchSim, team: int) -> void:
	var ruck := sim.state.ruck
	var cfg := sim.config.ruck
	var gap := ruck.ticks - ruck.last_press[team]
	# Nobody there yet means nothing to push with.
	var pushing := bound(sim, team) > 0
	var good := pushing and on_beat(ruck.ticks, cfg) and gap >= cfg.beat_rest
	ruck.last_press[team] = ruck.ticks
	ruck.last_good[team] = 1 if good else 0
	if not pushing:
		return
	var push := cfg.beat_push if good else (cfg.mash_push if gap >= cfg.mash_gap else 0.0)
	ruck.balance += push if team == ruck.team else -push


func _move_controlled(sim: MatchSim, team: int, input: InputFrame) -> void:
	var s := sim.state
	var p := s.players[s.controlled[team]]
	if not p.is_free():
		if p.action != PlayerState.Action.RUCK:
			PlayerMotor.step_action(p, sim.config.movement, sim.config.play, sim.config.penalty, MatchSim.DT)
	elif team == (s.ruck.team if s.ruck.contested() else s.ruck.winner):
		AttackLine.arrive(p, base_spot(sim, team, sim.config.ruck.base_depth), sim.config.movement)
		p.facing = MatchSim.attack_dir(team).angle()
	else:
		PlayerMotor.step(p, input.move(), input.held(InputFrame.SPRINT), sim.config.movement, MatchSim.DT)


static func _contest(sim: MatchSim) -> void:
	var ruck := sim.state.ruck
	var cfg := sim.config.ruck
	var ours := bound(sim, ruck.team)
	var theirs := bound(sim, 1 - ruck.team)
	if ours + theirs > 0:
		ruck.balance += ((ours - theirs) * cfg.push_per_player + cfg.attack_edge) * MatchSim.DT
	ruck.balance = clampf(ruck.balance, -1.0, 1.0)
	ruck.alone = ruck.alone + 1 if (ours == 0) != (theirs == 0) else 0
	if not sim.authority:
		return
	if ours == 0 and theirs > 0 and (ruck.alone >= cfg.alone_ticks or ruck.balance <= -1.0):
		# Isolated: nobody came to help before the defenders got to the ball.
		RefereeRules.penalise(sim, Stoppage.Call.HOLDING_ON, ruck.carrier, ruck.mark)
	elif ruck.alone >= cfg.alone_ticks:
		_win(sim, ruck.team)
	elif absf(ruck.balance) >= 1.0 or ruck.ticks >= cfg.max_ticks:
		_win(sim, ruck.team if ruck.balance >= 0.0 else 1 - ruck.team)


static func _win(sim: MatchSim, team: int) -> void:
	var s := sim.state
	s.ruck.winner = team
	s.ruck.won_at = s.ruck.ticks
	s.ball.last_team = team
	if team != s.ruck.team:
		var next := s.nearest(team, base_spot(sim, team, sim.config.ruck.base_depth))
		if next != -1:
			s.controlled[team] = next


## Shared with scrums and lineouts. A pass button passes, the stick picks it up and runs, and waiting too
## long picks it up anyway. waited is how long ago the ball was won.
static func play_from_base(sim: MatchSim, team: int, waited: int, release_ticks: int, input: InputFrame) -> void:
	var s := sim.state
	var base := s.players[s.controlled[team]]
	var cfg := sim.config.ruck
	var in_reach := base.is_free() and base.pos.distance_to(s.ball.pos) <= cfg.base_reach
	if waited < release_ticks or (not in_reach and waited < cfg.give_up_ticks):
		return
	var side := 0
	if sim.pressed(team, input, InputFrame.LEFT):
		side = MatchSim.pass_side(s, InputFrame.LEFT)
	elif sim.pressed(team, input, InputFrame.RIGHT):
		side = MatchSim.pass_side(s, InputFrame.RIGHT)
	if side == 0 and input.move().length() < 0.5 and waited < cfg.auto_pickup_ticks:
		return
	if s.phase == MatchPhase.Id.RUCK:
		OffsideRules.ball_out(sim, team)
	for p in s.players:
		if p.action == PlayerState.Action.RUCK or p.action == PlayerState.Action.SET:
			p.start_action(PlayerState.Action.RECOVER, cfg.unbind_ticks)
	base.start_action(PlayerState.Action.NONE, 0)
	BallRules.give(sim, s.controlled[team], false)
	s.offside.holder = s.ball.holder
	sim.enter_phase(MatchPhase.Id.OPEN_PLAY)
	if side != 0:
		OpenPlayRules.start_pass(s, team, side)
