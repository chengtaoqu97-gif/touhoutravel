extends RefCounted
## North is negative Z. The relief, roads, camera ground checks and navigation
## map all use the same lossless height data and metre coordinates.
const MIN_BOUND := Vector2(-8500,-5700)
const MAX_BOUND := Vector2(3500,4300)
const FOREST := Vector2(-3200,1100)
const SHRINE := Vector2(2040,630)
const VILLAGE:= Vector2(-2520, -900)
const SAMPLES := 2049
const Moon = preload("res://scripts/env/moon_sites.gd")
const Scarlet = preload("res://scripts/env/scarlet_site.gd")
const Village = preload("res://scripts/env/village_site.gd")
const ShrineHills = preload("res://scripts/env/shrine_hills.gd")
const Approach = preload("res://scripts/env/shrine_approach.gd")
const HEIGHT_STEP := 2048.0 / 65535.0
var road_mask: Image = preload("res://atlas_slopes.png").get_image()
var trail := Curve2D.new()
var data:Dictionary
var pixels:PackedByteArray
var temple_floor:float
var hills := ShrineHills.new()
var lake_spawn:Vector2
var lake_offset:float
var islands:Array[Vector2]=[]
var forest_entry:Vector2

func _init() -> void:
	var atlas:Texture2D=load("res://atlas_height.png")
	var image:=atlas.get_image()
	if image.get_format()!=Image.FORMAT_RGB8:image.convert(Image.FORMAT_RGB8)
	pixels=image.get_data()
	data=JSON.parse_string(FileAccess.get_file_as_string("res://geography-v3.json"))
	trail.bake_interval=6
	for sample in data.line:trail.add_point(Vector2(sample[0],sample[1]))
	for sample in data.islets:islands.append(Vector2(sample[0],sample[1]))
	temple_floor=atlas_height(SHRINE)
	forest_entry=trail.sample_baked(8)
	lake_spawn=Vector2(-30,shore_z(-30)+12)
	lake_offset=trail.get_closest_offset(lake_spawn)

func _sample_indices(p:Vector2) -> Vector2:
	return ((p-MIN_BOUND)/(MAX_BOUND-MIN_BOUND)*float(SAMPLES-1)).clamp(Vector2.ZERO,Vector2.ONE*float(SAMPLES-1))

func _decode(i:int)->float:
	return float((int(pixels[i])<<8)+int(pixels[i+1]))*HEIGHT_STEP-64.0

func atlas_height(p:Vector2)->float:
	var grid:=_sample_indices(p)
	var x:=mini(int(grid.x),SAMPLES-2)
	var z:=mini(int(grid.y),SAMPLES-2)
	var i:=(z*SAMPLES+x)*3
	var dx:=grid.x-x
	var row:=i+3*SAMPLES
	return lerpf(lerpf(_decode(i),_decode(i+3),dx),lerpf(_decode(row),_decode(row+3),dx),grid.y-z)

func path_distance(p:Vector2)->float:
	var grid:=_sample_indices(p)
	var x:=mini(int(grid.x),SAMPLES-2)
	var z:=mini(int(grid.y),SAMPLES-2)
	var i:=(z*SAMPLES+x)*3+2
	var row:=i+3*SAMPLES
	return lerpf(lerpf(pixels[i],pixels[i+3],grid.x-x),lerpf(pixels[row],pixels[row+3],grid.x-x),grid.y-z)*(12./255.)

# Sample the same signed, bilinear road band as atlas_ground, including curves
# where the coarser unsigned height atlas overestimates distance to the road.
func road_clearance(p: Vector2) -> float:
	var coarse := path_distance(p)
	if coarse>=11.95: return coarse
	var uv := _sample_indices(p)*.5
	var x := mini(int(uv.x),1023)
	var z := mini(int(uv.y),1023)
	var a := lerpf(road_mask.get_pixel(x,z).b,road_mask.get_pixel(x+1,z).b,uv.x-x)
	var b := lerpf(road_mask.get_pixel(x,z+1).b,road_mask.get_pixel(x+1,z+1).b,uv.x-x)
	return minf(coarse,absf(lerpf(a,b,uv.y-z)-.5)*80.)

func forest_weight(p:Vector2)->float:
	return 1.0-smoothstep(.53,1.18,((p-FOREST)/Vector2(1700,1150)).length())

func shrine_weight(p:Vector2)->float:
	var v:=p-SHRINE
	var edge:=Vector2(maxf(absf(v.x-3.)-49.,0),maxf(absf(v.y+9.)-57.,0))
	return 1.-smoothstep(0,41,edge.length())

func height(p:Vector2)->float:
	var base:=Moon.height(p,atlas_height(p))
	var w:=shrine_weight(p)
	if w <= 0: return Village.height(p, Scarlet.height(p, base)) + hills.height(p)
	var v:=p-SHRINE
	var stair_mask:=(1.-smoothstep(4.,10.,absf(v.x)))*(1.-smoothstep(54.,81.,v.y))
	var floor_y:=temple_floor-clampf(v.y-30,0,24)*.4*stair_mask-.085
	floor_y-=(1.-smoothstep(.60,1.15,((v-Vector2(11,-17))/Vector2(5.3,3.8)).length()))*1.3
	return Approach.height(v,temple_floor,lerpf(base,floor_y,w))+hills.height(p)

func point(p:Vector2)->Vector3:
	return Vector3(p.x,height(p),p.y)

func shore_z(x:float)->float:
	# Search from the dry south bank. A wooded island can interrupt the middle.
	var hi:=1260.0
	var lo:=hi
	while lo>0 and atlas_height(Vector2(x,lo))>0:
		hi=lo
		lo-=38.
	for i in 14:
		var mid:=(lo+hi)*.5
		if atlas_height(Vector2(x,mid))<0:lo=mid
		else:hi=mid
	return (lo+hi)*.5

func coast(p:Vector2)->float:
	var h:=atlas_height(p)
	var ellipse:=minf(((p/Vector2(700,820)).length()-1.)*720.,(((p-Vector2(-135,-1180))/Vector2(550,690)).length()-1.)*610.)
	return maxf(h*3.,ellipse) if h>=0 else minf(h*3.,ellipse)

func area(p:Vector2)->String:
	var precinct:=Moon.area(p)
	if not precinct.is_empty():return precinct
	if p.distance_squared_to(SHRINE)<260.*260.:return "shrine"
	if p.distance_squared_to(VILLAGE) < 235.0 * 235.0 or p.distance_squared_to(Village.izakaya_world()) < 68.0 * 68.0 or Village.on_bridge(p): return "village"
	if forest_weight(p)>.22:return "forest"
	if coast(p)<270 and p.x>-1040 and p.y>-2200 and p.y<1240:return "lake"
	if p.y< -2000 or atlas_height(p)>650:return "ridge"
	return "valley"
