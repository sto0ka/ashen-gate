extends SceneTree
## Writes the notices that must travel with every build: Godot's own licence and
## those of the libraries inside it. Usage: --script packaging/notices.gd -- <file>
func _initialize():
	var out := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	out.store_string("Ashen Gate is made with Godot Engine.\n\n" + Engine.get_license_text())
	out.store_string("\n\nThird-party components inside Godot Engine\n==========================================\n")
	for component: Dictionary in Engine.get_copyright_info():
		out.store_string("\n%s\n" % component.name)
		for part: Dictionary in component.parts:
			for holder: String in part.copyright:
				out.store_string("  (c) %s\n" % holder)
			out.store_string("  Licence: %s\n" % part.license)
	out.store_string("\n\nLicence texts\n=============\n")
	var texts := Engine.get_license_info()
	for title: String in texts:
		out.store_string("\n--- %s ---\n%s\n" % [title, texts[title]])
	out.close()
	quit()
