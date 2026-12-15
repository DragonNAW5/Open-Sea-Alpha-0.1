extends SceneTree
## Rebuild the direction, animation, and palette atlases used by EnemyArt.
const Catalog = preload("res://scripts/catalog.gd")
const DEST := "res://assets/enemy_sheets/"
const HEADINGS := [0,45,90,270,315]
const LARGE := ["schooner","brig","fort_ship","monster","wave_big","kraken","outpost","island_fort","port","ghost_schooner","ghost_brig","breakwater_cutter"]
const COLORS := {
	"row":"d68a44","sail":"d9a344","schooner":"a9633d","brig":"c78652","fort_ship":"5c809b",
	"ghost_schooner":"49caaa","ghost_brig":"52c0a0","breakwater_cutter":"688d96",
	"fish":"51c4c9","school":"51c4c9","shark":"748db0","ironback_shark":"419ab8","wake_eel":"83c151",
	"bubble":"58b07b","monster":"4773aa","inkspitter":"8064dc","scuttle_crab":"dc704d",
	"wave_small":"64c1db","wave_mid":"59add5","wave_big":"447fdb","trap":"a679bf","kraken":"8755a8",
	"outpost":"9eb36c","port":"8d9da9","island_fort":"609550",
	"spirit":"63d8ef","lantern_wraith":"74caa2","gull_skimmer":"bbbde5","undertow_buoy":"e48846","abyss_eye":"a974d9",
}
# Three movement frames, two windup frames, two attack frames, two recovery frames, and a hurt frame.
const GESTURES := [0.0,0.7,-0.7,-0.35,-0.95,1.0,0.65,0.42,-0.25,-0.62]

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(DEST)
	for kind in COLORS:
		var cell := 192 if kind in LARGE else 128
		for elite in [false,true]:
			var sheet := Image.create_empty(cell*HEADINGS.size(),cell*GESTURES.size(),false,Image.FORMAT_RGBA8)
			for facing in range(HEADINGS.size()):
				for frame in range(GESTURES.size()):
					var art := Image.new()
					var source := sprite(kind,deg_to_rad(HEADINGS[facing]),frame,elite,cell)
					if art.load_svg_from_string(source)!=OK:
						printerr("Could not render ",kind," facing ",facing," frame ",frame)
						quit(1)
						return
					sheet.blit_rect(art,Rect2i(0,0,cell,cell),Vector2i(facing*cell,frame*cell))
			var name: String = kind+("_elite" if elite else "")
			if sheet.save_png(DEST+name+".png")!=OK:
				printerr("Could not save ",name)
				quit(1)
				return
		print("Enemy sheets: ",kind)
	var coin := Image.new()
	var medallion := oval(Vector2(63,69),43,40,"#854516","#40281f",4)
	medallion += oval(Vector2(63,59),43,41,"#eab14a","#592e20",5)
	medallion += oval(Vector2(63,59),34,32,"#ffd772","#ad682b",4)
	medallion += oval(Vector2(63,59),27,26,"#f1bb53","#e49b3b",1)
	for leaf in [Vector2(55,49),Vector2(71,49),Vector2(55,64),Vector2(71,64)]:
		medallion += oval(leaf,9,9,"#17895c","#166449",2)
	medallion += stroke(Vector2(64,58),Vector2(70,80),"#166449",4)
	medallion += stroke(Vector2(39,35),Vector2(49,30),"#fff4be",3)
	if coin.load_svg_from_string(svg(medallion,128))!=OK or coin.save_png("res://assets/lucky_coin.png")!=OK:
		quit(1)
		return
	quit()

func svg(body: String,cell: int) -> String:
	return '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 128 128">%s</svg>' % [cell,cell,body]

func hex(color: Color) -> String:
	return "#"+color.to_html(false)

func palette(kind: String,elite: bool) -> Array[String]:
	var base := Color.html(COLORS[kind])
	if elite:
		base = Color.from_hsv(fposmod(base.h+0.29,1.0),maxf(0.58,base.s),maxf(0.77,base.v))
	return [hex(base),hex(base.lightened(0.38)),hex(base.darkened(0.45)),hex(base.lightened(0.72)),hex(base.darkened(0.77))]

func p(x: float,y: float,a: float,z := 0.0) -> Vector2:
	var turns := Vector2(x,y).rotated(a)
	return Vector2(64.0+turns.x,76.0+turns.y*0.72-z)

func poly(points: Array,fill: String,edge := "#142336",width := 2.0) -> String:
	var coords: PackedStringArray = []
	for point in points:
		coords.append("%.2f,%.2f" % [point.x,point.y])
	return '<polygon points="%s" fill="%s" stroke="%s" stroke-width="%.2f" stroke-linejoin="round"/>' % [" ".join(coords),fill,edge,width]

func flat(points: Array,a: float,fill: String,edge := "#142336",z := 0.0,width := 2.0) -> String:
	var mapped: Array = []
	for point in points:
		mapped.append(p(point.x,point.y,a,z))
	return poly(mapped,fill,edge,width)

func stroke(from: Vector2,to: Vector2,color: String,width: float) -> String:
	return '<path d="M%.2f %.2fL%.2f %.2f" fill="none" stroke="%s" stroke-width="%.2f" stroke-linecap="round"/>' % [from.x,from.y,to.x,to.y,color,width]

func oval(at: Vector2,rx: float,ry: float,color: String,edge := "#142336",width := 2.0) -> String:
	return '<ellipse cx="%.2f" cy="%.2f" rx="%.2f" ry="%.2f" fill="%s" stroke="%s" stroke-width="%.2f"/>' % [at.x,at.y,rx,ry,color,edge,width]

func sprite(kind: String,a: float,frame: int,elite: bool,cell: int) -> String:
	var c := palette(kind,elite)
	var g: float = GESTURES[frame]
	var strike := frame in [5,6]
	var body := ""
	if kind in ["row","sail","schooner","brig","ghost_schooner","ghost_brig","fort_ship","breakwater_cutter"]:
		body = ship(kind,a,c,g,strike,frame)
	elif kind in ["fish","school","shark","ironback_shark","wake_eel"]:
		body = fish(kind,a,c,g,strike)
	elif kind in ["outpost","island_fort","port"]:
		body = fort(kind,a,c,g,strike)
	elif kind in ["bubble","monster"]:
		body = shell(a,c,g,strike)
	elif kind in ["scuttle_crab","inkspitter"]:
		body = limbs(kind,a,c,g,strike)
	elif kind in ["spirit","lantern_wraith","gull_skimmer"]:
		body = flying(kind,a,c,g,strike)
	else:
		body = hazard(kind,a,c,g,frame)
	if frame==9:
		body += stroke(p(13,0,a,24),p(24,0,a,31),c[3],2)
		body += stroke(p(13,0,a,24),p(28,0,a,23),"#fff2d0",2)
	return svg(body,cell)

func ship(kind: String,a: float,c: Array[String],g: float,strike: bool,frame: int) -> String:
	var lengths := {"row":23.0,"sail":28.0,"schooner":37.0,"brig":42.0,"ghost_schooner":37.0,"ghost_brig":42.0,"fort_ship":43.0,"breakwater_cutter":39.0}
	var length: float = lengths[kind]
	var beam := 11.0 if kind=="row" else 14.0
	var z := g*1.1
	var hull := [Vector2(-length,beam*0.61),Vector2(-length+7,beam),Vector2(length*0.61,beam),Vector2(length,0),Vector2(length*0.61,-beam),Vector2(-length+7,-beam),Vector2(-length,-beam*0.61)]
	var art := flat(hull,a,c[4],"#101a29",z-5,3)
	art += flat(hull,a,c[2],c[4],z-2,3)
	art += flat(hull,a,c[0],"#162333",z,2.5)
	art += flat([Vector2(-length+8,beam-5),Vector2(length*0.60,beam-5),Vector2(length-9,0),Vector2(length*0.60,-beam+5),Vector2(-length+8,-beam+5)],a,c[1],c[2],z+1,1)
	for x in range(int(-length)+12,int(length)-8,7):
		art += stroke(p(x,-beam+5,a,z+2),p(x,beam-5,a,z+2),c[0],0.9)
	art += stroke(p(-length+4,beam*.68,a,z+1),p(length*.65,beam*.85,a,z+1),c[3],1.5)
	if kind=="row":
		for side in [-1,1]:
			art += stroke(p(-8+g*5,side*5,a,z+4),p(6-g*9,side*(beam+14),a,z),c[4],4)
			art += stroke(p(-8+g*5,side*5,a,z+4),p(6-g*9,side*(beam+14),a,z),c[1],2)
			art += oval(p(6-g*9,side*(beam+14),a,z),4,2,c[0],c[4],1)
		art += oval(p(-7,0,a,7+z),5,4,c[2],c[4],1)
		art += oval(p(-7,0,a,13+z),4,4,c[3],c[4],1)
	elif kind=="fort_ship" or kind=="breakwater_cutter":
		art += flat([Vector2(-18,-8),Vector2(9,-8),Vector2(15,0),Vector2(9,8),Vector2(-18,8)],a,c[2],c[4],11,3)
		art += flat([Vector2(-14,-7),Vector2(8,-7),Vector2(12,0),Vector2(8,7),Vector2(-14,7)],a,c[0],c[4],15,2)
		art += stroke(p(9,0,a,12),p(35+g*3,0,a,12),c[4],6)
		art += stroke(p(9,0,a,13),p(35+g*3,0,a,13),c[1],2)
	else:
		var masts := 1 if kind=="sail" else (3 if kind.contains("brig") else 2)
		for mast in range(masts):
			var x := 2.0 if masts==1 else -length*0.53+mast*length*0.52
			var height := 38.0 if mast==0 else 30.0-float(mast)*3.0
			art += stroke(p(x,0,a,z+2),p(x,0,a,z+height),c[4],3.5)
			art += stroke(p(x,0,a,z+7),p(x,0,a,z+height-1),c[1],1.2)
			var cloth := [p(x,0,a,z+height-3),p(x-18,7+g*3,a,z+9),p(x-1,7+g*3,a,z+8)]
			art += poly(cloth,c[1],c[4],1.8)
			art += poly([cloth[0],p(x-9,3+g,a,z+11),cloth[2]],c[3],"none",0)
			art += poly([p(x,0,a,z+height),p(x-9,g*2,a,z+height+1),p(x-1,0,a,z+height-6)],c[0],c[4],1)
	if kind!="row":
		for port in range(1,3):
			for side in [-1,1]:
				art += oval(p(-16+port*12,side*beam,a,z-0.5),3.4,2.2,c[4],"none",0)
	if strike or frame==4:
		var flare := p(length*0.65,beam,a,z)
		art += oval(flare,6 if strike else 3,4 if strike else 2,"#ffd971","#c85a35",1.4)
	return art

func fish(kind: String,a: float,c: Array[String],g: float,strike: bool) -> String:
	var length := 32.0 if kind in ["shark","ironback_shark","wake_eel"] else 25.0
	var width := 8.0 if kind=="wake_eel" else 12.5
	var tail := g*9
	var art := flat([Vector2(-length,-3),Vector2(-length-12,-12+tail),Vector2(-length-8,tail),Vector2(-length-13,12+tail),Vector2(-length,4)],a,c[2],c[4],-1)
	art += flat([Vector2(-length,-4),Vector2(-length*.45,-width),Vector2(length*.52,-width),Vector2(length,0),Vector2(length*.52,width),Vector2(-length*.45,width),Vector2(-length,4)],a,c[0],c[4],3,2.6)
	art += flat([Vector2(-length*.8,-2),Vector2(-length*.40,-width+3),Vector2(length*.52,-width+3),Vector2(length*.84,-1),Vector2(5,1)],a,c[1],"none",5)
	art += flat([Vector2(-6,2),Vector2(-22,width+8+g*3),Vector2(10,width*.61)],a,c[2],c[4],4,1.3)
	art += poly([p(-13,0,a,6),p(-13,0,a,22),p(5,0,a,9)],c[1],c[4],1.4)
	if kind=="wake_eel" or kind=="ironback_shark":
		for x in range(-19,24,8):
			art += stroke(p(x,-width*.8,a,7),p(x+4,width*.5,a,5),c[2],2.5)
	if kind=="ironback_shark":
		art += flat([Vector2(8,-width+2),Vector2(length*.65,-width+3),Vector2(length,0),Vector2(length*.65,width-3),Vector2(8,width-2)],a,c[2],c[1],7,2)
		for x in [15,22]:
			art += oval(p(x,3,a,8),2,2,c[3],c[4],0.8)
	art += oval(p(length*.64,-width*.44,a,7),3,2.7,"#fff4c4",c[4],1)
	art += oval(p(length*.72,-width*.44,a,7),1.3,1.6,c[4],"none",0)
	if strike:
		art += stroke(p(length*.56,5,a,2),p(length*.89,0,a,3),"#fff4c4",2)
	return art

func fort(kind: String,a: float,c: Array[String],g: float,strike: bool) -> String:
	var at := p(0,0,a,g)
	var art := oval(at+Vector2(0,5),42,29,c[2],c[4],3)
	art += oval(at,40,26,c[0],c[3],2.5)
	if kind=="port":
		art += flat([Vector2(-34,-25),Vector2(34,-25),Vector2(34,25),Vector2(-34,25)],0,c[1],c[4],g+3,2)
	else:
		art += oval(at-Vector2(0,4),33,20,c[1],c[2],2)
	for x in [-19,0,19]:
		var post := at+Vector2(x,4+sin(x)*5)
		art += poly([post+Vector2(-8,3),post+Vector2(-8,-11),post+Vector2(8,-11),post+Vector2(8,3)],c[2],c[4],2)
		art += poly([post+Vector2(-10,-11),post+Vector2(0,-20),post+Vector2(10,-11)],c[0],c[4],2)
		if strike: art += oval(post+Vector2(0,-4),3,2,c[3],"none",0)
	return art

func shell(a: float,c: Array[String],g: float,strike: bool) -> String:
	var at := p(0,0,a,4+g*3)
	var art := oval(at+Vector2(0,9),26,17,c[4],"none",0)
	for pos in [Vector2(-18,-13),Vector2(-18,13),Vector2(15,-17),Vector2(15,17)]:
		art += poly([p(pos.x,pos.y*.43,a,6),p(pos.x+g*8,pos.y*1.65,a,2),p(pos.x+12,pos.y*.95,a,3)],c[2],c[4],2)
	art += oval(p(25+g*4,0,a,7),11,8,c[0],c[4],2.5)
	art += oval(at,25,17,c[2],c[4],2.5)
	art += oval(at-Vector2(1,5),21,13,c[0],c[1],2)
	for x in [-13,0,13]:
		art += oval(at+Vector2(x,-5),5,4,c[1],c[2],1)
	art += oval(p(29+g*4,-4,a,10),2.4,2.3,c[3],c[4],1)
	if strike: art += oval(at+Vector2(26,10),5,3,"none",c[3],2)
	return art

func limbs(kind: String,a: float,c: Array[String],g: float,strike: bool) -> String:
	var art := ""
	var crab := kind=="scuttle_crab"
	for side in [-1,1]:
		for leg in range(3):
			var x := -20+leg*15
			var bend := p(x-4,side*(25+g*5),a,0)
			art += stroke(p(x,side*10,a,3),bend,c[4],7)
			art += stroke(p(x,side*10,a,4),bend,c[0],4.4)
			art += stroke(bend,p(x+10,side*(31-g*4),a,-1),c[1],2.6)
		if crab:
			var claw := p(22+g*9,side*20,a,5+maxf(0,-g)*10)
			art += stroke(p(12,side*8,a,6),claw,c[4],10)
			art += oval(claw,12,7,c[0],c[4],2)
			art += poly([claw,claw+Vector2.from_angle(a)*16,claw+Vector2(1,-6)],c[1],c[4],1.8)
	art += oval(p(0,0,a,5),23,15,c[2],c[4],3)
	art += oval(p(0,0,a,10),20,12,c[0],c[3],2)
	for side in [-1,1]:
		art += oval(p(13,side*7,a,14),3,3,c[3],c[4],1.5)
	if not crab:
		art += oval(p(15,0,a,7),8,6 if strike else 3,c[4],c[1],2)
		for x in [0,6,12]:
			art += oval(p(x,4,a,13),2.6,1.8,c[1],c[2],0.8)
	return art

func flying(kind: String,a: float,c: Array[String],g: float,strike: bool) -> String:
	var z := 14.0+g*3
	var at := p(0,0,a,z)
	var art := oval(Vector2(64,84),24,8,"#203b59","none",0)
	if kind=="gull_skimmer":
		for side in [-1,1]:
			art += poly([p(7,side*4,a,z),p(-10,side*(23+g*8),a,z+4+g*9),p(-34,side*(31+g*5),a,z-1+g*6),p(-15,side*13,a,z),p(-2,side*6,a,z-3)],c[1],c[4],2.5)
			art += stroke(p(-24,side*22,a,z+g*7),p(-8,side*11,a,z+1),c[0],2)
		art += flat([Vector2(-22,-6),Vector2(-23,7),Vector2(23,0)],a,c[3],c[4],z,2)
		art += oval(p(17,0,a,z+3),8,5,c[3],c[4],2)
		art += poly([p(22,-3,a,z+2),p(33,0,a,z),p(22,3,a,z+2)],"#df9851",c[4],1.5)
		art += oval(p(19,-2,a,z+5),1.8,1.8,c[4],"none",0)
		return art
	art += poly([at+Vector2(-14,15),at+Vector2(-8,-10),at+Vector2(0,-24),at+Vector2(14,-15),at+Vector2(15,4),at+Vector2(9,20),at+Vector2(-8+g*7,35),at+Vector2(1,14),at+Vector2(-17,22)],c[2],c[4],2.6)
	art += poly([at+Vector2(-11,1),at+Vector2(-8,-12),at+Vector2(3,-21),at+Vector2(13,-12),at+Vector2(12,0),at+Vector2(0,9)],c[0],c[1],2)
	art += oval(at+Vector2(4,-5),9,8,c[4],c[2],1.5)
	var eye_shift := cos(a)*2.0
	for x in [0,7]: art += oval(at+Vector2(x+eye_shift,-7),2.2,3.2,c[3],"none",0)
	if kind=="lantern_wraith":
		var lamp := p(16,-12,a,9+g*6)
		art += stroke(at+Vector2(10,3),lamp,c[1],3)
		art += oval(lamp,8,10,c[3],c[4],3)
		art += oval(lamp,4,6,"#ffe988",c[2],1)
	return art

func hazard(kind: String,a: float,c: Array[String],g: float,frame: int) -> String:
	var at := p(0,0,a)
	var art := ""
	if kind.begins_with("wave_"):
		var h := 23.0+g*7
		art += poly([p(-31,-7,a,-3),p(-8,-23,a,1),p(15,-15,a,h),p(31,-2,a,h+2),p(19,16,a,h-9),p(-6,24,a,1),p(-28,15,a,0)],c[2],c[4],2.5)
		art += poly([p(-19,-12,a,3),p(8,-18,a,h-4),p(28,-2,a,h+1),p(23,8,a,h-3),p(12,13,a,h-8),p(-2,3,a,6)],c[0],c[1],2)
		for spot in [Vector2(-23,-16),Vector2(10,-22),Vector2(30,11)]:
			art += oval(p(spot.x,spot.y,a,h*.7),4+g*2,2,c[3],"none",0)
	elif kind=="trap" or kind=="kraken":
		art += oval(at,26,13,"none",c[2],2)
		for k in range(7):
			var bubble := at+Vector2.from_angle(k*TAU/7.0)*Vector2(25.0,12.0)
			art += oval(bubble-Vector2(0,g*4),3.5,3.5,"none",c[1],1.5)
		if frame>=3:
			var reach := 31.0+(g+1.0)*12.0
			art += poly([p(-16,9,a,-1),p(-18,-8,a,10),p(0,-2,a,reach*.68),p(18,2,a,reach),p(22,8,a,reach*.75),p(9,8,a,reach*.52),p(10,12,a,2)],c[0],c[4],2.5)
			for k in range(4):
				art += oval(p(-4+k*5,4,a,reach*.32+k*4),3,2.3,c[1],c[2],1)
	elif kind=="undertow_buoy":
		art += oval(at+Vector2(0,7),23,10,"none",c[1],2)
		art += oval(at,14,18+g*3,c[2],c[4],3)
		art += oval(at-Vector2(0,8),12,14,c[0],c[4],2)
		art += stroke(at+Vector2(-10,-7),at+Vector2(10,-7),c[3],5)
		art += stroke(at-Vector2(0,18),at-Vector2(0,30),c[4],3)
		art += oval(at-Vector2(0,29),6,6,c[1],c[4],2)
	else:
		for k in range(5):
			var arm := Vector2.from_angle(k*TAU/5.0)
			art += stroke(at+arm*9,at+arm*(27+g*3),c[2],7)
			art += oval(at+arm*(27+g*3),3,3,c[1],c[4],1)
		art += oval(at-Vector2(0,8),23,17,c[2],c[4],3)
		art += oval(at-Vector2(0,9),18,13,c[1],c[0],2.5)
		var iris := at-Vector2(0,9)+Vector2.from_angle(a)*5
		art += oval(iris,7 if frame<5 else 10,9,c[0],c[4],1.5)
		art += oval(iris,2.5,7,c[4],"none",0)
		art += oval(iris-Vector2(3,4),2.6,2.6,c[3],"none",0)
	return art

