class_name ViewScale
extends RefCounted
## The sim works in metres, the screen in pixels. This is the only conversion.

const PX_PER_M: float = 16.0
## Metres of pitch visible from top to bottom of the screen.
const VIEW_HEIGHT_M: float = 40.0
## Art is drawn at 13.5 pixels a metre, so 960x540 of them fill the screen. Scale art nodes by this.
const ART_PX_PER_M: float = 13.5
const ART: float = PX_PER_M / ART_PX_PER_M
## Art pixels up the screen for each metre off the ground.
const UP_ART_PX: float = ART_PX_PER_M * SpriteRig.TILT_UP

const TEAM_COLORS: Array[Color] = [Color("d9432f"), Color("2f6fd6")]
const TEAM_NAMES: Array[String] = ["Red", "Blue"]
