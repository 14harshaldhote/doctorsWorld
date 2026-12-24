extends TestCase
## The small round marks over a camera picture (1.40.0): one says its words
## at a time, and getting about is only explained while it's news.


## The glass is as big as the picture behind it.
func _on_glass(bar: InsideBar) -> InsideBar:
	var glass := Control.new()
	glass.size = tree.root.get_visible_rect().size
	tree.root.add_child(glass)
	glass.add_child(bar)
	return bar


func _bar() -> CubicleBar:
	return _on_glass(CubicleBar.new()) as CubicleBar


func _look(bar: CubicleBar, camera: Camera3D, delta: float) -> void:
	bar.tick(delta)
	bar.point("ask", "Ask Mr. Rao", camera, Vector3(-0.8, 0, -3), [])
	bar.point("listen", "Examine", camera, Vector3(0.0, 0, -3), [])
	bar.point("kit", "Tests", camera, Vector3(9.0, 0, -3), [])


func test_one_sign_at_a_time_says_what_it_is() -> void:
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	var bar := _bar()
	var calm := GameSettings.current.reduce_motion
	GameSettings.current.reduce_motion = false
	var said: Array[String] = []
	for frame in 480:
		_look(bar, camera, 1.0 / 60.0)
		var out: Array[String] = []
		for which: String in ["ask", "listen", "kit"]:
			var mark := bar.button(which) as Mark
			expect(mark.size.x >= UiKit.px(44) - 0.5 and mark.size.y >= UiKit.px(44) - 0.5, "a finger finds it")
			if mark.open:
				out.append(which)
				if mark.reads() and not which in said:
					said.append(which)
		expect(out.size() <= 1, "%s all talk at once" % [out])
	expect_equal(said, ["ask", "listen", "kit"] as Array[String], "each says it once, in turn")
	expect(bar.button("listen").open, "and then what's in the middle of the view does")
	expect(not bar.button("ask").open and not bar.button("ask").reads())
	expect_equal((bar.button("kit") as Mark).off, 1, "what's out of view says which way")
	camera.rotation.y = 0.27
	for frame in 40:
		_look(bar, camera, 1.0 / 60.0)
	expect(bar.button("ask").reads(), "looking at another one opens that")
	expect(not bar.button("listen").reads())
	# Something new says so by itself.
	bar.point("listen", "", camera, Vector3.ZERO, [])
	bar.point("listen", "The lab rang", camera, Vector3(0.0, 0, -3), [])
	bar.tick(0.0)
	expect(bar.button("listen").open, "news comes first")
	GameSettings.current.reduce_motion = calm
	bar.get_parent().free()
	camera.free()


func test_the_theatres_sign_keeps_its_words() -> void:
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	var bar := _on_glass(InsideBar.new())
	for frame in 400:
		bar.tick(1.0 / 60.0)
		bar.point("trolley", "To the trolley", camera, Vector3(9.0, 0, -3), [])
	expect((bar.button("trolley") as Mark).reads(), "it's the only thing that says what comes next")
	expect(not bar.move.reads(), "moving the bed isn't")
	bar.get_parent().free()
	camera.free()


func test_the_card_about_the_patient_becomes_their_name() -> void:
	var bar := _bar()
	bar.who([["Cubicle 2 · Red · 11:02", 11, Color.RED], ["Meena Rao, 52", 17, Color.WHITE], ["Chest pain", 13, Color.WHITE]])
	bar.make_way(Rect2())
	var whole := bar._who.size.y
	for second in 7:
		bar.tick(1.0)
		# Only the clock moves on: that is no news.
		bar.who([["Cubicle 2 · Red · 11:0%d" % (second + 3), 11, Color.RED], ["Meena Rao, 52", 17, Color.WHITE], ["Chest pain", 13, Color.WHITE]])
		bar.make_way(Rect2())
	expect(bar._who.size.y < whole * 0.7, "only the name is left: %d of %d" % [bar._who.size.y, whole])
	bar.who([["Cubicle 2 · Yellow · 11:11", 11, Color.YELLOW], ["Meena Rao, 52", 17, Color.WHITE], ["Chest pain", 13, Color.WHITE]])
	bar.make_way(Rect2())
	expect_near(bar._who.size.y, whole, 2.0, "a change of colour is news")
	bar.get_parent().free()


func test_getting_about_is_explained_twice_and_then_only_to_whoever_is_stuck() -> void:
	var before := SettingsPanel.save_path
	SettingsPanel.save_path = ""
	var view := InsideView.new()
	tree.root.add_child(view)
	var bar := _bar()
	var keeper := RoomKeeper.new(view, bar, bar, bar.ways)
	tree.root.add_child(keeper)
	for time in 2:
		keeper._explain("placed")
		expect(not bar.saying().is_empty(), "the first times it is said")
		bar.say("")
	keeper._explain("placed")
	expect(bar.saying().is_empty(), "nobody needs it a third time")
	view.drawn = true
	view.held = false
	keeper._mind_the_stuck(5.0)
	expect(bar.saying().is_empty())
	bar.sign_pressed.emit("ask")
	keeper._mind_the_stuck(30.0)
	expect(bar.saying().is_empty(), "somebody who gets on with it is left alone")
	keeper._explain("placed")
	keeper._mind_the_stuck(5.0)
	keeper._mind_the_stuck(10.0)
	expect_equal(bar.saying(), RoomKeeper.hint_words("placed"), "somebody who stands there isn't")
	expect_equal(GameSettings.from_dict(GameSettings.current.to_dict()).explained, {"theatre/placed": 2}, "and it's remembered")
	SettingsPanel.save_path = before
	keeper.free()
	bar.get_parent().free()
	view.free()


func test_the_words_follow_the_text_size() -> void:
	var before := GameSettings.current.text_size
	GameSettings.current.text_size = 0
	var mark := Mark.new("chat", "Ask Mr. Rao")
	mark.open = true
	mark.tick(1.0)
	var usual := mark.size.x
	GameSettings.current.text_size = 2
	mark.tick(0.0)
	expect(mark.size.x > usual * 1.1, "%.0f, before %.0f" % [mark.size.x, usual])
	GameSettings.current.text_size = before
	mark.free()


func test_a_hint_is_never_over_a_face() -> void:
	var camera := Camera3D.new()
	tree.root.add_child(camera)
	var bar := _bar()
	bar.pad.visible = false
	bar.say("Lean in to work. Two fingers make them bigger or smaller, and move them.")
	bar.tick(0.0)
	var usual := bar._hint.get_global_rect()
	expect(usual.position.x < bar.size.x * 0.1, "at the left, over the buttons")
	expect(usual.end.y <= bar.move.get_global_rect().position.y + 1.0 or not bar.move.visible)
	bar.say("")
	# Somebody's face is there: what is half a metre across, a metre away.
	var down_there := camera.project_position(usual.get_center(), 1.5)
	bar.say("Something else, which is about as long as the line before was, or nearly.")
	var found := bar.faces(camera, [down_there] as Array[Vector3])
	expect(found.size() == 1 and found[0].intersects(usual))
	bar.tick(0.0)
	var on := bar._hint.get_global_rect()
	expect(not on.intersects(found[0]), "%s is over %s" % [on, found[0]])
	expect(Rect2(Vector2.ZERO, bar.size).encloses(on), "and it's all there")
	bar.tick(0.0)
	expect_equal(bar._hint.get_global_rect().position, on.position, "it stays while it is read")
	# Face to face, with a place to press under all but one of them: a face
	# can wait, a place to press can't.
	bar.say("")
	bar.tick(0.0)
	bar._faces = [Rect2(Vector2.ZERO, bar.size)] as Array[Rect2]
	bar.to_touch = [Rect2(bar.size.x * 0.45, 0, bar.size.x * 0.55, bar.size.y)] as Array[Rect2]
	bar.say("One more, to be read over somebody's chin.")
	bar.tick(0.0)
	on = bar._hint.get_global_rect()
	expect(not on.intersects(bar.to_touch[0]), "%s is over a place to press" % on)
	# The view turned, and now such a place comes under it: it steps aside.
	bar.to_touch = [Rect2(0, 0, bar.size.x * 0.6, bar.size.y)] as Array[Rect2]
	for frame in 60:
		bar.tick(1.0 / 60.0)
	on = bar._hint.get_global_rect()
	expect(not on.intersects(bar.to_touch[0]), "%s stayed in a finger's way" % on)
	bar.get_parent().free()
	camera.free()
