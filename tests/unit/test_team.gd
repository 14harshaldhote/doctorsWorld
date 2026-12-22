extends TestCase
## The Team page (1.33.0): who the doctor has met, how far they trust them
## and what they'd say behind a closed door.


func _doctor(day: int) -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.day = day
	profile.set_flag("met_iyer")
	return profile


func _entry(profile: PlayerProfile, id: String) -> Dictionary:
	for entry: Dictionary in Team.met(profile):
		if entry["id"] == id:
			return entry
	return {}


func test_the_team_grows_as_people_turn_up() -> void:
	expect_equal(Team.met(_doctor(1)).size(), 2, "Dr. Iyer and Grace on the first day")
	var last := 0
	for day in range(1, 41):
		var count := Team.met(_doctor(day)).size()
		expect(count >= last, "nobody drops off the page")
		last = count
	expect_equal(Team.unmet(_doctor(40)), 0)
	expect_equal(Team.unmet_text(_doctor(40)), "")
	expect(Team.unmet_text(_doctor(23)).begins_with("One more"), "one is one")


func test_what_they_say_follows_their_trust() -> void:
	var seen := {}
	var runner := StoryRunner.new(_doctor(40))
	for person: Dictionary in Team.data()["people"]:
		expect(runner.cast.has(person["id"]), "%s is in the cast" % person["id"])
		expect_equal((person["lines"] as Array).size(), 3, str(person["id"]))
		for line: String in person["lines"]:
			expect(not seen.has(line), "nobody says the same thing: " + line)
			seen[line] = true
	var doctor := _doctor(20)
	var words: Array[String] = []
	for value: int in [10, 55, 95]:
		doctor.relationships["priya"] = value
		var entry := _entry(doctor, "priya")
		expect_equal(entry["trust"], value)
		words.append(str(entry["line"]))
	expect(words[0] != words[1] and words[1] != words[2] and words[0] != words[2])


func test_the_team_button_opens_the_team() -> void:
	var hud := add_node(LobbyHud.new(_doctor(20))) as LobbyHud
	hud._on_corner_button("Team")
	var map := hud.find_children("*", "CareerMap", true, false)
	expect_equal(map.size(), 1, "the button opens a page")
	if map.is_empty():
		return
	expect_equal((map[0] as CareerMap).page, "team")
	var wall := (map[0] as CareerMap).find_child("TeamWall", true, false)
	expect(wall != null and wall.get_child_count() == Team.met(hud.profile).size(), "one card each")
