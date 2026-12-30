class_name PlayerSwitcher
extends RefCounted
## Chooses who a person controls next.


## With a direction held: the best teammate that way, or no change if nobody is there.
## With no direction: the teammate nearest to focus, which is the ball.
static func pick(state: MatchState, team: int, direction: Vector2, focus: Vector2, cfg: MovementConfig) -> int:
	var current := state.controlled[team]
	var origin := state.players[current].pos
	var directional := direction.length_squared() > 0.09
	var aim := direction.normalized()
	var best := current
	var best_score := INF
	var first := state.first_of(team)
	for i in range(first, first + state.team_size):
		if i == current or not state.players[i].on_feet():
			continue
		var score: float
		if directional:
			var to := state.players[i].pos - origin
			var alignment := aim.dot(to.normalized())
			if alignment < cfg.switch_cone_cos:
				continue
			score = to.length() / alignment
		else:
			# Offside players are no help. Hold a direction to pick one anyway.
			score = state.players[i].pos.distance_to(focus) + (100.0 if state.players[i].offside else 0.0)
		if score < best_score:
			best_score = score
			best = i
	return best
