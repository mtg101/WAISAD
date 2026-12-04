extends GdUnitTestSuite
## The prompt: it carries the rules, the whole catalogue and the world's state, and the
## narration can be found in it again.

const Prompts = preload("res://scripts/narration/prompts.gd")
const Catalogue = preload("res://scripts/spec/catalogue.gd")


func test_the_system_prompt_lists_every_asset_and_place_type() -> void:
	var catalogue := Catalogue.load_from()
	var prompt := Prompts.system_prompt(catalogue)
	for id in Catalogue.ids(catalogue):
		assert_str(prompt).contains("- %s: " % id)
	for place_type in catalogue["place_types"]:
		assert_str(prompt).contains(place_type)
	assert_str(prompt).contains("Never give coordinates")
	assert_str(prompt).contains("\"implied\": true")


func test_the_user_message_carries_the_state_and_the_narration() -> void:
	var message := Prompts.user_message("  The road winds down to a river.  ", {"time_of_day": "dusk", "weather": "fog", "travel_mode": "road"})
	assert_str(message).contains("Current time of day: dusk. Current weather: fog.")
	assert_str(message).contains("Travelling by: road.")
	assert_str(message).ends_with(Prompts.NARRATION_MARK + "The road winds down to a river.")


func test_the_narration_is_found_in_the_last_user_message() -> void:
	var chat := Prompts.messages("A mill by the water.", {}, Catalogue.load_from())
	chat.append({"role": "assistant", "content": "{}"})
	chat.append({"role": "user", "content": "That reply had problems"})
	assert_str(Prompts.narration_in(chat.slice(0, 2))).is_equal("A mill by the water.")
	assert_str(Prompts.narration_in(chat)).is_equal("That reply had problems")
