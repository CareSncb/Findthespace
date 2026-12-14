extends Resource
class_name TechniqueData
## One special technique: what triggers it, who may use it, and how it is staged.
## Loaded from `res://src/godot/data/techniques.json` by GameCatalog.

## Action families a technique can replace. The match decides the family from
## the situation (a shot on goal, a pass to a teammate, a recovered ball...).
const KINDS: Array[String] = ["shot", "curve_shot", "header", "pass", "dribble", "interception", "block", "save"]
## Facial expressions the character rigs know how to show.
const EXPRESSIONS: Array[String] = ["neutral", "focused", "fierce", "shout", "joy", "sad"]

var id: String = ""
var kind: String = ""
## Identifier of the matching skill mini-game in the legacy web game, or "".
var legacy_skill: String = ""
## Clip of the footballer animation library played by the character.
var animation: String = ""
var names: Dictionary = {}
var shouts: Dictionary = {}
## Tactical roles (GK, CB, FB, CM, W, ST) allowed to use the technique.
var roles: Array[String] = []
## Total stars the profile must have earned before the technique unlocks.
var unlock_stars: int = 0
## Spectacle level from 1 to 5; higher wins when several techniques fit.
var power: int = 1
var expression: String = "focused"
## Engine time scale during the cinematic (1.0 = no slow motion).
var slowmo: float = 1.0
## Camera shots in order: each {"shot": String, "duration": float}.
var camera: Array[Dictionary] = []
## Effects to start, each {"id": String, "at": float seconds from the start}.
var vfx: Array[Dictionary] = []
## Sound identity: {"cue": String, "pitch": float}.
var sfx: Dictionary = {}

## Build a technique from one JSON entry. Missing fields keep their defaults;
## GameCatalog.validate() reports anything unusable.
static func from_dict(data: Dictionary) -> TechniqueData:
	var technique := TechniqueData.new()
	technique.id = String(data.get("id", ""))
	technique.kind = String(data.get("kind", ""))
	technique.legacy_skill = String(data.get("legacy_skill", ""))
	technique.animation = String(data.get("animation", ""))
	technique.names = data.get("name", {})
	technique.shouts = data.get("shout", {})
	for role: Variant in data.get("roles", []):
		technique.roles.append(String(role))
	technique.unlock_stars = int(data.get("unlock_stars", 0))
	technique.power = int(data.get("power", 1))
	technique.expression = String(data.get("expression", "focused"))
	technique.slowmo = float(data.get("slowmo", 1.0))
	for shot: Variant in data.get("camera", []):
		if shot is Dictionary:
			technique.camera.append(shot)
	for effect: Variant in data.get("vfx", []):
		if effect is Dictionary:
			technique.vfx.append(effect)
	technique.sfx = data.get("sfx", {})
	return technique

## Name in the requested language ("fr" or "nl"), falling back to French.
func display_name(language: String) -> String:
	return String(names.get(language, names.get("fr", id)))

## Shout the character yells when the technique starts.
func shout(language: String) -> String:
	return String(shouts.get(language, shouts.get("fr", display_name(language))))

## True when a profile with `stars` total stars may use the technique.
func is_unlocked(stars: int) -> bool:
	return stars >= unlock_stars

## True when a player of tactical `role` may use the technique.
func allows_role(role: String) -> bool:
	return roles.is_empty() or roles.has(role)

## Total length of the camera sequence in seconds (game time, before slow motion).
func cinematic_seconds() -> float:
	var total := 0.0
	for shot: Dictionary in camera:
		total += float(shot.get("duration", 0.0))
	return total
