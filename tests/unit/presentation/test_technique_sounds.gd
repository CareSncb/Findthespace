extends "res://tests/unit/unit_test.gd"
## Technique sound cues: every cue used in techniques.json is synthesised.

const AUDIO_SCRIPT: GDScript = preload("res://src/godot/scripts/match_audio.gd")

func test_every_technique_cue_is_known_and_audible() -> void:
	var catalog := GameCatalog.load_default()
	var audio: Node = AUDIO_SCRIPT.new()
	for technique: TechniqueData in catalog.techniques:
		var cue := String(technique.sfx.get("cue", ""))
		assert_true(AUDIO_SCRIPT.TECHNIQUE_CUES.has(cue), "%s uses known cue %s" % [technique.id, cue])
	for cue: String in AUDIO_SCRIPT.TECHNIQUE_CUES:
		var stream: AudioStreamWAV = audio.make_technique_cue(cue, 1.0)
		assert_true(stream.data.size() > 4000, "%s has samples" % cue)
		var loudest := 0
		for index in range(0, stream.data.size() - 1, 2):
			var sample := stream.data.decode_s16(index)
			loudest = maxi(loudest, absi(sample))
		assert_true(loudest > 3000, "%s is audible (peak %d)" % [cue, loudest])
	audio.free()
