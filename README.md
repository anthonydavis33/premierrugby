# Premier Rugby

2D top-down arcade rugby sevens, online 1v1. Built with **Godot 4.7.2 stable** (standard build, GDScript).

Status: milestone 2, ball in hand. The plan and design decisions are in [docs/design.md](docs/design.md).

## Run it

The scripts look for Godot in the `GODOT` environment variable, then `PATH`, then `Documents\Godot_v4.7*`.

Two windows on one machine, with 100 ms of fake latency:

```powershell
powershell -ExecutionPolicy Bypass -File tools\run_two.ps1 -Rtt 100 -Loss 2
```

Input goes to the focused window. To play both sides at once with two gamepads, add `-HostPad 0 -ClientPad 1`.

In the editor, open `game/project.godot` and press F5. Debug > Customize Run Instances can start two copies.

Between two machines on a network, one person hosts and the other enters the host's address. The host must allow Godot
through the Windows firewall (UDP port 7777).

Launch options go after `--`: `--host`, `--join=ADDRESS`, `--port=N`, `--rtt=MS`, `--loss=PERCENT`, `--pad=N` or `--pad=none`.

## Controls

| | Gamepad | Keyboard |
|---|---|---|
| Move | Left stick | WASD or arrows |
| Sprint | RT / R2 | Shift |
| Pass left / right (hold for long) | LB / RB | Q / E |
| Switch player (without the ball) | LB | Q |
| Tackle, or ground the ball in goal | A | Space |
| Leave match | Back / Select | Esc |

Debug: F1 overlay, F2 fake latency (host), F3 fake loss (host), F4 prediction on/off (client).

## Test

```powershell
powershell -ExecutionPolicy Bypass -File tools\test.ps1
```
