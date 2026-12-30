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
- **Attack shape (M3):** one support runner close behind the carrier, everyone else in a line either side with depth. The
  line stands deeper when the carrier is still. Passes skip the support runner unless nobody is wider.
- **Defence shape (M3):** a flat line 5 m from the ball that slides across and holds its ground, plus one cover defender
  15 m back. Defenders who are beaten chase back.
- **AI tackles (M3):** only at a carrier running straight at them, with less reach than a person, and aimed at where the
  carrier is, so a late change of direction beats them. Only a person's tackle can force a knock-on.
- **Loose balls (M3):** the nearest player on each team goes for it. If that is the one you run, it is up to you.
- **Auto-switching (M3):** only when your player is on the ground, clearly beaten, or the ball is passed well away. Never
  just after a manual switch, and never to a defender the carrier is about to reach.
- **Passing (M2):** with the ball, LB passes left and RB right on screen. Tap for the nearest teammate, hold to skip one.
  A pass pressed while the ball is in the air is thrown on the catch. Control follows the ball.
- **Forward passes (M2):** judged against the passer's own movement, as in the real law, and only if the ball also goes
  forward over the ground.
- **Tackles (M2):** a lunge on the action button. Both players go down for a second, the ball comes loose on the
  carrier's side, and both people are switched to their nearest standing player.
- **Knock-ons (M2):** being tackled within 0.4 seconds of a catch. No random drops.
- **Tries (M2):** press action in goal to ground the ball.
- **Placeholder restarts (M2):** after a forward pass, knock-on, ball into touch or over the dead ball line, the other team
  gets the ball at that spot, at least 5 m in from the lines. After a try, the team that conceded gets it at halfway.
  Kicks, scrums and lineouts replace these in M5 to M7.
- **Lag and tackles (M2):** the host judges a laggy tackler by what they saw, up to 0.4 seconds back and 3 m extra.
- **No Godot physics:** correcting a prediction means replaying several ticks in one frame, so movement is our own code.
- **No MultiplayerSynchronizer:** prediction needs the tick, input acknowledgement and full state in one packet.
- **AI opponent:** for playing alone. It stands in for a person and presses the same buttons through the same rules, with
  delayed reactions and aiming error. Tuning is in `game/config/bot.tres`. Teammate AI is separate and shared by both teams.

## Open questions
- The host has no lag, which matters for the timing contests in rucks (M4) and set pieces (M7).
