extends RefCounted
## Isolated models for the field guide. No campaign, input or simulation state.
const Parts := preload("res://surface/parts.gd")
const Pilot := preload("res://surface/suit.gd")
const Sortie := preload("res://surface/sortie.gd")
const Model := preload("res://world/penetration.gd")
const Fauna := preload("res://surface/creature.gd")
const Deck := preload("res://world/deck_gun.gd")
const REPLICAS := {"ember_wing":"fighter","prism_wing":"picket","grudge_wing":"maul","rust_wing":"mender"}
const CROPS := ["ember_kale","lamp_lichen","glasswheat","rime_reed"]
const PETS := ["ash_hen","lamp_moth","cinder_newt","rime_hare"]
const INK := "273447"
const EDGE := "bac7d3"
const COPPER := "d37a41"
const LAMP := "60edff44"
const SUN := Vector3(-.76,.55,.51)
var stage = load("res://world/flight_stage.gd").new()
var habitat := preload("res://surface/biosphere.gd").new()
var lighting: Environment
var angles := Vector3.ZERO
var description := ""


func dispose() -> void:
	# Never attach the stage, which would also start the battle lights and sky.
	stage.space.free()
	stage.star_volume.free()
	stage.flash_light.free()
	stage.free()
	habitat.free()


func make(tab: String, id: String) -> Node3D:
	angles = Vector3(27,-34,-8)
	description = ""
	if tab=="ship" or id.begins_with("plan_"):
		var name := id.trim_prefix("plan_")
		var hull: String = REPLICAS.get(name,name)
		var paint: Color = stage.finish.WINGS.get(name,stage.finish.ICE)
		var ship := _model(hull,paint,name in REPLICAS)
		stage.finish.engine_detail(ship,hull,[])
		angles = Vector3(26,37,-9)
		if name in REPLICAS:
			angles = Vector3(43,29,8)
		if tab=="upgrade":
			angles = Vector3(58,-11,0)
			_blueprint(ship)
		return ship
	if id in Game.defs.modules:
		var mod: Dictionary = Game.defs.modules[id]
		description = mod.blurb
		if id in stage.finish.equipment.SOCKET:
			var fitting := MeshInstance3D.new()
			fitting.mesh = stage.finish.equipment.mesh_for(id)
			return fitting
		if mod.shape!="":
			var tint: Color = {"prism_relic":Color("b27cff"),"ember_relic":Color("ff5a26"),
				"grudge_relic":Color("ffa043")}.get(id,stage.finish.ICE)
			var part := _model(mod.shape,tint,id.ends_with("_relic"))
			if mod.shape in ["composite","plate","blister","sponson","booster"]:
				# The mesh contains two pieces on opposite sides of a ship.
				angles = Vector3(45,-43,-7)
			if mod.shape=="sponson":
				angles = Vector3(22,-45,-14)
			return part
	if id in ["suit_scout","suit_heavy","upgrade_scout","upgrade_heavy","carbine","scattergun","barrel_kit"]:
		return _pilot(id)
	if tab=="armor" or id=="screen_projector" or id.begins_with("paint_"):
		return _armor(id)
	if tab=="weapon":
		return _weapon(id)
	if tab in ["terrain","planets"]:
		return _world(tab,id)
	if tab=="environment":
		return _environment(id)
	return _module(id)


func _model(id: String, tint := Color("78dfff"), livery := false, kit := "Stock") -> MeshInstance3D:
	var obj := MeshInstance3D.new()
	obj.mesh = stage.model(id)
	if id in CROPS or id in PETS:
		stage.finish.specimen(obj,id in CROPS)
	elif id in Game.defs.harvest.materials:
		stage._mineral(obj,id)
	else:
		stage.finish.plate(obj,tint,1. if id in Silhouette.SPINES else 1.75,livery,kit)
	return obj


func _mesh(m) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = m.draft.commit()
	return node


func _blueprint(ship: MeshInstance3D) -> void:
	var bounds := ship.mesh.get_aabb()
	var m := Parts.new(true)
	var r := bounds.size.x*.57
	var c := bounds.get_center()-Vector3.UP*bounds.size.y*.6
	for j in 13:
		var d := r*(j-6)/6.
		m.pipe(c+Vector3(-r,0,d),c+Vector3(r,0,d),.005*r,"358acb8a")
		m.pipe(c+Vector3(d,0,-r),c+Vector3(d,0,r),.005*r,"358acb8a")
		if j%3==0:
			m.box(c+Vector3(d,0,r),Vector3(.009,.012,.108)*r,LAMP)
	# Dimension rails and height datums sit just outside the actual bounds.
	for side in [-1.,1.]:
		var corner := c+Vector3(side*.91,0,side*.86)*r
		m.pipe(corner,corner+Vector3.UP*bounds.size.y*1.15,.009*r,COPPER)
		m.pipe(corner,corner-Vector3.RIGHT*side*.23*r,.018*r,LAMP)
		m.pipe(corner,corner-Vector3.BACK*side*.23*r,.018*r,LAMP)
		for i in 7:
			var p := corner+Vector3.UP*bounds.size.y*i*.19
			m.box(p,Vector3(.062 if i%3==0 else .032,.007,.01)*r,EDGE)
	m.build(ship)


func _pilot(id: String) -> Node3D:
	var suit := Pilot.new()
	suit.assemble("pilot")
	suit.pose(Vector2.ZERO,Vector2.UP,0.,false,0.,0.)
	suit.loadout(id.ends_with("heavy"),id=="scattergun")
	if id in ["carbine","scattergun","barrel_kit"]:
		var gun := suit.shotgun if id=="scattergun" else suit.rifle
		gun.get_parent().remove_child(gun)
		gun.transform = Transform3D.IDENTITY
		suit.free()
		angles = Vector3(-12,-116,9)
		if id=="barrel_kit":
			var m := Parts.new(true)
			for i in 7:
				var z := -.76-i*.021
				m.pipe(Vector3(0,.09,z),Vector3(0,.09,z-.013),.117,COPPER)
			m.build(gun)
		return gun
	angles = Vector3(-12,142,0) if id.begins_with("suit_") else Vector3(9,-31,0)
	return suit


func _armor(id: String) -> Node3D:
	if id=="bond_plate":
		return _module(id)
	var kit := id.trim_prefix("kit_").capitalize() if id.begins_with("kit_") else "Stock"
	var hull := id.trim_prefix("plate_") if id.begins_with("plate_") else "kestrel"
	if hull=="default":
		hull = "reaver"
	var paint := id.trim_prefix("paint_").capitalize()
	var tint: Color = Model.LIVERY.get(paint,Color("78dfff"))
	var ship := _model(hull,tint,paint in Model.LIVERY,kit)
	var bounds := ship.mesh.get_aabb()
	if id in ["screen_projector","aegis"]:
		var screen := MeshInstance3D.new()
		screen.mesh = SphereMesh.new()
		screen.position = bounds.get_center()
		screen.scale = Vector3(bounds.size.x,bounds.size.z*.79,bounds.size.z)*1.24
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://world/screen.gdshader")
		mat.set_shader_parameter("steady",1. if id=="aegis" else 0.)
		mat.set_shader_parameter("parry",.68 if id=="aegis" else 0.)
		mat.set_shader_parameter("hit",.73)
		mat.set_shader_parameter("toward",Vector3(.79,.37,.49).normalized())
		screen.material_override = mat
		ship.add_child(screen)
	elif id.begins_with("plate_") or id.begins_with("kit_"):
		# Four separate inspection strips use the combat solver's thickness.
		var m := Parts.new(true)
		var center := bounds.get_center()
		for i in 4:
			var face := Vector2.from_angle(i*PI*.5)
			var mm: float = Model.solve(hull,i*PI*.5,"pivot",9.,kit).armor
			var unit := bounds.size.x/70.
			var x := bounds.size.x if i%2!=0 else bounds.size.z
			var edge := center+Vector3(face.x*bounds.size.x,0,face.y*bounds.size.z)*.56
			var rot := Vector3(0,-i*PI*.5,0)
			var depth := unit*mm*.084
			for k in 7:
				var p := edge+Vector3(-face.y,0,face.x)*(k-3)*x*.125
				m.box(p,Vector3(depth,3.4*unit,x*.119),INK,rot)
				var top := p+Vector3.UP*1.8*unit
				m.box(top,Vector3(depth,.37*unit,x*.112),COPPER if i==0 else "6dabe4",rot)
				var basis := Basis.from_euler(rot)
				m.box(top+Vector3.UP*.26*unit,Vector3(depth*.67,.19*unit,x*.087),EDGE,rot)
				for s in [-1.,1.]:
					var stud := top+basis*Vector3(0,.32*unit,s*x*.027)
					m.pipe(stud,stud+Vector3.UP*.17*unit,.34*unit,INK)
					m.box(p+basis*Vector3(depth*.51,.06*unit,s*x*.03),Vector3(.14*unit,2.76*unit,x*.019),EDGE,rot)
		m.build(ship)
		description = "Front %.1f mm    /    Side %.1f mm    /    Aft %.1f mm" % [
			Model.solve(hull,0.,"pivot",9.,kit).armor,Model.solve(hull,PI*.5,"pivot",9.,kit).armor,
			Model.solve(hull,PI,"pivot",9.,kit).armor]
		angles = Vector3(39,-36,-5) if id.begins_with("kit_") else Vector3(53,-23,0)
	return ship


func _weapon(id: String) -> Node3D:
	if id=="stake_turret":
		angles = Vector3(41,69,-5)
		return _model("sentinel",Color("ffad59"),true)
	if id in ["maul_torpedo","brood_seeker","battery_seeker"]:
		var rack := Node3D.new()
		var round_mesh: Mesh = stage._round_mesh()
		for i in (4 if id=="battery_seeker" else (2 if id=="brood_seeker" else 1)):
			var rocket := MeshInstance3D.new()
			rocket.mesh = round_mesh
			rack.add_child(rocket)
			rocket.position = Vector3(i*1.6,0,i*4.6)
		return rack
	if id=="jumper_grenade":
		var g := Parts.new(true)
		g.oval(Vector3.ZERO,Vector3(1,1.21,1),INK)
		for j in 12:
			var a := j*TAU/12
			for i in 3:
				g.box(Vector3(.45*sin(a),.26*(i-1),.45*cos(a)),Vector3(.21,.212,.13),
					"708579" if i!=1 else COPPER,Vector3(0,a,0))
		g.pipe(Vector3.UP*.46,Vector3.UP*.67,.52,EDGE)
		g.box(Vector3(.11,.71,0),Vector3(.83,.14,.31),INK)
		g.box(Vector3(.55,.36,0),Vector3(.13,.85,.24),EDGE,Vector3(0,0,.24))
		g.box(Vector3(0,.789,0),Vector3(.31,.039,.13),"ff6b2749")
		g.pipe(Vector3(-.16,.71,-.21),Vector3(-.16,.71,.24),.092,COPPER)
		for j in 24:
			var a := TAU*j/24
			var b := TAU*(j+1)/24
			g.pipe(Vector3(-.33+.17*cos(a),.71+.17*sin(a),.225),Vector3(-.33+.17*cos(b),.71+.17*sin(b),.225),.026,EDGE)
		for j in 3:
			g.pipe(Vector3(0,.44+j*.054,0),Vector3(0,.46+j*.054,0),.61,INK)
		return _mesh(g)
	var hull := id.trim_prefix("gun_")
	var spec: Dictionary = Game.defs.ships.get(hull,Game.defs.craft.get(hull,{}))
	var damage := float(spec.get("gun",{}).get("damage",9.))
	var mount := Deck.new()
	var tint := Color("ff9242") if hull in ["reaver","skiff","mite","brood"] or id=="reaver_keel_gun" else Color("73deff")
	mount.build(hull,tint)
	mount.sync({"rot":0.},1.,true,0.,.24)
	mount.position = Vector3.ZERO
	mount.sled.scale = Vector3(.72+.034*damage,1.,1.)
	var m := Parts.new(true)
	var count: int = {"battery_broadside":6,"battery_starfall":6,"battery_flak":4,"battery_arc":1,
		"reaver_keel_gun":1}.get(id,2)
	if id.begins_with("gun_"):
		description = "Stock gun    /    %d damage" % damage
		var mark := clampi(roundi(damage*.5),1,7)
		for i in mark+1:
			m.box(Vector3(-1.8+.5*i,3.2,.92),Vector3(.23,.25,1.1),COPPER if i%2 else EDGE)
	if count!=2:
		mount.sled.visible = false
		for j in count:
			var rise := id=="battery_starfall"
			if rise:
				angles = Vector3(13,-46,3)
			var z := (j-(count-1)*.5)*1.32
			var a := Vector3(.4,2.,z)
			var b := Vector3(5.6 if count>2 else 17.,6.5 if rise else 2.,z)
			m.box(a,Vector3(4.6,2.,1.38),INK)
			m.pipe(a,b,1.06,EDGE)
			for i in 6:
				m.pipe(a.lerp(b,i*.14),a.lerp(b,i*.14+.06),1.24,COPPER if count==1 else INK)
			for i in 9:
				var at := a.lerp(b,.15+.085*i)
				m.pipe(at,at+(b-a).normalized()*.08,1.68 if count==1 else 1.29,EDGE if i%2 else COPPER)
			m.pipe(b-(b-a).normalized()*.54,b,1.41,INK)
			m.pipe(b,b+(b-a).normalized()*.1,1.13,COPPER)
			m.pipe(b,b+(b-a)*.038,.75,"ff763443" if id=="reaver_keel_gun" else LAMP)
	m.build(mount.turret)
	return mount


func _world(tab: String, id: String) -> Node3D:
	if id.begins_with("rock_"):
		return _stone(id)
	if id.begins_with("climate_"):
		var index := ["climate_cinder-heat","climate_ash-shade","climate_kiln-glass","climate_rime-cold"].find(id)
		var crop := _model(CROPS[index])
		var c := crop.mesh.get_aabb()
		var r := c.size.length()*.56
		var p := c.get_center()-Vector3.UP*c.size.y*.5
		var m := Parts.new(true)
		m.pipe(p,p-Vector3.UP*r*.22,1.46*r,INK)
		m.pipe(p,p+Vector3.UP*r*.04,1.37*r,["ff661751","886aff61","ffba4561","56e7ff52"][index])
		for j in 16:
			var a := TAU*j/16
			var radial := Vector3(sin(a),0,cos(a))
			var base := p+radial*.65*r
			m.box(base,Vector3(.207,.115,.12)*r,EDGE if j%4 else COPPER,Vector3(0,a,0))
			if j%4==0:
				m.pipe(base,base+Vector3.UP*r*.35,.043*r,EDGE)
				m.pipe(base+Vector3.UP*r*.35,base+Vector3.UP*r*.42,.067*r,LAMP)
		m.build(crop)
		return crop
	if id.begins_with("biome_") or id.begins_with("site_"):
		var site := id.get_slice("_",1)
		var body: Dictionary = Game.defs.system.planets.filter(func(b): return b.id==site)[0]
		var pin := Vector2.ZERO
		if id.begins_with("biome_"):
			for j in 4:
				if id == "biome_"+site+"_"+Sortie.Atlas.WORLDS[site][j].id:
					pin = Sortie.Atlas.new(body).chart().pins[j]
		var run := Sortie.new(body,pin)
		var tile := preload("res://surface/biosphere.gd").new()
		tile.setup(run,preload("res://surface/yard.gd").PALETTE[site])
		tile.harvest[Vector2i.ZERO] = []
		tile._land(run,tile,Vector2.ZERO)
		tile._scatter(run,tile,Vector2.ZERO,run.regions[Vector2i.ZERO])
		if run.pad:
			var jumper := preload("res://surface/lander.gd").new()
			tile.add_child(jumper)
			jumper.position.z = 7.
			var m := Parts.new(true)
			for rect in run.blocks.slice(3):
				var at := Vector3(rect.get_center().x,.86,rect.get_center().y)
				m.box(at,Vector3(2.5,1.74,3.4),INK)
				m.box(at+Vector3.UP*.91,Vector3(2.4,.12,3.2),EDGE)
				for j in 4:
					m.box(at+Vector3(0,.73,j-.5*3),Vector3(2.58,.62,.16),COPPER)
			m.build(tile)
		angles = Vector3(32,-27,0) if run.pad else Vector3(28,-19,0)
		description = "%s    /    %.2f°   %.2f°" % [site.capitalize(),pin.x,pin.y]
		return tile
	if id in Sortie.Atlas.WORLDS or id.ends_with("_surface") or id in ["mire_moon","vellum_rings"]:
		var site := id.trim_suffix("_surface")
		if site=="mire_moon":
			site = "moon"
		if site=="vellum_rings":
			site = "vellum"
		angles = Vector3.ZERO
		var globe := SectorArt.globe(1.)
		SectorArt.light_globe(globe,site,SUN)
		globe.rotation.y = -.45
		if tab=="planets":
			# Pick a different latitude and illuminated face for each atlas portrait.
			globe.rotation_degrees = {"cinder":Vector3(-21,73,12),
				"mire":Vector3(8,11,-16),"vellum":Vector3(-18,49,8)}[site]
		if id.ends_with("_surface"):
			globe.rotation.y = 2.37
			globe.rotation.x = .39
		if site=="vellum" and not id.ends_with("_surface"):
			var system := Node3D.new()
			var axis := Vector3(.32,1.,.84) if id=="vellum_rings" else Vector3(-.23,1.,.42)
			if tab=="planets":
				axis = Vector3(.36,1.,.54)
			var ring := SectorArt.orbit_band(axis,SUN.normalized(),false)
			system.add_child(globe)
			system.add_child(ring)
			SectorArt.cast_rings(globe,ring)
			return system
		return globe
	return _belt(id)


func _stone(id: String) -> MeshInstance3D:
	if not stage.meshes.has(id):
		stage.meshes[id] = stage._rock(id,44)
	var obj := MeshInstance3D.new()
	obj.mesh = stage.meshes[id]
	return obj


func _belt(id: String) -> Node3D:
	var belt := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var ore: String = {"rust_arc":"iron","pale_shelf":"aluminum","copper_vein":"copper","kings_drift":"gold"}.get(id,"")
	var debris := id in ["keel_grave","quiet_debris","reach_clutter"]
	var count := 18
	for item in Game.defs.harvest.belts+Game.defs.harvest.fields:
		if item.id==id:
			count = item.count
			description = "%d objects" % count
			if item.has("mix"):
				description += "    /    "+ore.capitalize()+"   %d%%" % item.mix[ore]
	for i in count:
		var rock := _model(["scrap","wreck_plate","shard"][i%3]) if debris else _stone("rock_"+str(i%6))
		var a := (float(i)/count-.5)*1.94
		var x := rng.randf_range(6.,9.)
		rock.position = Vector3(x*sin(a),rng.randf_range(-.97,.97),x*cos(a))
		rock.rotation = Vector3(rng.randf(),rng.randf()*TAU,rng.randf())
		rock.scale = Vector3.ONE*rng.randf_range(.25,1.27)/rock.mesh.get_aabb().size.length()*1.95
		belt.add_child(rock)
		if not ore.is_empty() and i%2==0:
			var deposit := _model(ore)
			rock.add_child(deposit)
			deposit.position = Vector3.UP*.83
			deposit.scale = Vector3.ONE*1.47/deposit.mesh.get_aabb().size.length()
		if i%3==0:
			var chip := _model("scrap") if debris else _stone("rock_"+str((i+1)%6))
			belt.add_child(chip)
			chip.rotation = Vector3(i*.64,i*.35,i)
			chip.scale = Vector3.ONE*.32/chip.mesh.get_aabb().size.length()
			chip.position = rock.position+Vector3(.79,.24*sin(i),.48)
	angles = Vector3(29,-14,-11)
	return belt


func _environment(id: String) -> Node3D:
	if id in CROPS or id in PETS or id=="sentinel":
		return _model(id)
	if id.begins_with("mat_"):
		return _model(id.trim_prefix("mat_"))
	if id.begins_with("good_"):
		return _goods(id.trim_prefix("good_"))
	if id.begins_with("hulk_"):
		var hulk := _model(id.trim_prefix("hulk_"),Color("b76942"),true)
		var coat := ShaderMaterial.new()
		coat.shader = preload("res://world/wear.gdshader")
		coat.set_shader_parameter("wear",.91)
		hulk.material_overlay = coat
		angles = Vector3(39,22,19)
		return hulk
	if id.begins_with("hunter_") or id.begins_with("grazer_"):
		var creature := Fauna.new()
		creature.assemble(id.get_slice("_",1),id.begins_with("hunter"))
		angles = Vector3(-19,140,0)
		return creature
	if id.begins_with("forge_"):
		return _forge(id.trim_prefix("forge_"))
	match id:
		"ash_lamp": return SectorArt.star(1.)
		"vellum_rings": return _world("environment",id)
		"claim_core": return _model("claim_core")
		"ash_dome": return _model("dome")
		"hollow_latch": return _model("latch")
		"reach_clutter": return _belt(id)
		"spindle":
			stage._raise_city({"defs":Game.defs,"city_pos":Vector2.ZERO})
			var city: Node3D = stage.city
			stage.remove_child(city)
			city.position = Vector3.ZERO
			stage.city_windows.clear()
			return city
		"lamp_ward","core_patch": return _module(id)
		"zone_green","zone_amber","ashen_reach","red_keel_nest","red_keel","vellum_compact":
			return _formation(id)
	push_error("Missing environment model "+id)
	return null


func _formation(id: String) -> Node3D:
	var assembly := Node3D.new()
	var friendly := id in ["vellum_compact","zone_green"]
	var tint := Color("54f8cb") if friendly else Color("ff7134")
	if id=="ashen_reach":
		assembly.add_child(SectorArt.star(.73))
		for i in 3:
			var globe := SectorArt.globe(.39+i*.13)
			SectorArt.light_globe(globe,["cinder","mire","vellum"][i],SUN)
			assembly.add_child(globe)
			globe.position = Vector3([-2.5,1.8,3.9][i],0,[.3,1.,-.4][i])
		angles = Vector3(18,8,-6)
		return assembly
	if id.begins_with("zone_") or id=="red_keel_nest":
		var anchor := _world("terrain","vellum_surface") if friendly else _model("latch",tint,true)
		anchor.scale = Vector3.ONE*(1. if friendly else .037)
		assembly.add_child(anchor)
		var beacons := Parts.new(true)
		for i in 6:
			var theta := TAU*i/6
			var hub := Vector3(sin(theta),0,cos(theta))*2.38
			beacons.box(hub,Vector3(.19,.081,.12),EDGE,Vector3(0,theta,0))
			beacons.pipe(hub,hub+Vector3.UP*.22,.047,tint.to_html(false)+"65")
		beacons.build(assembly)
		if id=="red_keel_nest":
			for j in 3:
				var defense := _model("sentinel",tint,true)
				var a := TAU*j/3.
				defense.scale = Vector3.ONE*.91/defense.mesh.get_aabb().size.x
				defense.position = Vector3(sin(a)*1.6,.28,cos(a)*1.6)
				assembly.add_child(defense)
			angles = Vector3(46,-31,-7)
		var m := Parts.new(true)
		for i in (0 if id=="red_keel_nest" else 72):
			var a := TAU*i/72
			var b := a+.073
			m.pipe(Vector3(cos(a),0,sin(a))*2.38,Vector3(cos(b),0,sin(b))*2.38,.042,tint.to_html(false)+"65")
		m.build(assembly)
		if id!="red_keel_nest":
			angles = Vector3(28,-18,-7)
	for i in 3:
		var unit := _model((["cutter","cutter_53","picket"] if friendly else ["reaver","skiff_18","skiff_19"])[i],tint,true)
		assembly.add_child(unit)
		unit.scale = Vector3.ONE*(1.22 if i==0 else .88)/unit.mesh.get_aabb().size.x
		unit.position = Vector3((.91 if i==0 else -.43),.24*i,[0.,1.,-1.][i])
		if assembly.get_child_count()>1+i:
			unit.position += Vector3(.51,.26,1.4)
	return assembly


func _forge(id: String) -> Node3D:
	var row := Node3D.new()
	var recipe: Dictionary = Game.defs.harvest.forge.filter(func(r): return r.id==id)[0]
	var inputs: Array = recipe.cost.keys()
	for i in inputs.size()+1:
		var output := i==inputs.size()
		var obj := _model(recipe.out if output else inputs[i])
		row.add_child(obj)
		obj.scale = Vector3.ONE*(2.2 if output else 1.22)/obj.mesh.get_aabb().size.length()
		var cradle := Parts.new(true)
		var base := Vector3(2. if output else -.9-i*1.23,-.56 if output else -.45,0)
		var size := 1.71 if output else 1.05
		cradle.pipe(base-Vector3.UP*.12,base,size,INK)
		cradle.pipe(base,base+Vector3.UP*.045,size*.92,COPPER if output else EDGE)
		for j in 12:
			var a := j*TAU/12.
			cradle.box(base+Vector3(sin(a),0,cos(a))*size*.48,Vector3(.13,.149,.09),LAMP if output else EDGE,Vector3(0,a,0))
		cradle.build(row)
		obj.position = Vector3(2. if output else -.9-i*1.23,0,0)-obj.mesh.get_aabb().get_center()*obj.scale
	var m := Parts.new(true)
	for s in [-1.,1.]:
		m.pipe(Vector3(.14,0,s*.34),Vector3(.65,0,0),.075,"ffab3880")
	m.build(row)
	angles = Vector3(37,-6,0)
	return row


func _goods(id: String) -> Node3D:
	if id in ["scrap","salvage_parts"]:
		return _model("scrap" if id=="scrap" else "shard")
	var m := Parts.new(true)
	match id:
		"obsidian":
			for j in 9:
				var a := j*2.4
				var foot := Vector3(sin(a),0,cos(a))*.27*sqrt(j)
				m.rock(foot,Vector3(.69,.49,.67),"352c42",Vector3(.17,a,.36))
				m.crystal(foot*1.37,Vector3(.19,.66,.21),"73689f",Vector3(.37,a,.42))
				m.crystal(foot,Vector3(.59,2.51-.18*j,.57),"4e506f" if j%2 else "27203e",
					Vector3(.08*j,a,.07))
		"pumice","spore_silk","glacier_opal":
			habitat._deposit(m,Vector3.ZERO,{"pumice":"cinder","spore_silk":"mire","glacier_opal":"vellum"}[id])
		"scoria_plate":
			for j in 6:
				m.oval(Vector3(0,.08*j,.28*j),Vector3(1.48-.095*j,.63,.57),"57272c")
				m.oval(Vector3(0,.08*j,.28*j+.046),Vector3(1.45-.095*j,.58,.55),"fa5b2367")
				m.crystal(Vector3(0,.08*j+.22,.28*j),Vector3(.31,.42,.37),"a75134",Vector3(.67,0,0))
		"venom_sac":
			m.oval(Vector3.ZERO,Vector3(1.,1.22,.96),"8cda46bb")
			for j in 9:
				var d := Vector3(sin(2.4*j),0,cos(2.4*j))
				for i in 4:
					var y := i*.21-.35
					m.oval(d*(.48-.5*y*y)+Vector3.UP*y,Vector3.ONE*(.048+.034*sin(j+i)),"ddf07586")
				m.pipe(Vector3.UP*.7,d*.49,.036,"355932")
				m.pipe(d*.49,Vector3.DOWN*.59,.036,"548349")
				m.leaf(Vector3.UP*.49,.25,.59,"386546",Vector3(.69,j*2.4,0))
		"frost_pelt":
			m.hide_type = 3
			for j in 26:
				var a := j%5
				for i in 4:
					m.leaf(Vector3(a*.31+.071*i-.13,j*.013+.08,(j/5)*.34+.1*sin(j)),.091,.49,"cee2f7",Vector3(1.3,.1*sin(j+i),0))
				m.oval(Vector3(a*.31,j*.013,(j/5)*.34+.1*sin(j)),Vector3(.46,.3,.89),
					"819bc4" if a in [0,4] else "d0e5f8",Vector3(.3,.09*sin(j),0))
		"cinder_ore","mire_peat","vellum_rime":
			for j in 9:
				var p := Vector3(sin(j*2.4),0,cos(j*2.4))*.32*sqrt(j)
				var tilt := Vector3(.43,j*2.4,.07)
				if id=="vellum_rime":
					m.crystal(p,Vector3(.66,2.1-.12*j,.61),"85ccf8cc",tilt)
				else:
					m.rock(p,Vector3(.94,1.16,.91),"873821" if id=="cinder_ore" else "50472b",tilt)
					if id=="mire_peat":
						m.leaf(p,.36,.93,"98bd54",tilt)
					else:
						m.crystal(p,Vector3(.42,1.,.32),"fe662786",tilt)
		_:
			if not habitat._special(m,id,Vector3.ZERO,1.,Vector3(.16,1.7,.03),1):
				push_error("Missing resource "+id)
	return _mesh(m)


func _module(id: String) -> Node3D:
	var m := Parts.new(true)
	var center := Vector3.ZERO
	match id:
		"signal_vane","lamp_ward":
			m.pipe(center,Vector3.UP*.24,1.64,INK)
			m.pipe(center,Vector3.UP*1.8,.27,EDGE)
			for j in 4:
				var y := .47+.31*j
				m.pipe(Vector3.UP*y,Vector3.UP*(y+.09),.94-.08*j,COPPER)
				m.pipe(Vector3.UP*(y+.09),Vector3.UP*(y+.14),.84-.08*j,LAMP)
			if id=="signal_vane":
				for j in 8:
					var a := j*TAU/8
					var base := Vector3(cos(a),.22,sin(a))*.71
					m.pipe(base,base+Vector3.UP*.18,.107,COPPER)
					m.pipe(base+Vector3.UP*.18,Vector3.UP*.47,.038,INK)
			if id=="lamp_ward":
				m.oval(Vector3.UP*1.95,Vector3.ONE*.72,"be86ff56")
			else:
				for s in [-1.,1.]:
					m.box(Vector3(.48*s,1.8,0),Vector3(.98,.075,.41),EDGE,Vector3(0,0,.39*s))
		"bond_plate","core_patch":
			for s in [-1.,1.]:
				for j in 6:
					var at := Vector3(.61*j,.2*absf(j-2.5),s*.73)
					m.box(at,Vector3(.58,.35,1.42),INK)
					m.box(at+Vector3.UP*.24,Vector3(.51,.21,1.34),EDGE)
					m.box(at+Vector3(.05,.36,s*.33),Vector3(.49,.045,.23),COPPER if id=="bond_plate" else LAMP)
			if id=="core_patch":
				m.pipe(Vector3(1.5,.34,0),Vector3(1.5,.56,0),1.12,"42d69c70")
		"hold_net","rust_relic":
			m.box(center,Vector3(3.2,1.62,1.82),INK)
			for j in 9:
				var x := -1.6+.4*j
				m.box(Vector3(x,0,0),Vector3(.071,1.71,1.9),COPPER)
			for j in 5:
				m.box(Vector3(0,0,.44*(j-2)),Vector3(3.39,1.73,.059),EDGE)
			for s in [-1.,1.]:
				for j in 5:
					var p := Vector3((j-2)*.68,0,s*.94)
					m.box(p,Vector3(.51,.68,.11),INK)
					for k in 5:
						m.box(p+Vector3(0,(k-2)*.11,s*.06),Vector3(.424,.049,.039),EDGE)
					m.box(p+Vector3(0,.39,s*.056),Vector3(.36,.045,.073),LAMP)
			if id=="rust_relic":
				for j in 3:
					m.pipe(Vector3(-1.73,.94,j*.6-.6),Vector3(1.76,.94,j*.6-.6),.42,"bd5f2b")
					m.pipe(Vector3(1.76,.94,j*.6-.6),Vector3(1.8,.94,j*.6-.6),.29,LAMP)
		"ready_rack","tech_cinder","tech_mire","tech_vellum":
			var tint: String = {"tech_cinder":"ff691e91","tech_mire":"69eb8180","tech_vellum":"78afff58"}.get(id,COPPER)
			var count := 7 if id=="ready_rack" else (2 if id=="tech_mire" else 4)
			m.box(center,Vector3(.56*count,.24,.94),INK)
			for j in count:
				var p := Vector3((j-(count-1)*.5)*.54,0,0)
				m.pipe(p,p+Vector3.UP*1.41,.46,tint)
				for y in [.16,.41,1.24]:
					m.pipe(p+Vector3.UP*y,p+Vector3.UP*(y+.11),.51,EDGE)
				for k in 6:
					var a := TAU*k/6
					var v := Vector3(sin(a),0,cos(a))*.226
					m.pipe(p+v+Vector3.UP*.44,p+v+Vector3.UP*1.27,.033,INK)
				for y in [.28,.33,1.16]:
					m.pipe(p+Vector3.UP*y,p+Vector3.UP*(y+.034),.494,COPPER)
				if id=="ready_rack":
					m.crystal(p+Vector3.UP*1.35,Vector3(.43,.43,.43),INK,Vector3.ZERO)
				if id=="tech_cinder":
					m.pipe(p+Vector3.UP*1.41,p+Vector3.UP*1.43,.33,INK)
				if id=="tech_vellum":
					m.crystal(p+Vector3.UP*1.33,Vector3(.34,.68,.34),"c0f9ff97",Vector3.ZERO)
		_:
			push_error("Missing module "+id)
	return _mesh(m)


func studio(parent: Node) -> Camera3D:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 3.
	cam.near = 6.
	cam.far = 19.
	cam.position.z = 12
	parent.add_child(cam)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("081321")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cfdef8")
	env.ambient_light_energy = .38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.72
	env.tonemap_exposure = 1.23
	cam.environment = env
	lighting = env
	for entry in [[Vector3(-48,-41,0),"ffecd5",1.98],[Vector3(-21,139,0),"76caff",3.04],
			[Vector3(-9,49,0),"b3d5ff",.52]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = entry[0]
		lamp.light_color = Color(entry[1])
		lamp.light_energy = entry[2]
		if entry[1]=="ffecd5" and not ScreenKit.wants_touch():
			lamp.shadow_enabled = true
			lamp.directional_shadow_max_distance = 16.
			lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			lamp.shadow_normal_bias = .68
			lamp.shadow_opacity = .78
		parent.add_child(lamp)
	return cam


func exhibit(parent: Node, tab: String, id: String) -> Node3D:
	if lighting:
		lighting.tonemap_exposure = 1.23
		if tab=="terrain" and (id.begins_with("site_") or id.begins_with("biome_") or id.begins_with("climate_")):
			lighting.tonemap_exposure = .73
		if tab in ["ship","environment","upgrade"]:
			lighting.tonemap_exposure = .96
	var object := make(tab,id)
	if not object:
		return null
	var spin := Node3D.new()
	var pose := Node3D.new()
	parent.add_child(spin)
	spin.add_child(pose)
	pose.add_child(object)
	pose.rotation_degrees = angles
	var bounds := AABB()
	for part in pose.find_children("*","VisualInstance3D",true,false):
		if not part.is_visible_in_tree():
			continue
		var box: AABB = part.global_transform * part.get_aabb()
		if box.has_surface():
			bounds = box if not bounds.has_surface() else bounds.merge(box)
	assert(bounds.has_surface(),id)
	pose.position = -bounds.get_center()
	var factor := minf(4.67/bounds.size.x,2.61/bounds.size.y)
	if id=="ash_lamp":
		factor *= 1.87
	spin.scale = Vector3.ONE*factor
	return spin
