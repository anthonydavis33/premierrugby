extends SceneTree
## Runs every test_* method in tests/test_*.gd. Exits with 1 if anything fails.
##   godot --headless --path game -s res://tests/run_tests.gd
## Add "-- --shard=1/4" to run every 4th test. tools/test.ps1 runs all shards at once.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var passed := 0
	var failed := 0
	var shard := 0
	var shards := 1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shard="):
			var parts := arg.trim_prefix("--shard=").split("/")
			shard = int(parts[0]) - 1
			shards = int(parts[1])
	var index := -1
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or file == "test_case.gd":
			continue
		var script := load("res://tests/" + file) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s does not compile" % file)
			failed += 1
			continue
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			index += 1
			if index % shards != shard:
				continue
			var case: TestCase = script.new()
			case.tree = self
			await case.call(method_name)
			case.cleanup()
			if case.checks == 0:
				case.failures.append("made no checks (did it stop on a script error?)")
			if case.failures.is_empty():
				passed += 1
				print("ok    %s  %s" % [file.get_basename(), method_name])
			else:
				failed += 1
				print("FAIL  %s  %s" % [file.get_basename(), method_name])
				for f in case.failures:
					print("        ", f)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
