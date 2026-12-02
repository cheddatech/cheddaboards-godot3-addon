# Cloud saves smoke test for the Godot 3 SDK. Run with smoke/run-cloud.sh.
#
# Always runs the offline checks (packing and unpacking a save, including
# one packed the way the Godot 4 SDK packs it). With CB_GAME_ID and
# CB_SESSION set it also runs list / save / load / delete on slot 7 against
# the live API. Slot 7 is cleared at the end; pick a game where that's fine.

extends SceneTree

const SDK_PATH = "res://addons/cheddaboards/CheddaBoards.gd"
const TEST_SLOT = 7
const TIMEOUT_SECS = 40.0
# {"a":1,"list":[1,2,3],"s":"héllo","pad":"xxx..."} gzipped outside Godot,
# the same format the Godot 4 SDK sends.
const GZIP_FIXTURE = "H4sIAC4bEGsC/6tWSlSyMtRRysksLlGyijbUMdIxjtVRKlayUso4vDInJ19JR6kgMQXIrRgmQKkWAP9kkgT0AAAA"

var sdk
var passed = 0
var failed = 0
var live = false
var step = ""
var waited = 0.0
var started = false
var finished = false
var sent = {}

func check(ok, label):
	if ok:
		passed += 1
		print("  ok    " + label)
	else:
		failed += 1
		print("  FAIL  " + label)

func _init():
	sdk = load(SDK_PATH).new()
	sdk.name = "CheddaBoards"
	root.add_child(sdk)
	print("CheddaBoards %s cloud smoke" % sdk.VERSION)
	_offline()
	var gid = OS.get_environment("CB_GAME_ID")
	var token = OS.get_environment("CB_SESSION")
	live = gid != "" and token != ""
	if not live:
		print("CB_GAME_ID / CB_SESSION not set: skipping the live checks")
		return
	sdk.connect("cloud_saves_listed", self, "_on_listed")
	sdk.connect("cloud_saved", self, "_on_saved")
	sdk.connect("cloud_loaded", self, "_on_loaded")
	sdk.connect("cloud_save_deleted", self, "_on_deleted")
	sdk.connect("cloud_conflict", self, "_on_conflict")
	sdk.connect("cloud_save_failed", self, "_on_failed")
	sdk.connect("cloud_load_failed", self, "_on_failed")

func _offline():
	print("offline")
	var big = {"level": 12, "items": ["sword", "cheese", "cheese", "cheese"], "note": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}
	var packed = sdk._cloud_encode(big)
	check(packed.size() > 2 and packed[0] == 0x1f and packed[1] == 0x8b, "a repetitive save is gzipped")
	var back = sdk._cloud_decode(Marshalls.raw_to_base64(packed))
	check(typeof(back) == TYPE_DICTIONARY and int(back["level"]) == 12 and back["items"].size() == 4, "gzipped Dictionary round trip")
	var small = sdk._cloud_encode({"a": 1})
	check(small.size() > 0 and small[0] == 0x7b, "a tiny save is sent as plain JSON")
	var arr = sdk._cloud_decode(Marshalls.raw_to_base64(sdk._cloud_encode([1, 2, 3])))
	check(typeof(arr) == TYPE_ARRAY and arr.size() == 3, "Array round trip")
	var text = sdk._cloud_decode(Marshalls.raw_to_base64(sdk._cloud_encode("just some text")))
	check(typeof(text) == TYPE_STRING and text == "just some text", "String round trip")
	var g4 = sdk._cloud_decode(GZIP_FIXTURE)
	check(typeof(g4) == TYPE_DICTIONARY and g4.has("s") and g4["s"] == "héllo" and g4["list"].size() == 3, "reads a save gzipped by the Godot 4 SDK")
	check(sdk._cloud_decode("") == null, "empty data reads as null")
	check(sdk._cloud_decode("H4sIAAAA") == null, "a broken gzip reads as null")
	check(sdk._cloud_precheck(8) != "" and sdk._cloud_precheck(-1) != "", "slots outside 0-7 are refused")
	check(not sdk.cloud_saves_available(), "a signed-out player has no cloud saves")
	check(sdk.international_names == true, "international_names is always true")
	check(sdk.get_entry_name({"nickname": "SwiftOtter42"}) == "SwiftOtter42", "entry without displayName shows the nickname")
	check(sdk.get_entry_name({"nickname": "SwiftOtter42", "displayName": "Zoë"}) == "Zoë", "entry with displayName shows it")
	check(sdk.get_shown_name() == "", "get_shown_name() is empty for an unnamed guest")

func _idle(delta):
	if finished:
		return true
	if not live:
		return _finish()
	if not started:
		started = true
		print("live")
		# Set here, after the SDK's _ready(), so a saved session can't replace it.
		sdk.set_game_id(OS.get_environment("CB_GAME_ID"))
		sdk.set_session_token(OS.get_environment("CB_SESSION"))
		check(sdk.cloud_saves_available(), "a session counts as a linked account")
		step = "list"
		sdk.list_cloud_saves()
	waited += delta
	if waited > TIMEOUT_SECS:
		check(false, "timed out waiting on step: " + step)
		return _finish()
	return false

func _finish():
	finished = true
	print("%d passed, %d failed" % [passed, failed])
	if failed > 0:
		OS.exit_code = 1
	return true

func _on_listed(saves, limits):
	if step == "list":
		check(limits.has("maxSlots") and limits.has("maxBytes"), "list returns the game's limits")
		check(typeof(saves) == TYPE_ARRAY, "list returns an Array of saves")
		step = "clear"
		sdk.delete_cloud_save(TEST_SLOT)
	elif step == "list2":
		var seen = false
		for meta in saves:
			if int(meta["slot"]) == TEST_SLOT:
				seen = true
		check(seen, "the saved slot shows in the list")
		check(not sdk.is_cloud_newer(TEST_SLOT), "this device's own save is not 'newer'")
		step = "load"
		sdk.load_cloud(TEST_SLOT)

func _on_deleted(slot):
	if step == "clear":
		step = "save"
		sent = {"level": 3, "coins": 250, "tag": "godot3-smoke-%d" % OS.get_unix_time(), "pad": "zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz"}
		sdk.save_cloud(TEST_SLOT, sent, "Godot 3 smoke")
	elif step == "delete":
		check(slot == TEST_SLOT, "delete confirms the slot")
		step = "load_empty"
		sdk.load_cloud(TEST_SLOT)

func _on_saved(slot, meta):
	if step == "save":
		check(slot == TEST_SLOT and int(meta["version"]) >= 1, "save returns a version")
		check(meta["summary"] == "Godot 3 smoke", "save keeps the summary")
		check(int(sdk.get_cloud_save_meta(TEST_SLOT).get("version", 0)) == int(meta["version"]), "the SDK remembers the version")
		step = "list2"
		sdk.list_cloud_saves()

func _on_loaded(slot, data, meta):
	if step == "load":
		check(typeof(data) == TYPE_DICTIONARY and data.get("tag", "") == sent["tag"] and int(data.get("coins", 0)) == 250, "load returns what was saved")
		check(int(meta.get("version", 0)) >= 1, "load returns the version")
		step = "delete"
		sdk.delete_cloud_save(TEST_SLOT)
	elif step == "load_empty":
		check(data == null and meta.empty(), "an empty slot loads as null")
		_finish()

func _on_conflict(_slot, _local_meta, _cloud_meta):
	check(false, "unexpected conflict on step: " + step)
	_finish()

func _on_failed(slot, reason):
	# Clearing a slot that was already empty is fine.
	if step == "clear":
		_on_deleted(slot)
		return
	check(false, "%s failed: %s" % [step, reason])
	_finish()
