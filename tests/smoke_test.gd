extends SceneTree
## Minimal headless smoke test for the M0 project baseline.
## Run with: godot --headless --path . --script res://tests/smoke_test.gd

const REQUIRED_BUSES: PackedStringArray = ["Music", "SFX", "UI", "Voice"]
const REQUIRED_DIRS: PackedStringArray = [
	"res://sim",
	"res://presentation",
	"res://ui",
	"res://data",
	"res://services",
]


func _initialize() -> void:
	var failures: PackedStringArray = []

	for dir: String in REQUIRED_DIRS:
		if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)):
			failures.append("missing layer directory: %s" % dir)

	if not ResourceLoader.exists("res://ui/main_menu.tscn"):
		failures.append("missing main menu scene")

	for bus_name: String in REQUIRED_BUSES:
		if AudioServer.get_bus_index(bus_name) == -1:
			failures.append("missing audio bus: %s" % bus_name)

	if not TranslationServer.get_locale().begins_with("en"):
		failures.append("expected an English locale, got %s" % TranslationServer.get_locale())

	if String(tr("UI_TITLE")) != "Santa vs the IDF":
		failures.append("UI_TITLE translation missing or wrong: %s" % String(tr("UI_TITLE")))

	if int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 0)) != 60:
		failures.append("simulation tick is not 60 Hz")

	if failures.is_empty():
		print("PASS: M0 smoke test (%d checks)" % (REQUIRED_DIRS.size() + REQUIRED_BUSES.size() + 4))
		quit(0)
	else:
		for failure: String in failures:
			push_error("FAIL: %s" % failure)
			print("FAIL: %s" % failure)
		quit(1)
