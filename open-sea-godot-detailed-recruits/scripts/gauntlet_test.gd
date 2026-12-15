extends SceneTree
const Gauntlet = preload("res://scripts/gauntlet.gd")
const Voyage = preload("res://scripts/voyage.gd")
const Profile = preload("res://scripts/profile.gd")
func _initialize():
	var rng=RandomNumberGenerator.new()
	rng.seed=101
	for i in range(100):
		var route=Gauntlet.route("Gauntlet",rng)
		assert(route.size()==9 and route[0]=="clack" and route[4]=="baron" and route[8]=="cthulu")
		var seen={}
		for id in route: seen[id]=true
		assert(seen.size()==9)
		var voyage=Gauntlet.route("Voyage",rng)
		assert(voyage[0]=="clack" and voyage[3]=="baron" and voyage[1]!=voyage[2])
	assert(is_equal_approx(Gauntlet.scale_for(4),1.4))
	assert(is_equal_approx(Gauntlet.scale_for(5),1.5))
	assert(is_equal_approx(Gauntlet.scale_for(9),1.9))
	var game=Voyage.new()
	game.profile=Profile.new()
	game.training=true
	game.mode="Gauntlet"
	Gauntlet.levels(game,5)
	assert(game.level==5 and game.draft_count==5)
	Gauntlet.levels(game,2)
	assert(game.level==7 and game.draft_count==7)
	game.free()
	print("OPEN SEA GAUNTLET: PASS")
	quit()
