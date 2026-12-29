extends SceneTree

# godot --headless --path . --script res://tools/fuji_bake.gd
# Terrain3D reçoit la carte de hauteurs puis exporte le relief au format ArrayMesh.
const ORIGIN = Vector2i(-128, -192)
const SIZE = Vector2i(256, 128)
const PEAK = Vector2(-9.5, -118.)
const FOOT = Vector2(70., 54.)
const OUTPUT = "res://world/fuji_mesh.res"

var strata := FastNoiseLite.new()
var rock := FastNoiseLite.new()

func _initialize():
	bake.call_deferred()

func bake():
	if not ClassDB.class_exists(&"Terrain3D"):
		printerr("Terrain3D doit être chargé pour cuire le mont Fuji.")
		quit(1)
		return
	strata.seed = 3712
	strata.frequency = .054
	strata.fractal_octaves = 3
	rock.seed = 801
	rock.frequency = .18
	rock.fractal_octaves = 3
	var map := Image.create_empty(SIZE.x, SIZE.y, false, Image.FORMAT_RF)
	for j in SIZE.y:
		for i in SIZE.x:
			map.set_pixel(i, j, Color(relief(Vector2(ORIGIN + Vector2i(i, j))), 0., 0.))
	var terrain: Node3D = ClassDB.instantiate(&"Terrain3D")
	terrain.vertex_spacing = 1.
	terrain.collision_mode = 0
	terrain.free_editor_textures = false
	root.add_child(terrain)
	terrain.region_size = 64
	terrain.data.import_images([map, null, null], Vector3(ORIGIN.x, 0., ORIGIN.y))
	var baked: Mesh = terrain.bake_mesh(1, 0)
	if baked == null or baked.get_surface_count() == 0:
		printerr("Terrain3D n’a produit aucun maillage.")
		quit(1)
		return
	var arrays := baked.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	colors.resize(vertices.size())
	for i in vertices.size():
		colors[i] = pigment(vertices[i], normals[i])
	var painted := []
	painted.resize(Mesh.ARRAY_MAX)
	painted[Mesh.ARRAY_VERTEX] = vertices
	painted[Mesh.ARRAY_COLOR] = colors
	painted[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, painted)
	var error := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Fuji · ", vertices.size(), " sommets · ", mesh.get_aabb(), " · ", error_string(error))
	quit(error)

func relief(p: Vector2) -> float:
	var q := (p - PEAK) / FOOT
	var angle := q.angle()
	var raw_radius := q.length()
	var radius := raw_radius * (1. + .046 * sin(angle * 3. + .6) + .023 * cos(angle * 6. - .9))
	var ribs := sin(13. * angle + raw_radius * 8.) * .79 + cos(23. * angle - raw_radius * 5.) * .37
	var slope := -8.5 + 61.0 * pow(maxf(0., 1. - maxf(.087, radius)), 1.75)
	slope -= 1.9 * exp(-pow(raw_radius / .055, 2.))
	slope += .55 * sin(q.x * 23. + .8) * (1. - smoothstep(.042, .16, raw_radius))
	slope += (ribs + strata.get_noise_2dv(p) * 2.15) * smoothstep(.058, .26, raw_radius) * (1. - smoothstep(.68, 1.07, raw_radius))
	slope += rock.get_noise_2dv(p) * .63 * (1. - smoothstep(.77, 1.05, raw_radius))
	# Le creux de Hōei marque la pente au sud-est, sous le bord de neige.
	var hoei := (q - Vector2(.34, .27)) / Vector2(.18, .16)
	slope += (2.1 * exp(-hoei.length_squared() * 1.4) - 2.5 * exp(-hoei.length_squared() * 4.5))
	var east := hill(p, Vector2(44., -128.), Vector2(52., 31.), 19.)
	var west := hill(p, Vector2(-67., -127.), Vector2(63., 35.), 22.)
	var foothills := maxf(east, west) + strata.get_noise_2dv(p) * 1.45
	return maxf(slope, foothills)

func hill(p: Vector2, center: Vector2, span: Vector2, height: float) -> float:
	var r := ((p - center) / span).length()
	return -8.5 + height * pow(maxf(0., 1. - r * r), 2.35)

func pigment(p: Vector3, normal: Vector3) -> Color:
	var q := (Vector2(p.x, p.z) - PEAK) / FOOT
	var angle := q.angle()
	var lit := smoothstep(-.45, .90, normal.dot(Vector3(.73, .52, -.43).normalized()))
	var strata_value := strata.get_noise_2d(p.x, p.z)
	var grain := rock.get_noise_2d(p.x, p.z)
	var stone := Color("493e64").lerp(Color("a37885"), lit)
	stone = stone.lerp(Color("6a4b64"), smoothstep(.12, .48, strata_value) * .46)
	var snowline := 31.6 + 1.65 * cos(angle * 4. + .8) + 2.55 * sin(angle * 10. - q.length() * 10.)
	snowline += strata_value * 4.8 + grain * 2.1
	var snow := smoothstep(-.68, 1.20, p.y - snowline)
	var ice := Color("a99ab9").lerp(Color("fff0d4"), lit)
	ice = ice.lerp(Color("f4d9d4"), smoothstep(34., 42., p.y) * .31)
	var surface := stone.lerp(ice, snow)
	var haze := .14 + .62 * (1. - smoothstep(-2., 32., p.y))
	return surface.lerp(Color("bd8b95"), haze)
