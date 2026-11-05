class_name Layers
extends RefCounted
## Physics layer bitmasks shared by every script.
##
## Each platform has three collision bodies:
##   SOLID  - its real 3D box, used while the game is in 3D.
##   FLAT_Z - the box stretched endlessly along Z, used in 2D when the camera looks along Z.
##   FLAT_X - the box stretched endlessly along X, used in 2D when the camera looks along X.
## Stretching along the depth axis is what makes "if it lines up on screen, you can stand on it" work.

const SOLID: int = 1
const FLAT_Z: int = 2
const FLAT_X: int = 4
const PLAYER: int = 8
## Click targets for things the level editor can select that have no collision (spawn, goal, signs).
const EDITOR_PICK: int = 16
## Wrapped copies of the level, used while the player is flattened onto a round wall
## (see WrapSpace).
const WRAP: int = 32
## Spikes (see Spikes): never solid, only checked for "is the player touching one?".
## Like platforms they have a real 3D copy and one stretched along each depth axis for 2D.
const HAZARD: int = 64
const HAZARD_FLAT_Z: int = 128
const HAZARD_FLAT_X: int = 256


static func flat_mask(axis: int) -> int:
	return FLAT_X if axis == Vector3.AXIS_X else FLAT_Z


static func hazard_flat_mask(axis: int) -> int:
	return HAZARD_FLAT_X if axis == Vector3.AXIS_X else HAZARD_FLAT_Z
