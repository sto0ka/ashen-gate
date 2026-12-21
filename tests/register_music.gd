extends SceneTree
const Sound = preload("res://scripts/audio_3d.gd")


func _initialize():
	call_deferred("_run")


func _run():
	var pluck := Sound._render_story("isle_pluck",1.4,22050)
	assert(pluck.size()==30870 and absf(pluck[1000])>.001 and absf(pluck[-1])<.001)
	var radio := Sound._render_story("field_radio",6.,22050)
	assert(radio.size()==132300 and absf(radio[22050])>.00001)
	var whistle := Sound._render_story("iron_whistle",4.2,22050)
	assert(whistle.size()==92610 and whistle[11025]!=0. and absf(whistle[-1])<.01)
	var audio = Sound.new()
	root.add_child(audio)
	audio.set_chapter("ch6_register")
	assert(audio.is_chapter_ready("ch6_register"))
	assert(audio.get_music_deck_count() == 1)
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch6_register_" + layer]
		assert(stream.loop)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch6_register")) < .001)
		print(layer, " ", stream.get_length())
	audio.set_chapter("ch7_relay")
	assert(audio.is_chapter_ready("ch7_relay"))
	assert(audio.get_music_deck_count() == 2)
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch7_relay_" + layer]
		assert(stream.loop and absf(stream.get_length() - 80.0) < .001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch7_relay")) < .001)
	audio.set_chapter("ch8_reach")
	assert(audio.is_chapter_ready("ch8_reach"))
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch8_reach_" + layer]
		assert(stream.loop and absf(stream.get_length() - 102.4) < .001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch8_reach")) < .001)
	audio.set_chapter("ch9_glass")
	assert(audio.is_chapter_ready("ch9_glass"))
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch9_glass_" + layer]
		assert(stream.loop and absf(stream.get_length() - 64.) < .001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch9_glass")) < .001)
	audio.set_chapter("ch10_breach")
	assert(audio.is_chapter_ready("ch10_breach"))
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch10_breach_" + layer]
		assert(stream.loop and absf(stream.get_length() - 76.8) < .001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch10_breach")) < .001)
	audio.set_chapter("ch11_cathedral")
	assert(audio.is_chapter_ready("ch11_cathedral"))
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch11_cathedral_" + layer]
		assert(stream.loop and absf(stream.get_length() - 96.) < .001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch11_cathedral")) < .001)
	audio.set_chapter("ch18_isle")
	assert(audio.is_chapter_ready("ch18_isle"))
	for layer in ["combat","ambient"]:
		var stream = audio._streams["music_ch18_isle_" + layer]
		assert(stream.loop and absf(stream.get_length()-96.)<.001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch18_isle")) < .001)
	audio.set_chapter("ch17_briars")
	assert(audio.is_chapter_ready("ch17_briars"))
	for layer in ["combat","ambient"]:
		var stream = audio._streams["music_ch17_briars_" + layer]
		assert(stream.loop and absf(stream.get_length()-90.)<.001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch17_briars")) < .001)
	audio.set_chapter("ch16_expedition")
	assert(audio.is_chapter_ready("ch16_expedition"))
	for layer in ["combat","ambient"]:
		var stream = audio._streams["music_ch16_expedition_" + layer]
		assert(stream.loop and absf(stream.get_length()-96.)<.001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch16_expedition")) < .001)
	audio.set_chapter("ch15_watch")
	assert(audio.is_chapter_ready("ch15_watch"))
	for layer in ["combat","ambient"]:
		var stream = audio._streams["music_ch15_watch_" + layer]
		assert(stream.loop and absf(stream.get_length()-96.)<.001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch15_watch")) < .001)
	audio.set_chapter("ch14_flesh")
	assert(audio.is_chapter_ready("ch14_flesh"))
	for cue in ["valve_breath", "choir_whisper", "vo_chime_echo"]:
		assert(audio._ensure_stream(cue) != null)
	for layer in ["combat","ambient"]:
		var stream = audio._streams["music_ch14_flesh_" + layer]
		assert(stream.loop and absf(stream.get_length()-96.)<.001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch14_flesh")) < .001)
	audio.set_chapter("ch13_iron")
	assert(audio.is_chapter_ready("ch13_iron"))
	for layer in ["combat","ambient"]:
		var stream = audio._streams["music_ch13_iron_" + layer]
		assert(stream.loop and absf(stream.get_length() - Sound.loop_seconds("ch13_iron")) < .001)
	audio.set_chapter("ch12_house")
	assert(audio.is_chapter_ready("ch12_house"))
	for layer in ["combat", "ambient"]:
		var stream = audio._streams["music_ch12_house_" + layer]
		assert(stream.loop and absf(stream.get_length() - 80.) < .001)
		assert(absf(stream.get_length() - Sound.loop_seconds("ch12_house")) < .001)
	audio.set_combat_intensity(true)
	audio.tick(2.0)
	assert(audio._combat_mix > .9)
	audio.set_combat_intensity(false)
	audio.tick(6.0)
	assert(audio._combat_mix < .1)
	await create_timer(.12).timeout
	audio.stop_all()
	audio.free()
	await create_timer(.15).timeout
	await process_frame
	await process_frame
	print("REGISTER, RELAY, REACH, GLASS, BREACH, CATHEDRAL, HOUSE, IRON, FLESHWORKS, WATCH, EXPEDITION, BRIARS AND ISLE MUSIC PASS")
	quit()
