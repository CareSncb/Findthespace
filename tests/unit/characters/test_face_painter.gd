extends "res://tests/unit/unit_test.gd"
## FacePainter: every eye style and expression rasterises; textures are cached.

func test_every_combination_rasterises() -> void:
	for eyes: String in FacePainter.EYE_STYLES:
		for expression: String in TechniqueData.EXPRESSIONS:
			var image := Image.new()
			var error := image.load_svg_from_string(FacePainter.svg_for({"eyes": eyes, "brows": "thick"}, expression), 1.0)
			assert_eq(error, OK, "SVG for %s/%s parses" % [eyes, expression])
			assert_eq(image.get_width(), FacePainter.SIZE, "face canvas width")
			assert_true(not image.is_invisible(), "face %s/%s draws something" % [eyes, expression])

func test_expressions_have_shapes_for_every_rig_expression() -> void:
	for expression: String in TechniqueData.EXPRESSIONS:
		assert_true(FacePainter.EXPRESSION_SHAPES.has(expression), "shape for %s" % expression)

func test_textures_are_shared() -> void:
	var look := {"eyes": "sharp", "brows": "angled", "hair_color": "#1f1830"}
	var first := FacePainter.texture_for(look, "fierce")
	var second := FacePainter.texture_for(look.duplicate(), "fierce")
	assert_true(first == second, "same look and expression reuse one texture")
	assert_true(first != FacePainter.texture_for(look, "joy"), "another expression is another texture")

func test_nose_tape_accessory_is_drawn() -> void:
	assert_true(FacePainter.svg_for({"accessory": "nose_tape"}, "neutral").contains("<rect"), "nose tape adds a plaster")
	assert_false(FacePainter.svg_for({"accessory": "none"}, "neutral").contains("<rect x=\"104\""), "no plaster without the accessory")
