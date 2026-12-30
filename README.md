# Premier Rugby

2D top-down arcade rugby sevens, online 1v1. Built with **Godot 4.7.2 stable** (standard build, GDScript).

Status: version 1 is complete (milestones 1 to 9). The plan and design decisions are in [docs/design.md](docs/design.md).

## Run it

The scripts look for Godot in the `GODOT` environment variable, then `PATH`, then `Documents\Godot_v4.7*`.

On your own against the AI, choose "Play against the AI" in the menu, or:

```powershell
powershell -ExecutionPolicy Bypass -File tools\play_ai.ps1
```

To feel the laggy side on your own, let the AI run the host window and play the client (Blue):

```powershell
powershell -ExecutionPolicy Bypass -File tools\run_two.ps1 -Rtt 100 -Loss 2 -AiHost
```

The AI's reactions, tackling error and passing are tuned in `game/config/bot.tres`. Teammates on
both sides are tuned in `game/config/ai.tres`, rucks in `game/config/ruck.tres`, kicks in `game/config/kick.tres`,
offside, big hits and penalties in `game/config/penalty.tres`, and scrums and lineouts in `game/config/set_piece.tres`.
The length of half time is in `game/config/play.tres`.

Two windows on one machine, with 100 ms of fake latency:

```powershell
powershell -ExecutionPolicy Bypass -File tools\run_two.ps1 -Rtt 100 -Loss 2
```

Input goes to the focused window. To play both sides at once with two gamepads, add `-HostPad 0 -ClientPad 1`.

Add `-Half 1` to either script for one-minute halves. Otherwise the match length is chosen in the menu, by the host.

In the editor, open `game/project.godot` and press F5. Debug > Customize Run Instances can start two copies.

Between two machines, one person hosts and the other enters the host's address. See [docs/hosting.md](docs/hosting.md) for the
firewall and port forwarding.

Launch options go after `--`: `--solo`, `--bot` (the AI plays for the host), `--host`, `--join=ADDRESS`, `--port=N`, `--rtt=MS`, `--loss=PERCENT`, `--pad=N` or `--pad=none`, `--half=MINUTES`.

## Controls

| | Gamepad | Keyboard |
|---|---|---|
| Move | Left stick | WASD or arrows |
| Sprint | RT / R2 | Shift |
| Pass left / right (hold for long) | LB / RB | Q / E |
| Switch player (without the ball) | LB | Q |
| Tackle, or ground the ball in goal | A | Space |
| Big hit (keep holding tackle; can knock the ball loose, but can be high) | A | Space |
| Punt / grubber / drop goal (hold for distance, stick aims) | X / B / Y | J / K / L |
| Kickoff (hold for distance, stick aims) | X | J |
| Conversion: stop the aim line, then the power bar | A | Space |
| Penalty: tap and go / kick to touch (hold and aim) / kick at goal | A / X / Y | Space / J / L |
| In a ruck: push, best on the beat | A | Space |
| In a ruck: send in another player | RB | E |
| Scrum: press as the ring closes, for the hit and then the push | A | Space |
| Lineout: choose front, middle or back, then jump as the ring closes | Left stick, A | WASD, Space |
| Ruck, scrum or lineout won: pass left / right, or move to pick up and run | LB / RB | Q / E |
| Half time and full time: carry on, or rematch (both must press) | A | Space |
| Leave match (press twice during play) | Back / Select | Esc |

The game shows prompts for whichever you used last. Sound, shake, rumble and first-match tips are set in the menu.

Debug: F1 overlay (off unless you use `--rtt`), F2 fake latency (host), F3 fake loss (host), F4 prediction on/off (client).

## Art and sound

Everything in `game/art` and `game/audio` is made by scripts, and the game only reads the PNG and WAV files. Repaint or replace
any of them by hand, keeping the names and sizes. To make them all again, overwriting your changes:

```powershell
powershell -ExecutionPolicy Bypass -File tools\make_art.ps1
```

- Art is drawn for a 960x540 screen, 13.5 pixels to a metre. Players are 32x32 frames.
- In `player.png`, magenta, cyan and yellow are swapped for shirt, skin and hair by `src/art/team_sprite.gdshader`.
- Poses are in `src/art/player_poses.gd`. Each pose is drawn in all eight directions.
- How hits, shake, rumble and sound respond is all in `src/feel/match_feel.gd`.

## Test

```powershell
powershell -ExecutionPolicy Bypass -File tools\test.ps1
```
