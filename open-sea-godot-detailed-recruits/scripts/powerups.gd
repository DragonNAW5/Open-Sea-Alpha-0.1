extends RefCounted
const INFO = {
	"gauntlet_chest":["Gauntlet Treasure","Five immediate level-ups.","5",Color("#ffd272")],
	"magnet":["Magnet","Pulls all existing pickups toward the ship.","M",Color("#ef806e")],
	"clock":["Clock","Adds 3 seconds of enemy freeze.","C",Color("#9fe9dd")],
	"shield":["Shield","Refreshes damage immunity to 5 seconds.","S",Color("#a5c8ff")],
	"bullet":["Bullet","Refreshes 5× damage and projectile speed to 10 seconds.","B",Color("#ffad66")],
	"repair_crate":["Repair Crate","Repairs 25% of maximum hull.","+",Color("#a7ef95")],
	"xp_cache":["XP Cache","Six current-wave kills worth of XP, at least 10 before modifiers.","XP",Color("#a7f6d8")],
	"fusion":["Fusion","Fuses compatible Tier IV objects immediately.","F",Color("#e6a6ff")]
}
static func chest(g,item: Dictionary):
	var p: Vector2 = item.p+Vector2.UP*sin(g.elapsed*3.0+item.p.x)*3.0
	var pulse = 0.5+0.5*sin(g.elapsed*4.0+item.p.x)
	g.draw_circle(p,27.0,Color(1.0,0.72,0.22,0.10+0.13*pulse))
	g.draw_arc(p,25.0+pulse*4.0,0,TAU,32,Color(1.0,0.8,0.32,0.45),2.0)
	g.draw_rect(Rect2(p-Vector2(17,8),Vector2(34,20)),Color("#382b24"))
	g.draw_rect(Rect2(p-Vector2(15,10),Vector2(30,10)),Color("#b07a40"))
	g.draw_rect(Rect2(p-Vector2(15,0),Vector2(30,11)),Color("#805133"))
	for x in [-11,9]:
		g.draw_rect(Rect2(p+Vector2(x,-10),Vector2(4,22)),Color("#edc45f"))
	g.draw_rect(Rect2(p-Vector2(4,2),Vector2(8,7)),Color("#ffe6a1"))
	g.draw_rect(Rect2(p-Vector2(1,0),Vector2(2,3)),Color("#493320"))

static func reveal(g):
	for effect in g.chest_reveals:
		var t = clampf(effect.t/1.1,0,1)
		var p: Vector2 = effect.p+Vector2.UP*(1.0-t)*46.0
		var info: Array = INFO[effect.kind]
		for i in range(8):
			var d = Vector2.from_angle(i*TAU/8.0+g.elapsed*0.4)
			g.draw_line(p+d*14,p+d*(35.0+25.0*(1.0-t)),Color(1.0,0.85,0.35,t),2.0)
		g.draw_circle(p,18,Color(0.08,0.15,0.23,t))
		g.draw_arc(p,18,0,TAU,24,Color(1.0,0.82,0.32,t),3)
		g.draw_string(ThemeDB.fallback_font,p+Vector2(-9,5),info[2],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(info[3],t))
		g.draw_string(ThemeDB.fallback_font,p+Vector2(24,5),info[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,0.94,0.68,t))

static func rope(g):
	var active: Array = []
	if g.clock_time>0: active.append(["clock",g.clock_time,3.0])
	if g.shield_time>0: active.append(["shield",g.shield_time,5.0])
	if g.bullet_time>0: active.append(["bullet",g.bullet_time,10.0])
	if active.is_empty(): return
	var p = Vector2(18,g.get_viewport_rect().size.y*0.40)
	g.draw_line(p,p+Vector2(0,active.size()*54),Color("#b58a52"),5)
	for i in range(active.size()):
		var a: Array = active[i]
		var info: Array = INFO[a[0]]
		var at = p+Vector2(24,24+i*54)
		g.draw_line(at-Vector2(24,0),at,Color("#b58a52"),3)
		g.draw_circle(at,17,Color("#152b3b"))
		g.draw_arc(at,17,0,TAU,30,Color("#dab978"),2)
		g.draw_arc(at,20,-PI/2,-PI/2+TAU*clampf(a[1]/a[2],0,1),32,info[3],3)
		g.draw_string(ThemeDB.fallback_font,at+Vector2(-5,5),info[2],HORIZONTAL_ALIGNMENT_LEFT,-1,15,info[3])
		g.draw_string(ThemeDB.fallback_font,at+Vector2(25,4),"%.1fs"%a[1],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#ffefca"))
