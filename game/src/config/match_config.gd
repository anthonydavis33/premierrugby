class_name MatchConfig
extends Resource
## Everything that defines a game mode. Sevens is one of these files; 15s will be another.

@export var display_name: String = ""
@export var team_size: int = 7
@export var half_minutes: float = 7.0
@export var pitch: PitchConfig
@export var movement: MovementConfig
@export var formation: FormationConfig
@export var play: PlayConfig
@export var ai: AiConfig
@export var ruck: RuckConfig
@export var kick: KickConfig
@export var penalty: PenaltyConfig
@export var set_piece: SetPieceConfig


func validate() -> String:
	if pitch == null or movement == null or formation == null or play == null or ai == null or ruck == null or kick == null or penalty == null or set_piece == null:
		return "match config is missing a sub-resource"
	if formation.spots.size() != team_size or formation.roles.size() != team_size:
		return "formation has %d spots and %d roles for a team of %d" % [
			formation.spots.size(), formation.roles.size(), team_size]
	return ""


## Both machines must simulate with the same numbers, so the handshake compares this. Match length is
## left out: the host chooses it, and the client gets it with everything else the host sends.
func fingerprint() -> int:
	return _describe(self).hash()


static func _describe(res: Resource) -> String:
	var out := ""
	for prop: Dictionary in res.get_property_list():
		if not (int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		if prop["name"] == "half_minutes":
			continue
		var value: Variant = res.get(prop["name"])
		out += "%s=%s;" % [prop["name"], _describe(value) if value is Resource else var_to_str(value)]
	return out
