extends RefCounted
class_name WebRules
## The match rules of the web game (src/game.html), ported line for line:
## how both teams stand for a moment (shape, compose), whether the child's
## place is good (judge) and which moment comes next in the live match.
## Field coordinates: x 0..100, y 0 (their goal) .. 140 (our goal).
## Pure logic: every random draw goes through the given RandomNumberGenerator.

## Web texts used when no decoy explains a wrong place.
const SEEK_SPACE := {"fr": "Cherche plus d’espace, loin du ballon.", "nl": "Zoek meer ruimte, ver van de bal."}
const COME_BACK := {"fr": "Reviens. Place-toi entre le ballon et notre but.", "nl": "Kom terug. Sta tussen de bal en ons doel."}
const ALSO_GOOD_OPEN := {"fr": "Aussi bon ! Ici aussi tu es libre et tu peux recevoir le ballon.", "nl": "Ook goed! Ook hier ben je vrij en kan je de bal krijgen."}
const ALSO_GOOD_CLOSE := {"fr": "Aussi bon ! Ici aussi tu aides à protéger notre but.", "nl": "Ook goed! Ook hier help je ons doel beschermen."}
const BUTTON_OPEN := {"fr": "On a le ballon. Donc OUVRIR !", "nl": "Wij hebben de bal. Dus OPEN!"}
const BUTTON_CLOSE := {"fr": "Ils ont le ballon. Donc FERMER !", "nl": "Zij hebben de bal. Dus DICHT!"}

## A web tuning value (data/situations.json "tuning").
static func tune(key: String, fallback: float = 0.0) -> float:
	return float(ScenarioData.web_tuning().get(key, fallback))

## [good radius, close radius] of a format (field units).
static func radius(team_size: int) -> Vector2:
	var size_key := str(team_size if team_size in [5, 8, 11] else 5)
	return Vector2(tune("good_radius_" + size_key, 15.0), tune("close_radius_" + size_key, 25.0))

static func _v(value: Variant, fallback := Vector2(50.0, 70.0)) -> Vector2:
	if value is Vector2:
		return value
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float(value[0]), float(value[1]))
	return fallback

static func _mirror(point: Vector2, flip: bool) -> Vector2:
	return Vector2(100.0 - point.x, point.y) if flip else point

static func _wob(rng: RandomNumberGenerator, amount: float) -> float:
	return rng.randf_range(-amount, amount)

## Where a team stands: with the ball it stretches, without it it shrinks
## towards its goal. `attack_up`: the team attacks towards y = 0 (us).
static func shape(slots: Array, attack_up: bool, possess: bool, ball: Vector2) -> Array[Vector2]:
	var inv := func(y: float) -> float: return y if attack_up else 140.0 - y
	var b: float = inv.call(ball.y)
	var result: Array[Vector2] = []
	for slot: Dictionary in slots:
		var sx := float(slot.get("x", 50.0))
		var sy := float(slot.get("y", 70.0))
		if String(slot.get("role", "")) == "GK":
			var keeper_y := clampf(112.0 + (b - 70.0) * 0.2, 100.0, 131.0) if possess else clampf(128.0 + (b - 70.0) * 0.08, 122.0, 134.0)
			result.append(Vector2(50.0 + (ball.x - 50.0) * 0.12, inv.call(keeper_y)))
			continue
		var x: float
		var y: float
		if possess:
			x = 50.0 + (sx - 50.0) * 1.2 + (ball.x - 50.0) * 0.14
			y = sy + (b - 70.0) * 0.5 - 7.0
		else:
			x = 50.0 + (sx - 50.0) * 0.72 + (ball.x - 50.0) * 0.32
			y = 85.0 + (sy - 85.0) * 0.68 + (b - 70.0) * 0.42
		result.append(Vector2(clampf(x, 6.0, 94.0), inv.call(clampf(y, 12.0, 128.0))))
	return result

## Other good spots of a raw moment (web ALTS), unflipped.
static func _alternatives(sit: Dictionary) -> Array:
	if sit.has("alternatives"):
		return sit["alternatives"]
	return ScenarioData.alternatives_for(sit)

## The whole picture of one moment for the child at `position_id`
## (web compose): ball, ideal spot, other good spots, decoys, every
## player's place and who carries the ball. `flip` mirrors the moment
## left/right (web: right-sided players see it mirrored; -1 = decide here).
static func compose(sit: Dictionary, team_size: int, position_id: String, rng: RandomNumberGenerator, flip_wanted: int = -1) -> Dictionary:
	var slots: Array = ScenarioData.positions_for(team_size)
	var slot: Dictionary = ScenarioData.position_for(team_size, position_id)
	var me_idx := 0
	for index in range(slots.size()):
		if String(slots[index].get("id", "")) == String(slot.get("id", "")):
			me_idx = index
	var slot_x := float(slot.get("x", 50.0))
	var flip := flip_wanted == 1 if flip_wanted >= 0 else (slot_x > 50.0 or (is_equal_approx(slot_x, 50.0) and rng.randf() < 0.5))
	var sit_ball := _v(sit.get("ball"))
	var keeper_ball := sit_ball.y > 126.0 or sit_ball.y < 14.0
	var gk_role := String(slot.get("role", "")) == "GK"
	var dx := _wob(rng, 2.0 if gk_role else (0.0 if keeper_ball else 6.0))
	var dy := 0.0 if gk_role or keeper_ball else _wob(rng, 5.0)
	var nudge := func(p: Vector2) -> Vector2: return Vector2(clampf(p.x + dx, 5.0, 95.0), clampf(p.y + dy, 6.0, 137.0))
	var ball0: Vector2 = _mirror(sit_ball, flip) if keeper_ball else nudge.call(_mirror(sit_ball, flip))
	var ideal_src := _v(sit.get("target_11")) if team_size == 11 and sit.has("target_11") else _v(sit.get("target"))
	var ideal: Vector2 = nudge.call(_mirror(ideal_src, flip))
	var mirror_alt := is_equal_approx(slot_x, 50.0) and absf(sit_ball.x - 50.0) <= 8.0 and not sit.has("forced_opponents") and not sit.has("mates") and absf(ideal_src.x - 50.0) >= 6.0
	var alt_spots: Array[Dictionary] = []
	if mirror_alt:
		alt_spots.append({"p": nudge.call(_mirror(Vector2(100.0 - ideal_src.x, ideal_src.y), flip)), "mirror": true})
	for raw: Variant in _alternatives(sit):
		alt_spots.append({"p": nudge.call(_mirror(_v(raw), flip)), "mirror": false})
	var block_tip: Dictionary = ScenarioData._ported_data().get("block_tip", {})
	var decoys: Array[Dictionary] = []
	var raw_decoys: Array = sit.get("decoys", [])
	var decoy_tips: Array = sit.get("decoy_tips", [])
	for index in range(raw_decoys.size()):
		var tip: Dictionary = decoy_tips[index] if index < decoy_tips.size() and decoy_tips[index] is Dictionary else {}
		decoys.append({"p": nudge.call(_mirror(_v(raw_decoys[index]), flip)), "tip": tip, "block": not tip.is_empty() and String(tip.get("fr", "")) == String(block_tip.get("fr", "-"))})
	var forced: Array[Vector2] = []
	for raw: Variant in sit.get("forced_opponents", []):
		forced.append(nudge.call(_mirror(_v(raw), flip)))
	for decoy: Dictionary in decoys:
		if decoy["block"]:
			forced.append(decoy["p"])
	var is_open := String(sit.get("state", "open")) == "open"
	var us: Array[Vector2] = shape(slots, true, is_open, ball0)
	var them: Array[Vector2] = shape(slots, false, not is_open, ball0)
	for index in range(1, us.size()):
		us[index] = Vector2(clampf(us[index].x + _wob(rng, 4.0), 6.0, 94.0), clampf(us[index].y + _wob(rng, 4.0), 8.0, 132.0))
	for index in range(1, them.size()):
		them[index] = Vector2(clampf(them[index].x + _wob(rng, 4.0), 6.0, 94.0), clampf(them[index].y + _wob(rng, 4.0), 8.0, 132.0))
	# The carrier stands on the ball. Keepers carry only when the ball is at their goal.
	var nearest := func(list: Array[Vector2], skip: Callable) -> int:
		var best := -1
		var best_distance := INF
		for i in range(list.size()):
			if skip.call(i):
				continue
			var d := list[i].distance_to(ball0)
			if d < best_distance:
				best_distance = d
				best = i
		return best
	var carrier: int
	if is_open:
		carrier = 0 if ball0.y > 126.0 and me_idx != 0 else nearest.call(us, func(i: int) -> bool: return i == me_idx or i == 0)
		if carrier < 0:
			carrier = 1 if me_idx == 0 else 0
		us[carrier] = ball0
	else:
		carrier = 0 if ball0.y < 14.0 else nearest.call(them, func(i: int) -> bool: return i == 0)
		them[carrier] = ball0
	# Forced opponents: the free player to mark, or the one in the way.
	var fixed_them := {}
	if not is_open:
		fixed_them[carrier] = true
	for point in forced:
		var best := -1
		var best_distance := INF
		for i in range(them.size()):
			if i == 0 or fixed_them.has(i):
				continue
			var d := them[i].distance_to(point)
			if d < best_distance:
				best_distance = d
				best = i
		if best >= 0:
			them[best] = point
			fixed_them[best] = true
	var fixed_mates := {}
	for raw: Variant in sit.get("mates", []):
		var mate_point: Vector2 = nudge.call(_mirror(_v(raw), flip))
		var best := -1
		var best_distance := INF
		for i in range(us.size()):
			if i == 0 or i == me_idx or (is_open and i == carrier) or fixed_mates.has(i):
				continue
			var d := us[i].distance_to(mate_point)
			if d < best_distance:
				best_distance = d
				best = i
		if best >= 0:
			us[best] = mate_point
			fixed_mates[best] = true
	# A team mate presses the ball unless this moment is yours to press.
	var presser := -1
	if not is_open and not bool(sit.get("press", false)):
		var i: int = nearest.call(us, func(j: int) -> bool: return j == me_idx or j == 0 or fixed_mates.has(j))
		if i >= 0 and us[i].distance_to(ball0) < 42.0:
			presser = i
			var spot := Vector2(ball0.x + (50.0 - ball0.x) * 0.06, clampf(ball0.y + 9.0, 10.0, 128.0))
			if spot.distance_to(ideal) < 14.0:
				spot.x = clampf(ideal.x + (14.0 if spot.x >= ideal.x else -14.0), 6.0, 94.0)
			us[i] = spot
	# Keep everyone clear: of the ideal spot, of the pass lanes, and of each other.
	var fixed_us := {0: true, me_idx: true}
	for i: int in fixed_mates:
		fixed_us[i] = true
	if is_open:
		fixed_us[carrier] = true
	if presser >= 0:
		fixed_us[presser] = true
	var everyone: Array[Vector2] = []
	everyone.append_array(us)
	everyone.append_array(them)
	var fixed: Array[bool] = []
	var skip: Array[bool] = []
	for i in range(everyone.size()):
		var team_index := i if i < us.size() else i - us.size()
		fixed.append(fixed_us.has(team_index) if i < us.size() else (team_index == 0 or fixed_them.has(team_index)))
		skip.append(i == me_idx)
	var lanes: Array[Vector2] = []
	if is_open:
		lanes.append(ideal)
		for alt: Dictionary in alt_spots:
			lanes.append(alt["p"])
	var min_gap := 9.0 if team_size == 11 else 11.0
	# The web game runs 10 rounds; a few more let the pass lanes really clear
	# when players crowd (same pushes, it only converges further).
	for iteration in range(16):
		for i in range(everyone.size()):
			if skip[i] or fixed[i]:
				continue
			var o := everyone[i]
			var d0 := o.distance_to(ideal)
			if d0 < 15.0:
				var v0 := d0 if d0 > 0.0 else 1.0
				o += (o - ideal) / v0 * (15.0 - d0)
			for alt: Dictionary in alt_spots:
				var q: Vector2 = alt["p"]
				var da := o.distance_to(q)
				if da < 11.0:
					var va := da if da > 0.0 else 1.0
					o += (o - q) / va * (11.0 - da)
			if not lanes.is_empty() and i >= us.size():
				for lane_end in lanes:
					var axis := lane_end - ball0
					var length_squared := axis.length_squared() if axis.length_squared() > 0.0 else 1.0
					var u := clampf((o - ball0).dot(axis) / length_squared, 0.05, 0.95)
					var on_lane := ball0 + axis * u
					var d := o.distance_to(on_lane)
					if d < 8.0:
						var normal := (o - on_lane) / d if d > 0.0 else Vector2(-axis.y, axis.x) / sqrt(length_squared)
						o += normal * (8.0 - d)
			for j in range(everyone.size()):
				if i == j or skip[j]:
					continue
				var away := o - everyone[j]
				var dd := away.length()
				if dd < min_gap and dd > 0.0:
					o += away / dd * (min_gap - dd) * 0.5
			everyone[i] = Vector2(clampf(o.x, 5.0, 95.0), clampf(o.y, 10.0, 130.0))
	us = everyone.slice(0, us.size())
	them = everyone.slice(us.size())
	# Your own start: your usual spot, never already on the answer.
	var start := Vector2(slot_x, float(slot.get("y", 70.0)))
	var min_start := 11.0 if gk_role else 22.0
	var d_start := start.distance_to(ideal)
	if d_start < min_start:
		var direction := (start - ideal) / d_start if d_start > 0.0 else Vector2(0.0, 1.0)
		start = Vector2(clampf(ideal.x + direction.x * min_start, 6.0, 94.0), clampf(ideal.y + direction.y * min_start, 10.0, 136.0))
	us[me_idx] = start
	# An extra spot only counts if it really works in this picture.
	var alts: Array[Dictionary] = []
	var taken: Array[Dictionary] = []
	var same_tip: Dictionary = ScenarioData._ported_data().get("same_tip", {})
	for alt: Dictionary in alt_spots:
		var q: Vector2 = alt["p"]
		var mate := false
		for i in range(us.size()):
			if i != me_idx and not (is_open and i == carrier) and us[i].distance_to(q) < 9.0:
				mate = true
		var blocked := false
		if is_open:
			for i in range(1, them.size()):
				var axis := q - ball0
				var length_squared := axis.length_squared() if axis.length_squared() > 0.0 else 1.0
				var u := clampf((them[i] - ball0).dot(axis) / length_squared, 0.08, 1.0)
				if them[i].distance_to(ball0 + axis * u) < 6.0:
					blocked = true
		if mate:
			taken.append({"p": q, "tip": same_tip})
		elif blocked:
			taken.append({"p": q, "tip": block_tip})
		else:
			alts.append(alt)
	return {
		"sit": sit, "id": String(sit.get("id", "")), "state": "open" if is_open else "close", "is_open": is_open,
		"ball": ball0, "ideal": ideal, "alts": alts, "taken": taken, "decoys": decoys, "tip": sit.get("tip", {}),
		"us": us, "them": them, "carrier": carrier, "me_idx": me_idx, "presser": presser,
		"press": bool(sit.get("press", false)), "role": String(slot.get("role", "")), "flip": flip,
		"team_size": team_size,
	}

## Is the child's answer good (web judge)? `answer`: {"kind": "tap", "point":
## Vector2} | {"kind": "ring", "good": bool, "point", "tip"} | {"kind": "btn",
## "state": "open"/"close"} | {"kind": "late"}. Returns {"res": good / close /
## wrong / late, "spot": Vector2 or null, "best": the good spot measured
## against, "tip": {fr, nl}}.
static func judge(c: Dictionary, answer: Dictionary) -> Dictionary:
	var r := radius(int(c.get("team_size", 5)))
	var good := r.x
	var close := r.y
	if String(c.get("role", "")) == "GK":
		good *= 0.72
		close *= 0.72
	var ideal: Vector2 = c["ideal"]
	var kind := String(answer.get("kind", "late"))
	if kind == "late":
		return {"res": "late", "spot": null, "best": ideal, "tip": c["tip"]}
	if kind == "btn":
		if String(answer.get("state", "")) == String(c["state"]):
			return {"res": "good", "spot": ideal, "best": ideal, "tip": c["tip"]}
		var first_decoy: Vector2 = (c["decoys"] as Array)[0]["p"] if not (c["decoys"] as Array).is_empty() else ideal
		return {"res": "wrong", "spot": first_decoy, "best": ideal, "tip": BUTTON_OPEN if c["is_open"] else BUTTON_CLOSE}
	if kind == "ring":
		if bool(answer.get("good", false)):
			return {"res": "good", "spot": ideal, "best": ideal, "tip": c["tip"]}
		return {"res": "wrong", "spot": answer.get("point", ideal), "best": ideal, "tip": answer.get("tip", c["tip"])}
	var p: Vector2 = answer.get("point", ideal)
	# Measure against every good answer and keep the nearest.
	var best := ideal
	var best_alt: Dictionary = {}
	var d := p.distance_to(ideal)
	for alt: Dictionary in c["alts"]:
		var v := p.distance_to(alt["p"])
		if v < d:
			d = v
			best = alt["p"]
			best_alt = alt
	var other := not best_alt.is_empty() and not bool(best_alt.get("mirror", false))
	if d <= good:
		var tip: Dictionary = c["tip"]
		if other:
			tip = ALSO_GOOD_OPEN if c["is_open"] else ALSO_GOOD_CLOSE
		return {"res": "good", "spot": p, "best": best, "tip": tip}
	if d <= close:
		return {"res": "close", "spot": p, "best": best, "tip": c["tip"]}
	var near: Dictionary = {}
	var nearest := 18.0
	for item: Dictionary in c["taken"] + c["decoys"]:
		var v := p.distance_to(item["p"])
		if v < nearest and not (item["tip"] as Dictionary).is_empty():
			nearest = v
			near = item["tip"]
	if near.is_empty():
		near = SEEK_SPACE if c["is_open"] else COME_BACK
	return {"res": "wrong", "spot": p, "best": best, "tip": near}

## The next live moment (web pickLive): a moment of the child's role and
## this possession whose ball is near `target`, mirrored to the best side,
## rarely the same twice. `used` counts how often each id came up.
static func pick_live(pool: Array[Dictionary], slot: Dictionary, state: String, target: Vector2, used: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var slot_x := float(slot.get("x", 50.0))
	var flips: Array[bool] = []
	if slot_x >= 50.0:
		flips.append(true)
	if slot_x <= 50.0:
		flips.append(false)
	var best: Dictionary = {}
	var best_score := INF
	for sit: Dictionary in pool:
		if String(sit.get("state", "")) != state:
			continue
		var ball := _v(sit.get("ball"))
		for flip: bool in flips:
			var bx := 100.0 - ball.x if flip else ball.x
			var score := Vector2(bx - target.x, (ball.y - target.y) * 0.8).length() + rng.randf() * 10.0 + float(used.get(String(sit.get("id", "")), 0)) * 34.0
			if score < best_score:
				best_score = score
				best = {"sit": sit, "flip": flip}
	if not best.is_empty():
		var id := String(best["sit"].get("id", ""))
		used[id] = int(used.get(id, 0)) + 1
	return best
