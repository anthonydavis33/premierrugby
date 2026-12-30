class_name OpenPlayRules
extends PhaseRules


func step(sim: MatchSim, inputs: Array[InputFrame], only_team: int) -> void:
	for team in MatchState.TEAMS:
		if only_team == -1 or only_team == team:
			sim.step_team_movement(team, inputs[team])
	sim.resolve_bodies()
