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
- **Rucks (M4):** every tackle in the field of play starts one, except when it forces a knock-on. In goal the ball just
  comes loose. Each side's nearest player goes in automatically and RB sends more, up to four. Players in the ruck are
  missing from the line until the ball is out, plus 0.75 seconds.
- **Ruck contest (M4):** a bar moves with numbers, presses, and a small edge for the attack. A press on a beat is worth
  about nine others, but only after leaving the button alone for a quarter of a second, so mashing cannot hit beats by
  luck. It ends when the bar reaches an end, after 2.3 seconds, or when one side has been alone there for 0.7 seconds.
  Tuned so AI matches see about one steal in five.
- **Ball from a ruck (M4):** the winner controls the player at the base. A pass button passes, the stick picks up and runs,
  and after 2.3 seconds they pick it up anyway. The first third of a second ignores presses, because they were meant for
  the contest.
- **Fair timing with lag (M4):** beats are fixed ticks counted from the start of the ruck, and a press is judged on the
  tick it was made for, since a client's inputs arrive before the host simulates that tick. The first beat comes late
  enough for a laggy player to see the ruck form. Set pieces in M7 can work the same way.
- **Defence at a ruck (M4):** the AI line drops back to 7 m to give the attack room.
- **Kicking (M5):** one button per kick. Hold for distance, steer with the stick, let go to kick. Only the kicker sees the
  marker. Holding slows the runner to about half speed, and a pass button cancels the kick.
- **Drop goals from hand (M5):** they aim at the posts but sway 8 degrees either side, so letting go at the right moment
  matters. 3 points.
- **Catching a kick (M5):** judged by where the ball is coming down, so standing on the landing spot is right. Before this,
  a kicker running onto their own chip always got there first. A short follow-through also slows the kicker. A ball
  skidding fast along the ground can only be stopped by someone almost in its path.
- **Bounces (M5):** up to 20 degrees either way and varied height. They look random but come from the tick of the kick, so
  both machines work out the same bounce.
- **Conversions (M5):** in line with the try, 18 m back in front of the posts and further out wide. Whoever scored kicks. One
  press stops the aim line and one stops the power bar, judged on the tick they were pressed, like ruck beats.
- **Kickoffs (M5):** start the match and follow every score, taken by the team that scored. Short of 10 m or straight out
  gives the other team the ball at halfway.
- **Touch and dead balls (M5):** a kick straight out from outside your own 22 goes back to where it was kicked. A ball made
  dead in goal restarts 5 m out, with the defenders' ball if the other team put it there and the attackers' ball if not.
- **Kick chase (M5):** the kicking team comes up as a line, one player goes for the ball, and the other team gives control to
  whoever is best placed to field it. The cover defender drops back when someone shapes to kick.
- **Offside (M6):** being offside is allowed and shows a warning. It is only a penalty if you tackle, play the ball or stay
  pressed up against the carrier. AI players stay out of it until onside, so only the controlled player is penalised.
- **Offside at a ruck (M6):** the line is just behind each side's last bound player. It ends when the ball is passed or
  kicked, or carried 5 m.
- **Offside from a kick (M6):** teammates ahead of the kicker, until the kicker or an onside teammate runs past them, or the
  catcher passes, kicks or runs 5 m.
- **Big hits (M6):** tap to tackle as before, keep holding for a big hit with more reach. Landed early it knocks the ball
  loose. It is high if it lands at the very end, or if the carrier has turned more than 35 degrees since it began. The
  host judges the turn from what a laggy tackler saw. A miss costs more than a missed tackle.
- **Holding on (M6):** defenders are at the ruck and nobody from the ball carrier's side is. This used to be a steal.
- **Penalties (M6):** opponents go back 10 m, never past their try line. Eight seconds to pick a tap, a kick to touch (keep
  the ball where it goes out) or a kick at goal from up to 38 m, which works like a conversion. A miss gives the
  defenders the ball on their 22. No advantage, cards or penalty tries in version 1.
- **Scrums (M7):** for knock-ons, forward passes, and the attackers' ball after the defenders make it dead in goal. One press
  on the hit and one on the push, each worth 0 to 1 for timing. The put-in gets a 0.2 head start. The push comes at a
  varying moment, taken from the tick, so both machines agree on it.
- **Lineouts (M7):** both sides secretly pick front, middle or back until the throw, then time one jump. Guessing right makes
  it even, guessing wrong costs 0.25. The host's pick is left out of snapshots until the throw.
- **Set piece edge (M7):** about 75% to the put-in or throw when both people press within 7 ticks. More accurate people
  keep more of their own ball, less accurate people keep less.
- **Who takes part (M7):** numbers 1 to 3 are the forwards, 2 throws, and 4 plays it from the base. Everyone else is held 5 m
  back at a scrum and 10 m at a lineout until it is won, and the losing side until it is out.
- **Clock (M8):** starts with the kickoff of each half and never stops, so a match takes about 15 minutes. The host picks the
  length and runs the clock.
- **Time up (M8):** play goes on until the ball is dead. A try still gets its conversion, a penalty can still be taken, a
  penalty kicked to touch still gets its lineout, and a bad kickoff does not end the half. A scrum or lineout given before
  time ran out is played. There is no kickoff if time would run out before it.
- **Half time (M8):** 15 seconds, or until both people press. The other team kicks off the second half.
- **Swapping ends (M8):** only the picture turns around. In the sim Red always attacks up. `ViewFrame.on_screen` turns the
  frame, and the drivers turn the stick and pass buttons to match.
- **Full time (M8):** level scores are a draw. A rematch starts when both press, and the other team kicks off first.
- **Lost connection (M8):** play freezes for up to 30 seconds while the client keeps trying, then carries on from the same
  moment after two seconds to get ready. A secret from the host lets only the same person back in. Leaving on purpose
  ends the match at once and nobody is given the win. A match cannot survive the host's game closing.
- **AI after time (M8):** if it is ahead with the ball, it kicks it out.
- **Art size (M9):** 960x540 base, 32x32 player frames about 20 pixels wide, same 40 m view as before. Sprites sit on the art
  pixel grid of their own node, while movement and text use the full window, so slow movement does not jitter.
- **Window sizes (M9):** exact at 1080p and 4K. Elsewhere the shader blends only the edges between art pixels.
- **Tilted camera (M9):** only for drawing. Things on the ground are squashed to half height and things off the ground
  move up the screen. The sim is still flat.
- **Sprites from a rig (M9):** a script poses a figure made of balls and renders each frame, so a new pose costs a few lines.
- **Hit stop (M9):** only the players in the tackle pause, only on screen, and they slide back into place. The match never
  pauses, so it is the same for both people and does not affect prediction.
- **Events (M9):** effects, sound and rumble come from comparing drawn frames, not from the sim, so the host and the client
  work the same way and nothing extra is sent.
- **Sound with two windows (M9):** only the window in use makes sound.
- **Tips (M9):** each situation is explained the first two times it comes up. The line of buttons is always there.
- **Officials (after M9):** a referee and two touch judges, drawn by each screen from the match state. They are not in the sim,
  so they never block a player or the ball, nothing extra is sent, and their positions can differ slightly between screens.
- **Snapshot size:** 326 bytes since M8, still one small packet.
- **Passing (M2):** with the ball, LB passes left and RB right on screen. Tap for the nearest teammate, hold to skip one.
  A pass pressed while the ball is in the air is thrown on the catch. Control follows the ball.
- **Forward passes (M2):** judged against the passer's own movement, as in the real law, and only if the ball also goes
  forward over the ground.
- **Tackles (M2):** a lunge on the action button. Both players go down for a second, the ball comes loose on the
  carrier's side (since M4, in a ruck), and both people are switched to their nearest standing player.
- **Knock-ons (M2):** being tackled within 0.4 seconds of a catch. No random drops.
- **Tries (M2):** press action in goal to ground the ball.
- **Restarts still with ball in hand:** a bad kickoff, a missed penalty goal, and the defenders' ball after it is made dead in
  goal. Kickoffs (M5), scrums and lineouts (M7) replaced the rest.
- **Lag and tackles (M2):** the host judges a laggy tackler by what they saw, up to 0.4 seconds back and 3 m extra.
- **No Godot physics:** correcting a prediction means replaying several ticks in one frame, so movement is our own code.
- **No MultiplayerSynchronizer:** prediction needs the tick, input acknowledgement and full state in one packet.
- **AI opponent:** for playing alone. It stands in for a person and presses the same buttons through the same rules, with
  delayed reactions and aiming error. Tuning is in `game/config/bot.tres`. Teammate AI is separate and shared by both teams.

## Open questions
