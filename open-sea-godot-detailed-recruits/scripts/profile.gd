extends RefCounted

const Catalog = preload("res://scripts/catalog.gd")
const SAVE = "user://open_sea_v1.save"
const BACKUP = "user://open_sea_v1.backup"
const TEMP = "user://open_sea_v1.tmp"
const CREW_NAMES = ["Mara","Finn","Lark","Inez","Orin","Nell","Bex","Tamsin","Pike","Juno","Vale","Avery"]
const HULL_POST = -1
const MOUNT_ZONES = ["Bow","Starboard","Stern","Port","Mast","Shipwheel"]
const SIDE_BY_ZONE = {"Bow":0,"Starboard":1,"Stern":2,"Port":-1}
const TAVERN_SEATS = 3
const TAVERN_NAMES = ["Ash","Bea","Cora","Dax","Eli","Faye","Gale","Hale","Ida","Kit","Lux","Milo","Nova","Reed","Sol","Wren"]
var data: Dictionary
var tavern_rng := RandomNumberGenerator.new()

func _init():
	data = {
		"points":0, "slots":4, "next_id":4, "endless":false,
		"hull_level":0, "legacy_hull":0.0, "legacy_armor":0.0,
		"global_levels":{}, "training_levels":{}, "roster":[], "next_crew_id":1,
		"tavern_offers":[], "next_offer_id":1,
		"captain":{"name":"Captain","vessel":"The Sloop","type":"balanced"},
		"inventory":[
			{"id":1,"type":"sail","level":1,"mounted":true,"crew":1,"side":0},
			{"id":2,"type":"cannon","level":1,"mounted":true,"crew":1,"side":-1},
			{"id":3,"type":"cannon","level":1,"mounted":true,"crew":0,"side":1}
		],
		"settings":{"auto_fire":true,"water":true,"sound":true,"volume":0.55},
		"seen":{}, "powerup_log":{}, "card_log":{}, "best_level":0, "best_time":0.0, "resume":{}
	}
	var had_roster := false
	for path in [SAVE,BACKUP]:
		var file = FileAccess.open(path,FileAccess.READ)
		if file == null:
			continue
		var incoming = file.get_var(false)
		if incoming is Dictionary and incoming.has("inventory") and incoming.has("settings"):
			data.merge(incoming,true)
			had_roster = incoming.has("roster")
			break
	migrate_shipyard(had_roster)
	migrate_deck_slots()
	for module in data.inventory:
		module.zone = module_zone(module)
	tavern_rng.randomize()
	if data.tavern_offers.size()!=TAVERN_SEATS:
		refresh_tavern()

func migrate_shipyard(had_roster: bool):
	if not had_roster:
		for module in data.inventory:
			if not module.mounted:
				continue
			var post: int = HULL_POST if module.type=="armor" else module.id
			for index in range(int(module.get("crew",0))):
				add_crew("Common","general",post)
		for index in range(data.roster.size(),int(data.get("crew",2))):
			add_crew("Common","general",0)
	for module in data.inventory:
		module.erase("crew")
		if module.type=="armor":
			var grade: int = module.level
			data.legacy_hull += 24+8*(grade-1)
			data.legacy_armor += 1.0+0.5*(grade-1)
			for member in data.roster:
				if member.post==module.id:
					member.post=0
	data.inventory = data.inventory.filter(func(module): return module.type!="armor")
	data.erase("crew")

func migrate_deck_slots():
	var occupied := {}
	var unmapped: Array = []
	for module in data.inventory:
		var slot_id: int = module.get("slot_id",-1)
		if not module.mounted:
			module.slot_id=-1
		elif slot_id<0 or slot_id>=data.slots or occupied.has(slot_id):
			unmapped.append(module)
		else:
			occupied[slot_id]=true
	var open_slot := 0
	for module in unmapped:
		while occupied.has(open_slot):
			open_slot+=1
		module.slot_id=open_slot
		occupied[open_slot]=true

func flush() -> bool:
	var file = FileAccess.open(TEMP,FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(data)
	file.flush()
	if file.get_error() != OK:
		file.close()
		return false
	file.close()
	var target = ProjectSettings.globalize_path(SAVE)
	var backup = ProjectSettings.globalize_path(BACKUP)
	var temp = ProjectSettings.globalize_path(TEMP)
	if FileAccess.file_exists(SAVE):
		if FileAccess.file_exists(BACKUP):
			DirAccess.remove_absolute(backup)
		if DirAccess.rename_absolute(target,backup) != OK:
			return false
	return DirAccess.rename_absolute(temp,target) == OK

func mounted() -> Array:
	var modules: Array = []
	for module in data.inventory:
		if module.mounted:
			modules.append(module)
	return modules

func assigned() -> int:
	var count := 0
	for member in data.roster:
		count += int(member.post!=0)
	return count

func crew_capacity() -> int:
	return int(data.slots)*2

func crew_at(post: int) -> Array:
	return data.roster.filter(func(member): return member.post==post)

func post_type(post: int) -> String:
	if post==HULL_POST:
		return "hull"
	for module in data.inventory:
		if module.id==post and module.mounted:
			return module.type
	return ""

func set_crew_post(member: Dictionary, post: int) -> bool:
	if not data.roster.has(member):
		return false
	if post!=0 and (post_type(post).is_empty() or (member.post!=post and crew_at(post).size()>=2)):
		return false
	member.post=post
	flush()
	return true

func add_crew(rarity: String, specialty: String, post: int, recruit_name := "", portrait := -1):
	var crew_id: int = data.next_crew_id
	var given: String = CREW_NAMES[(crew_id-1)%CREW_NAMES.size()]
	var full_name := given if crew_id<=CREW_NAMES.size() else given+" "+str(crew_id)
	data.roster.append({"id":crew_id,"name":full_name if recruit_name.is_empty() else recruit_name,
		"rarity":rarity,"specialty":specialty,"level":1,"post":post,
		"portrait":portrait if portrait>=0 else posmod(crew_id-1,TAVERN_SEATS)})
	data.next_crew_id += 1

func recruit(rarity: String, specialty: String) -> bool:
	if data.roster.size()>=crew_capacity() or not Catalog.CREW_RARITY.has(rarity) or not Catalog.CREW_SPECIALTIES.has(specialty):
		return false
	if not spend(Catalog.CREW_RARITY[rarity].cost):
		return false
	add_crew(rarity,specialty,0)
	flush()
	return true

func refresh_tavern():
	data.tavern_offers=[]
	for seat in range(TAVERN_SEATS):
		data.tavern_offers.append(make_tavern_offer())

func make_tavern_offer() -> Dictionary:
	var rarity := "Common"
	var roll := tavern_rng.randf()
	if roll<0.03: rarity="Legendary"
	elif roll<0.10: rarity="Epic"
	elif roll<0.25: rarity="Rare"
	elif roll<0.54: rarity="Uncommon"
	var types := Catalog.CREW_SPECIALTIES.keys()
	var offer_id: int = data.next_offer_id
	data.next_offer_id+=1
	var given: String=TAVERN_NAMES[(offer_id-1)%TAVERN_NAMES.size()]
	return {"id":offer_id,"name":given,"rarity":rarity,"specialty":types[tavern_rng.randi_range(0,types.size()-1)],
		"cost":Catalog.CREW_RARITY[rarity].cost,"pose":"drink" if tavern_rng.randf()<0.5 else "cards",
		"skin":tavern_rng.randi_range(0,3),"coat":tavern_rng.randi_range(0,4)}

func tavern_portraits() -> PackedInt32Array:
	var available := range(TAVERN_SEATS)
	var portraits := PackedInt32Array()
	for offer in data.tavern_offers:
		portraits.append(available.pop_at(posmod(int(offer.id)-1,available.size())))
	return portraits

func hire_from_tavern(offer_id: int) -> bool:
	if data.roster.size()>=crew_capacity():
		return false
	for seat in range(data.tavern_offers.size()):
		var offer: Dictionary=data.tavern_offers[seat]
		if offer.id!=offer_id:
			continue
		if not spend(offer.cost):
			return false
		add_crew(offer.rarity,offer.specialty,0,offer.name,tavern_portraits()[seat])
		data.tavern_offers[seat]=make_tavern_offer()
		flush()
		return true
	return false

func fire_crew(member: Dictionary):
	data.roster.erase(member)
	flush()

func crew_upgrade_cost(member: Dictionary) -> int:
	return ceili(Catalog.CREW_RARITY[member.rarity].cost*0.7)+15*(int(member.level)-1)

func upgrade_crew(member: Dictionary) -> bool:
	if not data.roster.has(member) or not spend(crew_upgrade_cost(member)):
		return false
	member.level+=1
	flush()
	return true

func crew_efficiency(member: Dictionary, station := "") -> float:
	var base: float = Catalog.CREW_RARITY[member.rarity].efficiency
	base *= 1.0+0.10*(int(member.level)-1)
	if not station.is_empty():
		if member.specialty==station:
			base *= 1.25
		base *= 1.0+0.10*training_level(station)
	return base

func station_efficiency(post: int, station: String) -> float:
	var total := 0.0
	for member in crew_at(post):
		total += crew_efficiency(member,station)
	return total

func training_level(station: String) -> int:
	return int(data.training_levels.get(station,0))

func train_station(station: String) -> bool:
	if not Catalog.STATIONS.has(station) or not spend(training_price(station)):
		return false
	data.training_levels[station] = training_level(station)+1
	flush()
	return true

func training_price(station: String) -> int:
	return 50+35*training_level(station)

func global_level(upgrade: String) -> int:
	return int(data.global_levels.get(upgrade,0))

func global_price(upgrade: String) -> int:
	return int(Catalog.GLOBAL_UPGRADES[upgrade].cost)+(0 if upgrade=="lucky_coin" else 40*global_level(upgrade))

func buy_global(upgrade: String) -> bool:
	if not Catalog.GLOBAL_UPGRADES.has(upgrade):
		return false
	var price := global_price(upgrade)
	if not spend(price):
		return false
	var rank := global_level(upgrade)
	data.global_levels[upgrade] = rank+1
	if flush():
		return true
	data.global_levels[upgrade] = rank
	data.points += price
	return false

func hull_reinforce_price() -> int:
	return 55+33*int(data.hull_level)

func reinforce_hull() -> bool:
	if not spend(hull_reinforce_price()):
		return false
	data.hull_level+=1
	flush()
	return true

func hull_expand_price() -> int:
	return 150+90*(int(data.slots)-4)

func expand_deck() -> bool:
	if not spend(hull_expand_price()):
		return false
	data.slots+=1
	flush()
	return true

static func zone_from_side(side: int) -> String:
	for zone in SIDE_BY_ZONE:
		if SIDE_BY_ZONE[zone]==side:
			return zone
	return "Bow"

static func module_zone(module: Dictionary) -> String:
	var zone: String = module.get("zone","")
	if zone in MOUNT_ZONES:
		return zone
	match module.type:
		"sail": return "Mast"
		"rudder": return "Shipwheel"
	return zone_from_side(module.get("side",0))

func modules_in_zone(zone: String) -> Array:
	return mounted().filter(func(module): return module.zone==zone)

func open_deck_slots() -> int:
	return maxi(0,int(data.slots)-mounted().size())

func fit_in_zone(zone: String, module: Dictionary, replacement: Dictionary, crew_ids: Array) -> bool:
	if zone not in MOUNT_ZONES or not data.inventory.has(module):
		return false
	if not replacement.is_empty():
		if not data.inventory.has(replacement) or not replacement.mounted or replacement.zone!=zone or replacement.id==module.id:
			return false
		return fit_slot(replacement.slot_id,module,crew_ids,zone)
	if module.mounted:
		return fit_slot(module.slot_id,module,crew_ids,zone)
	for slot_id in range(data.slots):
		if module_in_slot(slot_id).is_empty():
			return fit_slot(slot_id,module,crew_ids,zone)
	return false

func set_module_zone(module: Dictionary, zone: String):
	module.zone=zone
	module.side=SIDE_BY_ZONE.get(zone,module.get("side",0))

func equip(module: Dictionary, mounted_now: bool) -> bool:
	if not data.inventory.has(module):
		return false
	if not mounted_now:
		stow_module(module)
		flush()
		return true
	if module.mounted:
		return true
	for slot_id in range(data.slots):
		if module_in_slot(slot_id).is_empty():
			return fit_slot(slot_id,module)
	return false

func module_in_slot(slot_id: int) -> Dictionary:
	for module in data.inventory:
		if module.mounted and module.slot_id==slot_id:
			return module
	return {}

func stow_module(module: Dictionary):
	module.mounted=false
	module.slot_id=-1
	for member in crew_at(module.id):
		member.post=0

func fit_slot(slot_id: int, module: Dictionary, crew_ids: Array = [], zone := "") -> bool:
	if slot_id<0 or slot_id>=data.slots or not data.inventory.has(module):
		return false
	var previous := module_in_slot(slot_id)
	if not previous.is_empty() and previous.id!=module.id:
		if module.mounted:
			previous.slot_id=module.slot_id
			if not zone.is_empty():
				set_module_zone(previous,module.zone)
		else:
			stow_module(previous)
	module.mounted=true
	module.slot_id=slot_id
	if not zone.is_empty():
		set_module_zone(module,zone)
	var berths := 2-crew_at(module.id).size()
	for member in data.roster:
		if berths<=0:
			break
		if member.post==0 and member.id in crew_ids:
			member.post=module.id
			berths-=1
	flush()
	return true

func module_upgrade_price(module: Dictionary) -> int:
	return ceili(Catalog.MODULES[module.type].cost*0.65*module.level)

func upgrade_module(module: Dictionary) -> bool:
	if not data.inventory.has(module) or not spend(module_upgrade_price(module)):
		return false
	module.level+=1
	flush()
	return true

func save_captain(captain_name: String, vessel_name: String, kind: String):
	var clean_captain := captain_name.strip_edges().left(32)
	var clean_vessel := vessel_name.strip_edges().left(32)
	data.captain = {"name":"Captain" if clean_captain.is_empty() else clean_captain,
		"vessel":"The Sloop" if clean_vessel.is_empty() else clean_vessel,
		"type":kind if Catalog.CAPTAINS.has(kind) else "balanced"}
	flush()

func outfit() -> Array:
	var modules: Array = mounted().duplicate(true)
	for module in modules:
		module.efficiency=station_efficiency(module.id,module.type)
	return modules

func voyage_bonuses() -> Dictionary:
	var hull_crew := station_efficiency(HULL_POST,"hull")
	return {"globals":data.global_levels.duplicate(), "captain":data.captain.duplicate(),
		"hull_add":data.legacy_hull+16.0*data.hull_level+8.0*hull_crew,
		"armor_add":data.legacy_armor+0.5*data.hull_level+0.25*hull_crew}

func spend(amount: int) -> bool:
	if data.points < amount:
		return false
	data.points -= amount
	return true

func buy_module(kind: String) -> bool:
	if not Catalog.MODULES.has(kind) or not spend(Catalog.MODULES[kind].cost):
		return false
	var side := 0
	if kind in ["cannon","harpoon","mortar"]:
		side = 0 if kind == "harpoon" else 1
	var module := {"id":data.next_id,"type":kind,"level":1,"mounted":false,"side":side,"slot_id":-1}
	module.zone=module_zone(module)
	data.inventory.append(module)
	data.next_id += 1
	flush()
	return true

func record_card(kind: String, rank: int, level: int):
	var record: Dictionary = data.card_log.get(kind,{"rank":0,"level":0})
	record.rank = maxi(record.rank,rank)
	record.level = maxi(record.level,level)
	data.card_log[kind] = record

func observe(enemy: String, elite: bool):
	var id = enemy + ("_elite" if elite else "")
	data.seen[id] = true
