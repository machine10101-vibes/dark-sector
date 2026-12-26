extends RefCounted
## One spherical field per world. The orbital chart, landing predictions,
## surface mesh and mineral seams all sample the same direction.
const WORLDS := {
	"cinder":[
		{"label":"Basalt calderas","id":"cinder_ore","name":"Cinder-ore","color":"a94529"},
		{"label":"Glass dunes","id":"obsidian","name":"Obsidian","color":"e5a561","amount":14,"art":"iron"},
		{"label":"Sulfur vents","id":"sulfur","name":"Sulfur","color":"dbc647","amount":12,"art":"gold"},
		{"label":"Ember steppe","id":"ember_kale","name":"Ember kale","color":"963855","amount":9}
	],
	"mire":[
		{"label":"Peat marsh","id":"mire_peat","name":"Mire peat","color":"64864a"},
		{"label":"Flooded delta","id":"blue_resin","name":"Blue resin","color":"2c94aa","amount":14,"art":"hull_resin"},
		{"label":"Spore forest","id":"lamp_lichen","name":"Lamp lichen","color":"246343","amount":9},
		{"label":"Reed terraces","id":"glasswheat","name":"Glasswheat","color":"c5b35a","amount":10}
	],
	"vellum":[
		{"label":"Rime shelf","id":"vellum_rime","name":"Vellum rime","color":"b7d6e9"},
		{"label":"Brine fissures","id":"cryosalt","name":"Cryosalt","color":"2583a5","amount":12,"art":"aluminum"},
		{"label":"Frost meadows","id":"rime_reed","name":"Rime reed","color":"7fc5b0","amount":9},
		{"label":"Polar spires","id":"aurora_quartz","name":"Aurora quartz","color":"927cca","amount":8,"art":"shard"}
	]
}
# Separate stock from the orbital seam and each biome's primary harvest.
const EXTRAS := {
	"cinder":[{"id":"pumice","name":"Pumice","amount":16,"art":"iron","color":"ff994b"},
		{"id":"scoria_plate","name":"Scoria plate","amount":8,"art":"cinder_ore"}],
	"mire":[{"id":"spore_silk","name":"Spore silk","amount":14,"art":"lamp_lichen","color":"73ef9b"},
		{"id":"venom_sac","name":"Venom sac","amount":9,"art":"hull_resin"}],
	"vellum":[{"id":"glacier_opal","name":"Glacier opal","amount":12,"art":"vellum_rime","color":"70e6ff"},
		{"id":"frost_pelt","name":"Frost pelt","amount":8,"art":"rime_hare"}]
}
const AXIS := {"cinder":Vector3(.48,.88,0),"mire":Vector3(-.81,.59,0),"vellum":Vector3(.08,1,0)}
const SIZE := Vector2i(384,192)
static var charts := {}
var site: String
var axis: Vector3
var climate := FastNoiseLite.new()
var rock := FastNoiseLite.new()
var radius: float
var center: Vector3
var east: Vector3
var north: Vector3


func _init(body: Dictionary, pin := Vector2.ZERO) -> void:
	site = body.id
	axis = AXIS[site].normalized()
	radius = float(body.get("radius_km",1.))*1000.
	climate.seed = site.hash()
	climate.frequency = 2.7
	climate.fractal_octaves = 4
	rock.seed = site.hash()+177
	rock.frequency = .019
	rock.fractal_octaves = 3
	center = direction(pin)
	east = Vector3(cos(deg_to_rad(pin.x)),0,-sin(deg_to_rad(pin.x)))
	north = center.cross(east).normalized()


static func direction(pin: Vector2) -> Vector3:
	var lon := deg_to_rad(wrapf(pin.x,-180.,180.))
	var lat := deg_to_rad(pin.y)
	return Vector3(sin(lon)*cos(lat),sin(lat),cos(lon)*cos(lat))


func point(distance: Vector2) -> Vector3:
	var angle := distance.length()/radius
	var tangent := east*distance.x-north*distance.y
	return center*cos(angle)+tangent*(sin(angle)/maxf(.0000001,distance.length()))


func field(n: Vector3) -> float:
	var latitude := absf(n.dot(axis))
	# The equatorial spaceport sits in a sheltered basin on every world.
	var exposure := smoothstep(.0,.09,1.-n.z)
	return latitude*.83 + exposure*(.12+.46*climate.get_noise_3dv(n))


static func index(value: float) -> int:
	return clampi(floori(value*4.),0,3)


static func weights(value: float) -> Color:
	var a := smoothstep(.235,.265,value)
	var b := smoothstep(.485,.515,value)
	var c := smoothstep(.735,.765,value)
	return Color(1.-a,a-b,b-c,c)


func at_pin(pin: Vector2) -> Dictionary:
	return WORLDS[site][index(field(direction(pin)))]


func biome(distance: Vector2) -> Dictionary:
	return WORLDS[site][index(field(point(distance)))]


func elevation(n: Vector3, w: Color) -> float:
	# Different wavelengths sculpt dunes, eroded steps and sharp ice ridges.
	var p := n*radius
	var broad := rock.get_noise_3dv(p*.21)
	var fine := rock.get_noise_3dv(p)
	var ridge := .39-absf(broad+.14*fine)
	# Eroded channels follow one continuous drainage field across the globe.
	var cut := absf(rock.get_noise_3dv(p*.48+Vector3(31,59,17))+.13*broad)
	var channel := 1.-smoothstep(.02,.22,cut)
	var rim := 1.-smoothstep(.01,.13,absf(cut-.28))
	var terrace := floorf(broad*4.)+smoothstep(.2,.8,fposmod(broad*4.,1.))
	# Shorter wavelengths shape the banks and ledges underneath the vegetation.
	# Both foot placement and the rendered triangles use this same field.
	var detail := rock.get_noise_3dv(p*2.2+Vector3(71,0,41))
	var bank := smoothstep(.07,.19,cut)-smoothstep(.19,.31,cut)
	match site:
		"cinder":
			var phase := fmod(p.dot(axis),32.)*TAU/32.+broad*2.6
			var dune := sin(phase)+.17*sin(2.*phase+.43)
			var shelf := smoothstep(.31,.55,fine+.54*broad+.12*detail)
			return (.59*rim-1.48*channel)*(w.r+w.b+.25*w.a)+w.r*(11.*ridge+fine*2.+.89*shelf+.24*detail)+w.g*(2.25*dune+3.*broad+.45*fine) \
				+w.b*(terrace*1.47+fine*2.9+.51*bank)+w.a*(broad*6.+fine*.76+.32*detail)
		"mire":
			return (.29*bank-.96*channel)*(w.r+w.g+.48*w.b)+w.r*(3.*broad+fine*1.45)+w.g*(broad*1.6+fine*.56) \
				+w.b*(broad*8.+fine*2.4+.52*detail)+w.a*(terrace*1.09+fine*.77+.21*bank)
		_:
			return (rim*.64-channel*1.25)*(w.r+w.g+.6*w.a)+w.r*(broad*5.6+fine*1.34)+w.g*(broad*2.3+ridge*4.-.55*channel+.36*bank) \
				+w.b*(broad*4.3+fine*1.17)+w.a*(ridge*13.+fine*2.15+.65*detail)


# Build just one small, reusable overview per planet. Actual landings use
# the continuous field, never the overview pixels. Pick safe interior pins.
func chart() -> Dictionary:
	if charts.has(site):
		return charts[site]
	var image := Image.create(SIZE.x,SIZE.y,false,Image.FORMAT_RGB8)
	var pins := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
	var scores := [INF,INF,INF,INF]
	for y in SIZE.y:
		for x in SIZE.x:
			var pin := Vector2((x+.5)*360./SIZE.x-180.,90.-(y+.5)*180./SIZE.y)
			var n := direction(pin)
			var value := field(n)
			var i := index(value)
			var land := rock.get_noise_3dv(n*2400.)
			var shade := .85+.41*land
			var tone := Color(WORLDS[site][i].color)
			image.set_pixel(x,y,Color(tone.r*shade,tone.g*shade,tone.b*shade))
			var score := absf(value-(i+.5)*.25)+absf(pin.y)*.00025+absf(pin.x)*.000045
			if score < scores[i]:
				scores[i] = score
				pins[i] = pin
	image.generate_mipmaps()
	charts[site] = {"texture":ImageTexture.create_from_image(image),"pins":pins}
	return charts[site]


static func stock_key(world: String, resource: String) -> String:
	return world if resource == WORLDS[world][0].id else world+"/"+resource


static func seed_stocks(body: Dictionary, deposits: Dictionary) -> void:
	for item in WORLDS.get(body.id,[])+EXTRAS.get(body.id,[]):
		var key := stock_key(body.id,item.id)
		if not deposits.has(key):
			deposits[key] = int(item.get("amount",body.resource.amount))


static func find_resource(id: String) -> Dictionary:
	for group in WORLDS.values()+EXTRAS.values():
		for item in group:
			if item.id == id:
				return item
	return {}
