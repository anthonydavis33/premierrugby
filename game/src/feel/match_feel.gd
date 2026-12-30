class_name MatchFeel
extends Node
## Turns events into sound, shake, rumble, particles and hit stops. All the numbers for how the game
## feels are here. Nothing here can change the match.

var _events := MatchEvents.new()
var _config: MatchConfig
var _views: Array[PlayerView] = []
var _effects: EffectsView
var _camera: MatchCamera
var _crowd: CrowdView
var _sound := Soundboard.new()
var _excited: float = 0.0


func setup(config: MatchConfig, views: Array[PlayerView], effects: EffectsView, camera: MatchCamera, crowd: CrowdView) -> void:
	_config = config
	_views = views
	_effects = effects
	_camera = camera
	_crowd = crowd
	add_child(_sound)
	_sound.start_crowd()


## f is the frame as shown on screen.
func update(f: ViewFrame, delta: float) -> void:
	for e in _events.update(f, _config, delta):
		_react(e, f)
	_effects.show_state(f, delta)
	# The crowd gets louder as the ball nears a try line.
	_excited = maxf(0.0, _excited - delta * 0.3)
	var near := clampf(absf(f.ball_pos.y) / (_config.pitch.length * 0.5), 0.0, 1.0)
	_sound.set_crowd(0.22 + 0.25 * near * near + _excited * 0.5)


func _react(e: MatchEvents.Event, f: ViewFrame) -> void:
	var t := MatchEvents.Type
	match e.type:
		t.PASS:
			_sound.play("pass", 0.5)
			if e.who >= 0:
				var to := f.ball_pos - f.positions[e.who]
				var right := Vector2.from_angle(f.facings[e.who]).cross(to) > 0.0
				_views[e.who].play_once(PlayerPoses.Anim.PASS_RIGHT if right else PlayerPoses.Anim.PASS_LEFT, 0.22)
			if e.mine:
				Rumble.play(0.25, 0.0, 0.06)
		t.CATCH:
			_sound.play("catch", 0.55)
			_views[e.who].play_once(PlayerPoses.Anim.CATCH, 0.08)
			if e.mine:
				Rumble.play(0.3, 0.1, 0.07)
		t.KICK:
			_sound.play("kick", 0.9)
			_effects.puff(e.at, 7, EffectsView.GRASS)
			if e.who >= 0:
				_views[e.who].play_once(PlayerPoses.Anim.KICK, 0.3)
			if e.mine:
				Rumble.play(0.3, 0.5, 0.1)
		t.BOUNCE:
			_sound.play("bounce", 0.5)
			_effects.puff(e.at, 4, EffectsView.GRASS, 25.0)
		t.DIVE:
			_sound.play("dive", 0.35)
			if e.mine:
				Rumble.play(0.2, 0.0, 0.05)
		t.TACKLE:
			_tackle(e, f)
		t.WHISTLE:
			_sound.play("whistle", 0.5)
		t.LONG_WHISTLE:
			_sound.play("whistle_long", 0.55)
		t.TIME_UP:
			_sound.play("horn", 0.55)
			_excited = 0.6
		t.TRY:
			_sound.play("whistle", 0.4)
			_sound.play("cheer", 0.9)
			_crowd.cheer(3.5)
			_excited = 1.0
			_effects.puff(e.at, 16, EffectsView.GRASS, 70.0)
			_effects.confetti(e.at, ViewScale.TEAM_COLORS[e.team])
			_camera.shake(0.55)
			Rumble.play(0.5, 0.8 if e.mine else 0.3, 0.45)
		t.GOAL:
			_sound.play("cheer", 0.6)
			_crowd.cheer(1.8)
			_excited = 0.7
		t.MISS:
			_sound.play("groan", 0.6)
		t.PRESS_GOOD:
			_sound.play("good", 0.5)
			Rumble.play(0.5, 0.35, 0.09)
		t.PRESS_BAD:
			_sound.play("bad", 0.35)
		t.SCRUM_HIT:
			_sound.play("big_hit", 0.6)
			_effects.puff(e.at, 14)
			_camera.shake(0.3)
			Rumble.play(0.3, 0.7, 0.15)
		t.WON:
			if e.strong:
				_sound.play("cheer", 0.35, 1.15)
				_crowd.cheer(1.0)
			_sound.play("won" if e.mine else "lost", 0.35)


func _tackle(e: MatchEvents.Event, f: ViewFrame) -> void:
	var stop := 0.12 if e.strong else 0.06
	_views[e.who].freeze(stop, 1.4 if e.strong else 0.7)
	var middle := e.at
	if e.other >= 0:
		_views[e.other].freeze(stop)
		middle = (e.at + f.positions[e.other]) * 0.5
	_sound.play("big_hit" if e.strong else "tackle", 1.0 if e.strong else 0.75)
	_effects.puff(middle, 18 if e.strong else 9)
	if e.strong:
		_effects.impact(middle, 26.0)
		_crowd.cheer(0.7)
		_excited = maxf(_excited, 0.5)
	# Yours shakes more than one across the pitch.
	_camera.shake((0.6 if e.strong else 0.32) * (1.0 if e.mine else 0.5))
	if e.mine:
		Rumble.play(0.6 if e.strong else 0.35, 1.0 if e.strong else 0.55, 0.22 if e.strong else 0.13)
