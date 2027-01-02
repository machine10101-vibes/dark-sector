extends "res://ui/instrument.gd"

## Every bed, pen and vault slot stays in the same row as its matching crop.
const P := preload("res://claims/pocket.gd")
enum { CORE, BEDS, PENS, VAULT }
const PAGES := ["Core","Beds","Pens","Vault"]
const TINT := [ICE,MINT,AMBER,Color("ceb0ff")]
var page := CORE
var tabs: Array[Button] = []
var keys: Array[Button] = []
var lines := []
var note := ""
var flash := ""
var until := 0
var delay := 0.
var available := 0
var pressed := {}


func _ready() -> void:
	close = _button("Close",close_requested.emit)
	for i in 4:
		var tab := _button(PAGES[i],browse.bind(i))
		tab.toggle_mode = true
		var lit := StyleBoxFlat.new()
		lit.bg_color = Color(TINT[i],.17)
		lit.border_color = TINT[i]
		lit.border_width_bottom = 3
		for state in ["pressed","hover_pressed"]:
			tab.add_theme_stylebox_override(state,lit)
			tab.add_theme_color_override("font_"+state+"_color",TINT[i])
		tabs.append(tab)
	for i in 10:
		var b := _button("",_press.bind(i))
		for state in ["normal","pressed","disabled","hover"]:
			var style := b.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			style.content_margin_top = 3
			style.content_margin_bottom = 3
			style.content_margin_left = 4
			style.content_margin_right = 4
			b.add_theme_stylebox_override(state,style)
		b.button_down.connect(_remember.bind(i))
		b.button_up.connect(_forget.call_deferred.bind(i))
		keys.append(b)


func _row(i: int) -> Rect2:
	return Rect2(0,147+i*133,576,126) if tall else Rect2(0,95+i*62,576,57)


func sharpen(k: float) -> void:
	unit = k
	_place(close,Rect2(482,0,94,60 if tall else 39))
	for i in 4:
		_place(tabs[i],Rect2(i*146,72 if tall else 47,138,60 if tall else 39))
		for j in 2:
			var y := _row(i).position.y
			var frame := Rect2(101+235*j,y+63,227,55) if tall else Rect2(340+117*j,y+9,111,39)
			_place(keys[i*2+j],frame)
			keys[i*2+j].add_theme_font_size_override("font_size",roundi((22 if tall else 17)*unit))
	for j in 2:
		_place(keys[8+j],Rect2(292*j,741 if tall else 374,284,64 if tall else 42))
	queue_redraw()


func open() -> void:
	var c: Dictionary = Game.sim.claim
	browse(CORE if c.frozen or not c.dome else PENS if _urgent() else BEDS)


func browse(index: int) -> void:
	page = posmod(index,4)
	flash = ""
	for i in 4:
		tabs[i].set_pressed_no_signal(page==i)
	refresh()


func _process(dt: float) -> void:
	if not is_visible_in_tree() or Game.sim==null:
		return
	delay -= dt
	if delay<=0:
		refresh()


func _urgent() -> int:
	var danger := 0
	for i in 4:
		danger += int(P.due(Game.sim,i))
	return danger


func _key(i: int, op: String, caption: String, enabled: bool) -> void:
	var b := keys[i]
	b.visible = caption!=""
	b.text = caption
	b.disabled = not enabled
	b.set_meta("operation",op)
	b.accessibility_name = (lines[i/2].label+"   " if i<8 else "")+caption
	b.add_theme_color_override("font_color",TINT[page])


# A pen can change from Feed to Stock while a finger is down.
func _remember(i: int) -> void:
	pressed[i] = [keys[i].get_meta("operation"),keys[i].text]


func _forget(i: int) -> void:
	pressed.erase(i)


func _press(i: int) -> void:
	if Game.paused or not is_visible_in_tree() or not Game.sim.player.alive:
		return
	var b := keys[i]
	var op: String = b.get_meta("operation")
	var caption := b.text
	refresh()
	if pressed.has(i) and pressed[i]!=[op,caption]:
		return
	if b.disabled or not b.visible or op!=b.get_meta("operation") or caption!=b.text:
		return
	if op in ["beds","pens","vault"]:
		browse({"beds":BEDS,"pens":PENS,"vault":VAULT}[op])
		return
	var result := P.act(Game.sim,op)
	if not result.is_empty():
		flash = result if result.length()<47 else result.get_slice(".",0)+"."
		until = Time.get_ticks_msec()+1800
	refresh()


func _line(id: String, label: String, detail: String, badge: String, color: Color, fill := -1.) -> void:
	lines.append({"id":id,"label":label,"detail":detail,"badge":badge,"color":color,"fill":fill})


func refresh() -> void:
	var sim = Game.sim
	if sim==null: return
	delay = .12
	var c: Dictionary = sim.claim
	var cfg: Dictionary = sim.defs.claim
	available = P.free_slots(sim)
	var gates := P.availability(sim,available)
	lines.clear()
	var urgent := _urgent() if not c.frozen else 0
	tabs[PENS].text = "Pens   ! %d" % urgent if urgent else "Pens"
	tabs[PENS].add_theme_color_override("font_color",RED if urgent else PALE)
	var ready := 0
	for id in P.BEDS:
		ready += int(c[id].ready)
	tabs[BEDS].text = "Beds   %d" % ready if ready and not c.frozen else "Beds"
	if page==CORE:
		_core(c,cfg,gates)
	else:
		for i in 4:
			var crop: Dictionary = cfg[P.BEDS[i]]
			var bed: Dictionary = c[P.BEDS[i]]
			var held := int(sim.player.cargo.get(crop.yield_id,0))
			match page:
				BEDS:
					var left := maxf(0.,crop.grow_seconds-bed.growth)
					var status := "Open" if bed.id=="" else "Ready" if bed.ready else "%.1f s" % maxf(.1,left)
					_line(crop.id,crop.name,crop.climate.capitalize()+"   /   %d held" % held,status,MINT if bed.ready else DIM,bed.growth/crop.grow_seconds)
					_key(2*i,P.SOW[i],"Sow",gates[P.SOW[i]])
					_key(2*i+1,P.REAP[i],"Harvest",gates[P.REAP[i]])
				PENS:
					_pen(i,held,crop.name,gates)
				VAULT:
					var count := P.stored(c,i)
					_line(crop.id,crop.name,"%d aboard   /   %s" % [held,cfg[P.PENS[i]].name],"%d kept" % count,TINT[VAULT])
					_key(2*i,P.STORE[i],"Store 1",gates[P.STORE[i]])
					_key(2*i+1,P.TAKE[i],"Take 1",gates[P.TAKE[i]])
		var sow := P.batch_size(sim,gates,"sow_all")
		var gather := P.batch_size(sim,gates,"harvest_all",available)
		var meals := P.batch_size(sim,gates,"feed_due")
		match page:
			BEDS:
				note = "Beds regrow after harvest." if c.dome else "Raise the ash dome on the Core tab."
				_key(8,"sow_all","Sow empty   /   %d" % sow,sow>0)
				_key(9,"harvest_all","Harvest   /   %d" % gather,gather>0)
			PENS:
				note = "Time to starvation   /   Auto feeds from beds, then vault."
				if not c.dome: note = "Raise the ash dome on the Core tab."
				_key(8,"vault","View food vault",true)
				_key(9,"feed_due","Feed urgent   /   %d" % meals,meals>0)
			VAULT:
				note = "Stored food survives a core freeze."
				_key(8,"beds","Go to beds",true)
				_key(9,"pens","Go to pens",true)
	if Time.get_ticks_msec()<until and flash!="":
		note = flash
	if page in [VAULT,BEDS] and available==0:
		var reserved := PlasmaHarvest.pending_output(sim)
		note = "Hold full   /   Production reserves %d %s" % [reserved,"slot" if reserved==1 else "slots"] if reserved else "Hold full   /   Make room before taking food"
	if c.frozen and page!=VAULT:
		note = "Frozen   /   Restore the core inside Hollow Latch."
	if not sim.player.alive:
		for b in keys: b.disabled = true
	queue_redraw()


func _pen(i: int, held: int, food: String, gates: Dictionary) -> void:
	var sim = Game.sim
	var c: Dictionary = sim.claim
	var spec: Dictionary = sim.defs.claim[P.PENS[i]]
	var animal: Dictionary = c[P.PENS[i]]
	var ripe: bool = c[P.BEDS[i]].ready
	var remaining := maxf(0.,spec.hunger_seconds-animal.hunger)
	var badge := "%.1f s" % maxf(.1,remaining) if animal.alive else "Lost" if animal.id!="" else "Empty"
	var detail := "%s   /   %d held" % [food,held] if animal.alive else "Stock   /   1 cinder ore"
	if animal.alive and ripe and held==0: detail = food+"   /   ripe"
	_line(spec.id,spec.name,detail,badge,RED if P.due(sim,i) else AMBER,remaining/spec.hunger_seconds if animal.alive else -1.)
	var op: String = P.FEED[i] if animal.alive else P.STOCK[i]
	var label := "Stock" if not animal.alive else "From bed" if held==0 and ripe else "Feed"
	_key(i*2,op,label,gates[op] and (not animal.alive or animal.hunger>=.5))
	_key(i*2+1,P.AUTO[i],"Auto on" if c.feeders[P.PENS[i]] else "Auto off",gates[P.AUTO[i]])


func _core(c: Dictionary, cfg: Dictionary, gates: Dictionary) -> void:
	var sim = Game.sim
	var cargo: Dictionary = sim.player.cargo
	var local := P.in_pocket(sim)
	var has: bool = cargo.get(cfg.core.cargo_id,0)>0
	var count := P.patch_count(sim)
	var state := "Frozen" if c.frozen else "Active" if c.core else "Open"
	_line("claim_core","Claim Core","%d ore   /   %d cores" % [cargo.get("cinder_ore",0),int(has)],state,RED if c.frozen else ICE)
	var op := "restore_core" if gates.restore_core else "plant"
	_key(0,"print_core","Print   ·  2 ore",gates.print_core)
	_key(1,op,"Wake · 2 ore" if gates.restore_core else "Plant",gates[op])
	var ids := ["dome","ash_lamp","sentinel"]
	var names := ["Ash dome","Lamp ward","Stake turret"]
	var costs := ["1 cinder ore","1 lamp lichen","1 salvage part"]
	var hints := ["Four climate beds","38% less core damage","%d m range" % cfg.defense.range]
	var status := [c.dome,c.defense.ward,c.defense.online]
	for i in 3:
		var task: String = ["dome","ward","turret"][i]
		var feature: String = hints[i] if status[i] else costs[i]
		var badge := "Online" if status[i] else "Open"
		if i==2 and status[i] and c.defense.cooldown>0:
			badge = "%.1f s" % c.defense.cooldown
		_line(ids[i],names[i],feature,badge,MINT if status[i] else DIM)
		_key(2+i*2,"","",false)
		_key(3+i*2,task,"Built" if status[i] else ["Raise","Light","Install"][i],gates[task])
	_key(8,"patch","Patch   /   +%d" % mini(cfg.patch.restore,ceili(cfg.integrity_max-c.integrity)),gates.patch)
	_key(9,"patch_all","Repair   /   %d billets" % count if count>1 else "Repair all",gates.patch_all)
	note = "Patch costs 1 alloy billet   /   %d aboard" % cargo.get("alloy_billet",0)
	if not c.core:
		note = "Plant the core inside Hollow Latch." if has else "Print a core with 2 cinder ore."
	elif not c.dome:
		note = "Raise the dome to tend beds and pens."
	if not local and not c.core: note = "Travel to Hollow Latch to plant your core."


func _draw() -> void:
	if lines.size()!=4 or Game.sim==null: return
	var c: Dictionary = Game.sim.claim
	var maximum := int(Game.sim.defs.claim.integrity_max)
	var danger: bool = c.frozen or (c.core and c.integrity<maximum*.4)
	var ink := RED if danger else MINT
	var y := 36 if tall else 24
	draw_rect(Rect2(-16,-14,608,size.y+28),Color("050f1cfc"))
	_text(0,y,"HOLLOW LATCH",20 if tall else 19,PALE,212,HORIZONTAL_ALIGNMENT_LEFT,true)
	_text(213,y,"Core   %d / %d" % [c.integrity,maximum],21 if tall else 18,ink,127)
	_meter(Rect2(213,y+6,114,5),c.integrity/maximum,ink,10)
	_text(340,y,"%d free" % available,22 if tall else 18,ICE,127,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 4:
		var row := _row(i)
		var data: Dictionary = lines[i]
		var top := row.position.y
		var tone: Color = data.color
		draw_rect(row,Color("0d2436") if i%2==0 else Color("0a1d2e"))
		draw_rect(Rect2(0,top,3,row.size.y),tone)
		var side := 88 if tall else 51
		_art(SectorArt.texture(data.id),Rect2(7,top+(row.size.y-side)*.5,side,side),tone)
		var x := 101 if tall else 64
		var base := top+(26 if tall else 23)
		var badge: String = "Paused" if c.frozen and (page in [BEDS,PENS] or (page==CORE and i>0)) else data.badge
		_text(x,base,data.label,24 if tall else 19,PALE,290 if tall else 171)
		_text(397 if tall else 230,base,badge,22 if tall else 18,tone,162 if tall else 96,HORIZONTAL_ALIGNMENT_RIGHT)
		_text(x,base+(25 if tall else 21),data.detail,20 if tall else 16,DIM,448 if tall else 265)
		if data.fill>=0.:
			_meter(Rect2(405 if tall else 242,base+9,154 if tall else 84,5),data.fill,tone,10)
	_text(2,713 if tall else 361,note,20 if tall else 17,AMBER if c.frozen else DIM,572,HORIZONTAL_ALIGNMENT_CENTER)
