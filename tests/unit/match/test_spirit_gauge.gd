extends "res://tests/unit/unit_test.gd"
## SpiritGauge formula: gains, fast bonus, streak bonus and cap, loss, clamping.

const RULES: Dictionary = {
	"max": 100, "gain_correct": 20, "gain_fast_bonus": 10, "fast_threshold_ms": 1500,
	"streak_bonus_per_step": 5, "streak_bonus_cap": 15, "loss_error": 10
}

func test_slow_correct_decision_gains_base() -> void:
	var gauge := SpiritGauge.new(RULES)
	assert_eq(gauge.register_decision(true, 2500), 20, "slow correct gain")

func test_fast_correct_decision_gets_bonus() -> void:
	var gauge := SpiritGauge.new(RULES)
	assert_eq(gauge.register_decision(true, 1500), 30, "fast threshold is inclusive")

func test_unmeasured_reaction_gets_no_fast_bonus() -> void:
	var gauge := SpiritGauge.new(RULES)
	assert_eq(gauge.register_decision(true, -1), 20, "no reaction time, no bonus")

func test_streak_bonus_grows_then_caps() -> void:
	var gauge := SpiritGauge.new({"max": 1000, "gain_correct": 20, "streak_bonus_per_step": 5, "streak_bonus_cap": 15})
	var gains: Array[int] = []
	for index in range(5):
		gains.append(gauge.register_decision(true))
	assert_eq(gains, [20, 25, 30, 35, 35] as Array[int], "streak bonus 0,5,10,15 then capped")

func test_error_costs_spirit_and_resets_streak() -> void:
	var gauge := SpiritGauge.new(RULES)
	gauge.register_decision(true)
	gauge.register_decision(true)
	assert_eq(gauge.value, 45, "two slow correct decisions")
	assert_eq(gauge.register_decision(false), -10, "error loss")
	assert_eq(gauge.streak, 0, "streak reset")
	assert_eq(gauge.register_decision(true), 20, "no streak bonus after an error")

func test_value_is_clamped() -> void:
	var gauge := SpiritGauge.new(RULES)
	assert_eq(gauge.register_decision(false), 0, "cannot go below zero")
	for index in range(10):
		gauge.register_decision(true, 100)
	assert_eq(gauge.value, 100, "cannot exceed max")

func test_filled_signal_once_and_consume() -> void:
	var gauge := SpiritGauge.new(RULES)
	var state := {"filled": 0}
	gauge.filled.connect(func() -> void: state.filled += 1)
	assert_false(gauge.consume(), "cannot consume an empty gauge")
	for index in range(6):
		gauge.register_decision(true, 100)
	assert_eq(state.filled, 1, "filled emitted once")
	assert_true(gauge.is_full(), "gauge is full")
	assert_true(gauge.consume(), "consume a full gauge")
	assert_eq(gauge.value, 0, "empty after consume")
	assert_near(gauge.ratio(), 0.0, 0.0001, "ratio after consume")
