extends RefCounted
class_name SpiritGauge
## The "Esprit" gauge: good placement decisions fill it, and a full gauge turns
## the next football action into a special technique.
##
## Formula for a correct decision (values from tuning.json "spirit"):
##   gain = gain_correct
##        + gain_fast_bonus             when reaction_ms <= fast_threshold_ms
##        + min(streak_before * streak_bonus_per_step, streak_bonus_cap)
## A wrong decision removes loss_error and resets the streak. The value is
## clamped to [0, max].

## Emitted when the gauge reaches its maximum.
signal filled
## Emitted after any change, with the new value.
signal changed(value: int)

var value: int = 0
## Consecutive correct decisions since the last error.
var streak: int = 0
var _rules: Dictionary = {}

## `rules` is the "spirit" section of tuning.json.
func _init(rules: Dictionary = {}) -> void:
	_rules = rules

## Maximum value of the gauge.
func maximum() -> int:
	return int(_rules.get("max", 100))

## Value between 0.0 and 1.0, for the HUD bar.
func ratio() -> float:
	return float(value) / float(maxi(maximum(), 1))

## True when the next action can become a special technique.
func is_full() -> bool:
	return value >= maximum()

## Record one decision. `reaction_ms` below 0 means "not measured".
## Returns the signed change applied to the gauge.
func register_decision(correct: bool, reaction_ms: int = -1) -> int:
	var before := value
	var was_full := is_full()
	if correct:
		var gain := int(_rules.get("gain_correct", 20))
		if reaction_ms >= 0 and reaction_ms <= int(_rules.get("fast_threshold_ms", 1500)):
			gain += int(_rules.get("gain_fast_bonus", 0))
		gain += mini(streak * int(_rules.get("streak_bonus_per_step", 0)), int(_rules.get("streak_bonus_cap", 0)))
		streak += 1
		value = clampi(value + gain, 0, maximum())
	else:
		streak = 0
		value = clampi(value - int(_rules.get("loss_error", 0)), 0, maximum())
	if value != before:
		changed.emit(value)
	if not was_full and is_full():
		filled.emit()
	return value - before

## Spend a full gauge on a technique. Returns false (and changes nothing) when
## the gauge is not full.
func consume() -> bool:
	if not is_full():
		return false
	value = 0
	changed.emit(value)
	return true

## Back to empty, for a new match.
func reset() -> void:
	value = 0
	streak = 0
	changed.emit(value)
