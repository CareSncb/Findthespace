extends RefCounted
class_name TechniqueSelector
## Chooses which special technique a player performs for an action.
##
## Rules, in order:
## 1. Only techniques of the requested kind(s), allowed for the player's role
##    and unlocked by the profile's stars are candidates.
## 2. The player's signature technique wins when it is a candidate.
## 3. Otherwise the most powerful candidate wins; ties go to the first one in
##    techniques.json, so the choice is deterministic.

## Every technique the player may use right now, in catalog order.
static func available(catalog: GameCatalog, role: String, stars: int, kinds: Array[String] = []) -> Array[TechniqueData]:
	var result: Array[TechniqueData] = []
	for item: TechniqueData in catalog.techniques:
		if not kinds.is_empty() and not kinds.has(item.kind):
			continue
		if item.allows_role(role) and item.is_unlocked(stars):
			result.append(item)
	return result

## The technique to play for `kinds` (e.g. ["shot", "curve_shot"]), or null
## when none fits.
static func pick(catalog: GameCatalog, player: PlayerData, role: String, stars: int, kinds: Array[String]) -> TechniqueData:
	var candidates := available(catalog, role, stars, kinds)
	if candidates.is_empty():
		return null
	for item: TechniqueData in candidates:
		if player != null and item.id == player.signature:
			return item
	var best: TechniqueData = candidates[0]
	for item: TechniqueData in candidates:
		if item.power > best.power:
			best = item
	return best

## The technique that unlocks next for this role, or null when all are unlocked.
## Used by the progress screens to show the next goal.
static func next_unlock(catalog: GameCatalog, role: String, stars: int) -> TechniqueData:
	var next: TechniqueData = null
	for item: TechniqueData in catalog.techniques:
		if item.allows_role(role) and not item.is_unlocked(stars):
			if next == null or item.unlock_stars < next.unlock_stars:
				next = item
	return next
