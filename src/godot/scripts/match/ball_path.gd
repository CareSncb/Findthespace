extends RefCounted
class_name BallPath
## Ball and body contacts without a physics engine. The match moves players
## and the ball along scripted paths, so contacts are solved geometrically:
## a pass lifts over any body standing on its line (a lob, never through a
## player), and points (players) keep a minimum gap from each other.
## Distances are in the units of the points given (world or field units).

## Peak height of a pass from `origin` to `destination` that clears every
## body in `bodies` (feet positions). A body counts when it stands within
## `clearance` of the line, away from both ends (the passer and the receiver
## touch the ball). Returns at least `base_height`, at most `max_height`.
static func peak_height(origin: Vector3, destination: Vector3, bodies: Array[Vector3], base_height: float, clearance: float, body_height: float, max_height: float) -> float:
	var flat_origin := Vector2(origin.x, origin.z)
	var flat_line := Vector2(destination.x, destination.z) - flat_origin
	var length_squared := flat_line.length_squared()
	var peak := base_height
	if length_squared < 0.0001:
		return peak
	for body in bodies:
		var flat_body := Vector2(body.x, body.z)
		var along := clampf((flat_body - flat_origin).dot(flat_line) / length_squared, 0.0, 1.0)
		if along < 0.12 or along > 0.88:
			continue
		if flat_body.distance_to(flat_origin + flat_line * along) > clearance:
			continue
		# The arc is sin(along·π)·peak: high enough at this point to pass over the head.
		peak = maxf(peak, body_height / maxf(sin(along * PI), 0.2))
	return minf(peak, max_height)

## Move `points` apart until no two are closer than `gap`. Indices listed in
## `fixed` never move (the child's player, players a situation places on
## purpose); a pair of fixed points is left as it is. Deterministic.
static func separate(points: Array[Vector2], fixed: Array[int], gap: float, passes: int = 6) -> Array[Vector2]:
	var result: Array[Vector2] = points.duplicate()
	for pass_index in range(passes):
		var moved := false
		for a in range(result.size()):
			for b in range(a + 1, result.size()):
				var a_fixed := fixed.has(a)
				var b_fixed := fixed.has(b)
				if a_fixed and b_fixed:
					continue
				var offset := result[b] - result[a]
				var distance := offset.length()
				if distance >= gap:
					continue
				# Same spot: push along a fixed, index-based direction.
				var direction := offset / distance if distance > 0.0001 else Vector2.RIGHT.rotated(float(a * 7 + b) * 0.9)
				var push := gap - distance
				if a_fixed:
					result[b] += direction * push
				elif b_fixed:
					result[a] -= direction * push
				else:
					result[a] -= direction * push * 0.5
					result[b] += direction * push * 0.5
				moved = true
		if not moved:
			break
	return result

## `point` pushed out of every body in `bodies` closer than `gap` (the
## child's player slides around others instead of walking through them).
static func push_out(point: Vector2, bodies: Array[Vector2], gap: float) -> Vector2:
	var result := point
	for body in bodies:
		var offset := result - body
		var distance := offset.length()
		if distance < gap:
			result = body + (offset / distance if distance > 0.0001 else Vector2.DOWN) * gap
	return result
