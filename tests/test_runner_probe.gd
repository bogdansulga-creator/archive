## Probe: discovers the expected test file format for the test runner.
## Delete after the localization test suite replaces it.
extends Node


func test_probe_one() -> void:
	print("PROBE_ONE_RAN")


func test_probe_two() -> void:
	var marker: int = 1
	assert(marker == 1, "sanity check")


func test_probe_three() -> void:
	print("PROBE_THREE_RAN")
