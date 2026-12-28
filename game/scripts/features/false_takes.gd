extends RefCounted
# False takes & auto strike (skeleton): pure static helpers over plain values
# the caller owns; JSON-safe values only, no autoloads, no scene access.
# The caller passes the rng (RandomNumberGenerator) and the bite style dict.
# Local placeholder constants (not sourced from data/tuning.json yet);
# Topher tunes them or later sources them from that file.


const FALSE_TAKE_DEFAULT_CHANCE := 0.35   # placeholder; Topher tunes
const AUTO_STRIKE_MIN_DELAY_S := 0.8      # placeholder; Topher tunes
const AUTO_STRIKE_MAX_DELAY_S := 2.5      # placeholder; Topher tunes


## True when the fish false-takes this bite: a chance roll against the style's
## false_take_chance (falling back to the default constant when absent).
static func roll_false_take(style: Dictionary, rng: RandomNumberGenerator) -> bool:
	var chance := float(style.get("false_take_chance", FALSE_TAKE_DEFAULT_CHANCE))
	if chance <= 0.0:
		return false
	return rng.randf() < chance


## Seconds until the auto strike fires, or -1.0 when the angler is not assisted
## (no strike). A random delay within the tuned min/max range when assisted.
static func auto_strike_delay(assist_on: bool, rng: RandomNumberGenerator) -> float:
	if not assist_on:
		return -1.0
	return rng.randf_range(AUTO_STRIKE_MIN_DELAY_S, AUTO_STRIKE_MAX_DELAY_S)
