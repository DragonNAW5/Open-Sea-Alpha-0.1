extends RefCounted
const Catalog = preload("res://scripts/catalog.gd")
const RANDOM = ["gulp","ink","dutchman","ironjaw","ouroboros","leviathan","cthulu"]
const ALL = ["clack","gulp","ink","dutchman","ironjaw","ouroboros","leviathan","baron","cthulu"]
static func shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var result = items.duplicate()
	for i in range(result.size()-1,0,-1):
		var j = rng.randi_range(0,i)
		var old = result[i]
		result[i] = result[j]
		result[j] = old
	return result
static func route(mode: String,rng: RandomNumberGenerator) -> Array:
	if mode=="Gauntlet":
		var pool = RANDOM.filter(func(id):return id!="cthulu")
		pool = shuffled(pool,rng)
		return ["clack",pool[0],pool[1],pool[2],"baron",pool[3],pool[4],pool[5],"cthulu"]
	if mode=="Endless": return shuffled(ALL,rng)
	var pool = shuffled(RANDOM,rng)
	return ["clack",pool[0],pool[1],"baron"]
static func scale_for(stage: int) -> float:
	return 1.0+0.10*stage
static func levels(g,count: int):
	# Advance one threshold at a time without XP multipliers or surplus rounding.
	for i in range(count):
		g.xp = 0.0
		g.level += 1
		g.requirement = floor(minf(1e250,g.requirement*1.75))
		g.draft_count += 1
		g.profile.data.best_level = maxi(g.profile.data.best_level,g.level)
		for id in g.cards:
			g.profile.record_card(id,g.rank(id) if id in Catalog.OBJECTS else 0,g.level)
static func storm(g):
	var s: Vector2 = g.get_viewport_rect().size
	for i in range(85):
		var x = fposmod(float(i*131)+g.elapsed*235.0,s.x+120.0)-60.0
		var y = fposmod(float(i*97)+g.elapsed*390.0,s.y+60.0)-30.0
		g.draw_line(Vector2(x,y),Vector2(x-10,y-22),Color(0.53,0.72,0.87,0.24),1.3)
	if fposmod(g.elapsed,13.0)<0.12:
		g.draw_rect(Rect2(Vector2.ZERO,s),Color(0.62,0.79,1.0,0.10))
