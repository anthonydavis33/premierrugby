class_name ViewScale
extends RefCounted
## The sim works in metres, the screen in pixels. This is the only conversion.

const PX_PER_M: float = 16.0
## Metres of pitch visible from top to bottom of the screen.
const VIEW_HEIGHT_M: float = 40.0

const TEAM_COLORS: Array[Color] = [Color("d94f3d"), Color("3d7dd9")]
const TEAM_NAMES: Array[String] = ["Red", "Blue"]
