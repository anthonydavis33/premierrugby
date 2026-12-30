# Design

## The game
- Arcade pace with real rugby rules. Fun beats simulation when they conflict.
- 2D top-down pixel art. Play runs north/south: the pitch scrolls vertically, with try lines at the top and bottom.
- Sevens first. 15s comes after version 1.
- Online 1v1: each person runs a whole team and switches between players. AI controls the rest.
- Gamepad first, with working keyboard bindings.
- Version 1 is one fun online match, kickoff to full time.

## Technical rules
- Godot 4 with typed GDScript.
- Host authoritative. Clients send inputs only; the host decides movement, ball, tackles, rules, score and clock.
- ENet direct IP now, Steam after version 1, behind `ConnectionBackend`.
- Remote players are interpolated. The local player is predicted and corrected.
- Team size, formation, pitch, match length and tuning are Resources in `game/config`.
- `game/src/sim` has no nodes, scenes or networking, so it runs headless.
- One match state machine: kickoff, open play, ruck, scrum, lineout, penalty, conversion, half time, full time.

## Milestones
1. Two players, one pitch
2. Ball in hand
3. AI teammates
4. Rucks
5. Kicking
6. Offside and penalties
7. Set pieces
8. Full match
9. Feel and art

## Decisions
- **Pitch and view (M1):** 100 x 50 m pitch, about 71 x 40 m visible, so the full width is always on screen.
- **North/south (M1):** changed from the original east/west plan after the first M1 build. In the sim, y is the length
  of the pitch. Red attacks up, Blue attacks down, and both people see the same view.
- **Switching (M1):** the switch button picks the teammate in the held direction, or nobody if none is there. With no
  direction it picks the one nearest the ball, or nearest the current player until M2 adds a ball.
- **Idle teammates:** they stand still in M1. In M2 they hold a simple line behind the carrier. Real AI is M3.
- **No Godot physics:** correcting a prediction means replaying several ticks in one frame, so movement is our own code.
- **No MultiplayerSynchronizer:** prediction needs the tick, input acknowledgement and full state in one packet.

## Open questions
- The host has no lag, which matters for the timing contests in rucks (M4) and set pieces (M7).
