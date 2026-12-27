extends SceneTree

## Everything put on screen to be read can be read: no banner is cut short, no
## journal page runs into the page number, no inscription covers the reticle.
const TestAudio = preload("res://tests/smoke.gd").TestAudio

var g
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


## Every text handed straight to show_style_banner or _banner anywhere.
func banners() -> Array[String]:
	var found: Array[String] = []
	var call_site := RegEx.create_from_string("(?:show_style_banner|_banner)\\((.*)")
	var literal := RegEx.create_from_string("\"([^\"]+)\"")
	var folders := ["res://scripts"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder + "/" + sub)
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			for line in FileAccess.get_file_as_string(folder + "/" + file).split("\n"):
				var hit := call_site.search(line)
				if hit:
					for text in literal.search_all(hit.get_string(1)):
						if text.get_string(1).length() > 7:
							found.append(text.get_string(1).replace("%s", "SOUTHERN").replace("%d", "3"))
	return found


func _run() -> void:
	create_timer(50.0).timeout.connect(func() -> void: quit(1))
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	TestAudio.install(g)
	await process_frame
	g.set_physics_process(false)
	var all := banners()
	check(all.size() > 150, "found the banners: %d" % all.size())
	var label: Label = g.narrative._style_label
	for text in all:
		g.narrative.show_style_banner(text)
		var tall: float = label.offset_bottom - label.offset_top
		var needed := label.get_line_count() * (label.get_line_height() + label.get_theme_constant("line_spacing"))
		check(label.get_visible_line_count() == label.get_line_count() and needed <= tall, "cut: " + text)
		check(tall <= 130.0, "%.0f px tall: %s" % [tall, text])
	label.hide()
	# The longest page in the game is a little under a thousand letters.
	g.journal_entries.assign([{"id": "long", "title": "LONG", "body": "The bench, the dock and the neighbours. ".repeat(26)}, {"id": "short", "title": "SHORT", "body": "Home."}])
	g.journal_panel.visible = true
	for i in 2:
		g.journal_index = i
		g._refresh_journal()
		await process_frame
		var page: Label = g.labels.journal_body
		var ends: float = page.position.y + page.get_line_count() * (page.get_line_height() + page.get_theme_constant("line_spacing"))
		check(ends <= g.labels.journal_count.position.y, "page %d ends at %.0f, its number is at %.0f" % [i, ends, g.labels.journal_count.position.y])
	check(g.labels.journal_body.get_theme_font_size("font_size") == 24, "a short page is set large")
	g.journal_panel.visible = false
	g._message("THE TITHE ROLL\n" + preload("res://scripts/chapters/chapter_3_kiln.gd").TITHE_ROLL_TEXT)
	await process_frame
	var message: Label = g.labels.message
	check(message.position.y + message.get_line_count() * (message.get_line_height() + message.get_theme_constant("line_spacing")) < g.labels.crosshair.position.y, "the roll stays above the reticle")
	print("READING ROOM ", "FAIL" if failures else "PASS", ": ", all.size(), " banners, ", failures, " failures")
	g.audio_3d.stop_all()
	g.free()
	quit(1 if failures else 0)
