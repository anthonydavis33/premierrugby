class_name PhaseRules
extends RefCounted
## Base class: one subclass per match phase.


func enter(_sim: MatchSim) -> void:
	pass


## only_team is -1 on the host. A predicting client passes its own team.
func step(_sim: MatchSim, _inputs: Array[InputFrame], _only_team: int) -> void:
	pass
