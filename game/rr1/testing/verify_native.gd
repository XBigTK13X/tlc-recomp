extends SceneTree


func _initialize() -> void:
	var main_packed := load("res://scene/main.tscn") as PackedScene
	if main_packed == null:
		printerr("FAIL: could not load res://scene/main.tscn")
		quit(1)
		return
	var main_inst := main_packed.instantiate()
	if main_inst == null:
		printerr("FAIL: could not instantiate res://scene/main.tscn")
		quit(1)
		return
	main_inst.free()

	var runtime := RR1Runtime.new()
	runtime.set_headless_audio(true)
	runtime.set_virtual_clock(true)
	var data_dir := ProjectSettings.globalize_path("res://../../airef/games/rr1d/RR1CDWIN")
	var out_dir := ProjectSettings.globalize_path("res://../../work/verify_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var started := runtime.start_game(data_dir, "/tmp")
	if not started:
		printerr("FAIL: RR1Runtime.start_game() returned false")
		quit(1)
		return

	var fb_tex := runtime.get_framebuffer_texture()
	var pal_tex := runtime.get_palette_texture()
	if fb_tex == null or pal_tex == null:
		printerr("FAIL: framebuffer or palette texture is null")
		quit(1)
		return

	_step_frames(runtime, 50, 50)
	var boot_nonblack := _save_and_check(runtime, out_dir.path_join("godot_01_boot_tlc.png"))

	_step_frames(runtime, 150, 50)
	var walkup_nonblack := _save_and_check(runtime, out_dir.path_join("godot_02_walkup.png"))

	_step_frames(runtime, 300, 50)
	var entrance_nonblack := _save_and_check(runtime, out_dir.path_join("godot_03_entrance.png"))

	_step_frames(runtime, 260, 50)
	var mat_nonblack := _save_and_check(runtime, out_dir.path_join("godot_04_entrance_mat.png"))

	var audio_count := runtime.get_audio_play_count()
	print("Godot RR1Runtime E2E:")
	print("  boot_tlc nonblack=", boot_nonblack)
	print("  walkup nonblack=", walkup_nonblack)
	print("  entrance nonblack=", entrance_nonblack)
	print("  entrance_mat nonblack=", mat_nonblack)
	print("  audio_plays=", audio_count)

	runtime.stop_game()
	runtime.free()

	if boot_nonblack < 10000 or walkup_nonblack < 10000 or entrance_nonblack < 10000 or audio_count < 2:
		printerr("FAIL: verification thresholds not met")
		quit(1)
		return

	print("ALL GODOT NATIVE CHECKS PASSED")
	quit(0)


func _step_frames(runtime: RR1Runtime, count: int, delta_ms: int) -> void:
	for ii in range(count):
		runtime.step_frame(delta_ms)


func _save_and_check(runtime: RR1Runtime, out_path: String) -> int:
	var img := runtime.capture_rgba_image()
	img.save_png(out_path)
	var raw := img.get_data()
	var nonblack := 0
	var pixel_count := img.get_width() * img.get_height()
	for idx in range(pixel_count):
		var base := idx * 4
		if raw[base] != 0 or raw[base + 1] != 0 or raw[base + 2] != 0:
			nonblack += 1
	return nonblack
