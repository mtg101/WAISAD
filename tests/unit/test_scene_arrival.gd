extends GdUnitTestSuite
# gdlint: disable=max-line-length
## The place's name on arriving (SceneArrival): it comes up, stays and goes; once a stop, not again
## while staying; a name given just after takes its place while it shows; leaving forgets the stop.

const SceneArrival = preload("res://scripts/scene/scene_arrival.gd")


func test_the_name_rises_stays_and_fades() -> void:
	var all := SceneArrival.RISE + SceneArrival.STAY + SceneArrival.FADE
	assert_float(SceneArrival.shown(0.0)).is_equal(0.0)
	assert_float(SceneArrival.shown(SceneArrival.RISE / 2.0)).is_equal_approx(0.5, 0.001)
	assert_float(SceneArrival.shown(SceneArrival.RISE + 1.0)).is_equal(1.0)
	assert_float(SceneArrival.shown(all - SceneArrival.FADE / 2.0)).is_equal_approx(0.5, 0.001)
	assert_float(SceneArrival.shown(all + 1.0)).is_equal(0.0)
	assert_float(SceneArrival.shown(INF)).is_equal(0.0)


func test_once_a_stop_renamed_while_showing_and_again_after_leaving() -> void:
	var arrival: SceneArrival = auto_free(SceneArrival.new())
	arrival.look("")
	assert_float(arrival.since).is_equal(INF)  # travelling: nothing shown
	arrival.look("the large village")
	assert_str(arrival.label.text).is_equal("the large village")
	assert_float(arrival.since).is_equal(0.0)
	arrival.since = 2.0
	arrival.look("Ravensby")  # named just after arriving: the words change, not the timing
	assert_str(arrival.label.text).is_equal("Ravensby")
	assert_float(arrival.since).is_equal(2.0)
	arrival.since = 30.0
	arrival.look("Ravensby")  # staying and saying more: not shown again
	arrival.look("Ravensby Market")
	assert_str(arrival.label.text).is_equal("Ravensby")
	assert_float(arrival.since).is_equal(30.0)
	arrival.look("")  # set off
	arrival.look("Market Town")
	assert_str(arrival.label.text).is_equal("Market Town")
	assert_float(arrival.since).is_equal(0.0)
