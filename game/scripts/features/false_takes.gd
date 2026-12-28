extends RefCounted
# False takes & auto strike: pure static helpers over plain values the caller
# owns; JSON-safe values only, no autoloads, no scene access. The caller passes
# the rng (RandomNumberGenerator) and the bite style dict.
# Tuned numbers live in data/tuning.json (false_take_chance, auto_strike_delay_
# min_s / max_s) and are read here once, cached; the constants below are
# fallbacks with the same values for when a key is missing.

const FALSE_TAKE_DEFAULT_CHANCE := 0.35   # fallback; data/tuning.json tunes
const AUTO_STRIKE_MIN_DELAY_S := 0.8      # fallback; data/tuning.json tunes
const AUTO_STRIKE_MAX_DELAY_S := 2.5      # fallback; data/tuning.json tunes

static var _tuning: Dictionary = {}


static func _load_tuning() -> Dictionary:
	if _tuning.is_empty():
		var d := DataLoader.load_tuning()
		_tuning = d if typeof(d) == TYPE_DICTIONARY else {}
	return _tuning


## True when the fish false-takes this bite: a chance roll against the style's
## false_take_chance (falling back to the tuned default when absent).
static func roll_false_take(style: Dictionary, rng: RandomNumberGenerator) -> bool:
	var tun := _load_tuning()
	var fallback := float(tun.get("false_take_chance", FALSE_TAKE_DEFAULT_CHANCE))
	var chance := float(style.get("false_take_chance", fallback))
	if chance <= 0.0:
		return false
	return rng.randf() < chance


## Seconds until the auto strike fires, or -1.0 when the angler is not assisted
## (no strike). A random delay within the tuned min/max range when assisted.
static func auto_strike_delay(assist_on: bool, rng: RandomNumberGenerator) -> float:
	if not assist_on:
		return -1.0
	var tun := _load_tuning()
	var lo := float(tun.get("auto_strike_delay_min_s", AUTO_STRIKE_MIN_DELAY_S))
	var hi := float(tun.get("auto_strike_delay_max_s", AUTO_STRIKE_MAX_DELAY_S))
	return rng.randf_range(lo, hi)
