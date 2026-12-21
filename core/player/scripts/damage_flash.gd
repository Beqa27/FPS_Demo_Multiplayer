extends RefCounted

## Shared damage-to-flash mapping. The adversary hit flash, the remote-player
## hit flash and the local damage vignette all use these thresholds so a hit
## looks the same no matter who is showing it.

const LIGHT_HIT := 10.0
const HEAVY_HIT := 50.0

const LIGHT_RED := 0.35
const MEDIUM_RED := 0.7
const HEAVY_RED := 1.0

const LIGHT_EMISSION := 0.25
const MEDIUM_EMISSION := 0.75
const HEAVY_EMISSION := 1.6


## Tints `material` red and returns how strong the tint is (0..1).
static func apply_to_material(material: StandardMaterial3D, dmg: float, flash_color: Color) -> float:
	var values := _values(dmg)
	material.albedo_color = Color.WHITE.lerp(flash_color, values.x)
	material.emission = flash_color
	material.emission_energy_multiplier = values.y
	return values.x


## Vignette strength for a hit, using the same damage thresholds.
static func vignette_strength(dmg: float) -> float:
	return _values(dmg).x


static func _values(dmg: float) -> Vector2:
	if dmg < LIGHT_HIT:
		# Light hit: subtle red tint.
		return Vector2(LIGHT_RED, LIGHT_EMISSION)
	if dmg <= HEAVY_HIT:
		# Medium hit: noticeable red flash.
		return Vector2(MEDIUM_RED, MEDIUM_EMISSION)
	# Heavy hit: full bright red flash.
	return Vector2(HEAVY_RED, HEAVY_EMISSION)
