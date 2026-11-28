extends SceneTree

## Builder struktur pulau & pantai untuk scenes/main/main.tscn (Opsi A: Ring Pantai Keliling).
## Jalankan:
##   GODOT --headless --path . -s tools/update_main_island.gd
##
## Mempertahankan layout IslandOutline, Marker POI, Player, kamera, HUD, dan manager.
## Memperbarui:
##   - World/Visual (Water, BeachSand, Grass, CliffStone, DirtPath) dengan ring pantai keliling
##   - World/Decor (DecorTiles)
##   - World/Zones (SouthBeach, CentralSouthBeach, EastBeach, WestCliffs, NorthCliffs)
##   - World/Resources (menyelaraskan SouthBeachCoconuts + menambah EastBeachCoconuts,
##     CentralCoveCoconuts, EastChannelBamboo)

const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const WORLD_CONFIG_PATH := "res://src/data/configs/world/world_config.tres"

const DEF_COCONUT: ResourceNodeDefinition = preload("res://src/data/gathering/coconut_palm.tres")
const DEF_SMALL_ROCK: ResourceNodeDefinition = preload("res://src/data/gathering/small_rock.tres")
const DEF_BAMBOO: ResourceNodeDefinition = preload("res://src/data/gathering/bamboo_clump.tres")

const TILE_PX := 32.0
const WATER_PAD := 30


func _init() -> void:
	var code := _run()
	quit(code)


func _run() -> int:
	var packed := load(MAIN_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("Gagal memuat %s" % MAIN_SCENE_PATH)
		return 1
	var root := packed.instantiate()
	if root == null:
		push_error("Gagal instantiate %s" % MAIN_SCENE_PATH)
		return 1

	var world := root.get_node_or_null("World") as AuthoredWorld
	if world == null:
		push_error("Node World (AuthoredWorld) tidak ditemukan di %s" % MAIN_SCENE_PATH)
		root.free()
		return 1

	var outline_node := world.get_node_or_null("Zones/IslandOutline") as ZoneArea
	if outline_node == null or outline_node.polygon.size() < 3:
		push_error("Zones/IslandOutline tidak valid")
		root.free()
		return 1

	var outline: PackedVector2Array = outline_node.polygon.duplicate()
	print("1/4 Memperbarui Zones & Resources...")
	_update_zones(root, world)
	_update_resources(root, world)

	var west_ford_poly: PackedVector2Array = _get_zone_poly(world, "WestChannelFord")
	var east_ford_poly: PackedVector2Array = _get_zone_poly(world, "EastChannelFord")
	var ne_mound_poly: PackedVector2Array = _get_zone_poly(world, "NEMound")
	var nw_cliff_poly: PackedVector2Array = _get_zone_poly(world, "NWCliff")

	print("2/4 Menghitung grid pantai keliling (Opsi A)...")
	_rebuild_visuals(world, outline, west_ford_poly, east_ford_poly, ne_mound_poly, nw_cliff_poly)

	print("3/4 Validasi WorldValidator...")
	var cfg: WorldConfig = load(WORLD_CONFIG_PATH)
	if cfg == null:
		cfg = WorldConfig.new()
	var source := world.make_source(cfg.cell_size)
	var results := WorldValidator.validate(source, cfg)
	print(WorldValidator.format_report(results))
	var errors := 0
	for entry in results:
		if String(entry.get("severity", "")) == "ERROR":
			errors += 1
	if errors > 0:
		push_error("Validasi gagal dengan %d ERROR — tidak menyimpan scene." % errors)
		root.free()
		return 1

	print("4/4 Menyimpan %s..." % MAIN_SCENE_PATH)
	var out_packed := PackedScene.new()
	var pack_err := out_packed.pack(root)
	if pack_err != OK:
		push_error("PackedScene.pack gagal: %s" % error_string(pack_err))
		root.free()
		return 1
	var save_err := ResourceSaver.save(out_packed, MAIN_SCENE_PATH)
	root.free()
	if save_err != OK:
		push_error("ResourceSaver.save gagal: %s" % error_string(save_err))
		return 1

	print("Selesai! Struktur pulau & pantai keliling tersimpan dengan 0 ERROR.")
	return 0


func _get_zone_poly(world: AuthoredWorld, zone_name: String) -> PackedVector2Array:
	var node := world.get_node_or_null("Zones/" + zone_name) as Polygon2D
	if node == null:
		return PackedVector2Array()
	return node.polygon.duplicate()


# --- Zones & Resources ------------------------------------------------------

func _update_zones(root: Node, world: AuthoredWorld) -> void:
	var zones := world.get_node("Zones")

	# SouthBeach: ujung selatan lobe Barat Daya (sekitar SignalBeacon)
	var south_poly := PackedVector2Array([
		Vector2(-6200, 3400), Vector2(-1500, 3400),
		Vector2(-1500, 5900), Vector2(-6200, 5900),
	])
	_upsert_zone(root, zones, "SouthBeach", south_poly, WorldZoneType.Zone.SOUTH_BEACH, 0)

	# CentralSouthBeach: teluk pantai selatan tepat di bawah Camp (same zone = SOUTH_BEACH, priority 0)
	var central_cove_poly := PackedVector2Array([
		Vector2(-2100, 1250), Vector2(1800, 1250),
		Vector2(1800, 2100), Vector2(-2100, 2100),
	])
	_upsert_zone(root, zones, "CentralSouthBeach", central_cove_poly, WorldZoneType.Zone.SOUTH_BEACH, 0)

	# EastBeach: pantai keliling lobe Timur
	var east_poly := PackedVector2Array([
		Vector2(2850, -1550), Vector2(6250, -1550),
		Vector2(6250, 2750), Vector2(2850, 2750),
	])
	_upsert_zone(root, zones, "EastBeach", east_poly, WorldZoneType.Zone.EAST_BEACH, 1)

	# WestCliffs: tebing pesisir barat lobe Barat Daya
	var west_poly := PackedVector2Array([
		Vector2(-6250, -2650), Vector2(-3850, -2650),
		Vector2(-3850, 3400), Vector2(-6250, 3400),
	])
	_upsert_zone(root, zones, "WestCliffs", west_poly, WorldZoneType.Zone.WEST_CLIFFS, 2)

	# NorthCliffs: pesisir utara berbatu di ujung lobe Tengah-Utara
	var north_poly := PackedVector2Array([
		Vector2(-2550, -4850), Vector2(2850, -4850),
		Vector2(2850, -2950), Vector2(-2550, -2950),
	])
	_upsert_zone(root, zones, "NorthCliffs", north_poly, WorldZoneType.Zone.WEST_CLIFFS, 3)

	# Rapikan lebar kedua selat (RIVER) agar 1:1 dengan visual air dangkal (tidak melebar ke pasir kering)
	var west_ford := zones.get_node_or_null("WestChannelFord") as ZoneArea
	if west_ford != null:
		west_ford.polygon = PackedVector2Array([
			Vector2(-2550, 600), Vector2(-2050, 600),
			Vector2(-2050, 1750), Vector2(-2550, 1750),
		])
	var east_ford := zones.get_node_or_null("EastChannelFord") as ZoneArea
	if east_ford != null:
		east_ford.polygon = PackedVector2Array([
			Vector2(2100, -450), Vector2(2700, -450),
			Vector2(2700, 950), Vector2(2100, 950),
		])


func _upsert_zone(
	root: Node,
	zones_parent: Node,
	zone_name: String,
	poly: PackedVector2Array,
	zone_type: WorldZoneType.Zone,
	prio: int
) -> ZoneArea:
	var area := zones_parent.get_node_or_null(zone_name) as ZoneArea
	if area == null:
		area = ZoneArea.new()
		area.name = zone_name
		zones_parent.add_child(area)
		area.owner = root
	area.polygon = poly
	area.zone = zone_type
	area.priority = prio
	area.walkable = true
	area.build_rule = ZoneArea.BuildRule.DEFAULT
	area.is_island_outline = false
	var base_color := WorldZoneType.color(int(zone_type))
	area.color = Color(base_color.r, base_color.g, base_color.b, 0.35)
	return area


func _update_resources(root: Node, world: AuthoredWorld) -> void:
	var res_parent := world.get_node("Resources")

	# Selaraskan SouthBeachCoconuts agar tepat di daratan pantai selatan (kurangi shortfall)
	var south_res := res_parent.get_node_or_null("SouthBeachCoconuts") as ResourceArea
	if south_res != null:
		south_res.polygon = PackedVector2Array([
			Vector2(-5600, 3550), Vector2(-1900, 3550),
			Vector2(-1900, 5500), Vector2(-5600, 5500),
		])

	# Teluk Selatan Camp: beberapa pohon kelapa di pantai dekat Camp
	_upsert_resource_area(root, res_parent, "CentralCoveCoconuts", PackedVector2Array([
		Vector2(-1800, 1300), Vector2(1400, 1300),
		Vector2(1400, 1900), Vector2(-1800, 1900),
	]), [_make_entry(DEF_COCONUT, 6)], 90.0)

	# Pantai Timur: kelapa & batu pantai
	_upsert_resource_area(root, res_parent, "EastBeachCoconuts", PackedVector2Array([
		Vector2(3050, -1300), Vector2(5900, -1300),
		Vector2(5900, 2450), Vector2(3050, 2450),
	]), [_make_entry(DEF_COCONUT, 14), _make_entry(DEF_SMALL_ROCK, 8)], 85.0)

	# Selat Timur: rumpun bambu di tepi EastChannelFord
	_upsert_resource_area(root, res_parent, "EastChannelBamboo", PackedVector2Array([
		Vector2(1850, -450), Vector2(2950, -450),
		Vector2(2950, 950), Vector2(1850, 950),
	]), [_make_entry(DEF_BAMBOO, 12)], 80.0)


func _upsert_resource_area(
	root: Node,
	parent: Node,
	area_name: String,
	poly: PackedVector2Array,
	entries: Array[ResourceSpawnEntry],
	spacing: float
) -> ResourceArea:
	var area := parent.get_node_or_null(area_name) as ResourceArea
	if area == null:
		area = ResourceArea.new()
		area.name = area_name
		parent.add_child(area)
		area.owner = root
	area.polygon = poly
	area.entries = entries
	area.min_spacing = spacing
	area.enabled = true
	area.color = Color(0.9, 0.55, 0.2, 0.3)
	return area


func _make_entry(def: ResourceNodeDefinition, count: int) -> ResourceSpawnEntry:
	var entry := ResourceSpawnEntry.new()
	entry.definition = def
	entry.count = count
	return entry


# --- Visual TileMapLayers ---------------------------------------------------

func _rebuild_visuals(
	world: AuthoredWorld,
	outline: PackedVector2Array,
	west_ford: PackedVector2Array,
	east_ford: PackedVector2Array,
	ne_mound: PackedVector2Array,
	nw_cliff: PackedVector2Array
) -> void:
	var visual := world.get_node("Visual")
	var water_layer := visual.get_node("Water") as TileMapLayer
	var beach_layer := visual.get_node("BeachSand") as TileMapLayer
	var grass_layer := visual.get_node("Grass") as TileMapLayer
	var cliff_layer := visual.get_node("CliffStone") as TileMapLayer
	var path_layer := visual.get_node("DirtPath") as TileMapLayer
	var decor_layer := world.get_node("Decor/DecorTiles") as TileMapLayer

	_ensure_atlas_tiles(beach_layer.tile_set, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3),
		Vector2i(1, 4), Vector2i(2, 4), Vector2i(3, 4),
		Vector2i(1, 5), Vector2i(2, 5), Vector2i(3, 5),
	])
	_ensure_atlas_tiles(grass_layer.tile_set, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2),
		Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5),
		Vector2i(0, 6), Vector2i(1, 6), Vector2i(2, 6),
	])
	_ensure_atlas_tiles(cliff_layer.tile_set, [
		Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0),
		Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1),
		Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 2),
	])
	_ensure_atlas_tiles(decor_layer.tile_set, [
		Vector2i(3, 0), Vector2i(4, 0),
		Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(8, 1),
		Vector2i(6, 2), Vector2i(7, 2),
	])

	water_layer.clear()
	beach_layer.clear()
	grass_layer.clear()
	cliff_layer.clear()
	path_layer.clear()
	decor_layer.clear()

	# Hitung bounds outline dalam koordinat tile
	var bounds := _poly_bounds(outline)
	var min_cx := int(floor(bounds.position.x / TILE_PX)) - 2
	var max_cx := int(ceil(bounds.end.x / TILE_PX)) + 2
	var min_cy := int(floor(bounds.position.y / TILE_PX)) - 2
	var max_cy := int(ceil(bounds.end.y / TILE_PX)) + 2

	# 1) Water: isi lautan luas di sekeliling pulau
	for cy in range(min_cy - WATER_PAD, max_cy + WATER_PAD + 1):
		for cx in range(min_cx - WATER_PAD, max_cx + WATER_PAD + 1):
			var variant := (absi(cx * 3 + cy * 5)) % 4
			water_layer.set_cell(Vector2i(cx, cy), 0, Vector2i(variant, 0))

	# 2) Klasifikasi setiap tile daratan di dalam IslandOutline (+ pad pantai luar agar
	#    bibir pasir visual tepat bertemu CoastCollision dan pemain tidak bisa menginjak air laut)
	var sand_cells := {}
	var inside_land_cells := {}
	var grass_cells := {}
	var cliff_cells := {}
	var ford_cells := {}

	for cy in range(min_cy, max_cy + 1):
		var wy := (float(cy) + 0.5) * TILE_PX
		for cx in range(min_cx, max_cx + 1):
			var wx := (float(cx) + 0.5) * TILE_PX
			var p := Vector2(wx, wy)
			var cell := Vector2i(cx, cy)
			var is_inside := Geometry2D.is_point_in_polygon(p, outline)
			var dist := _distance_to_polygon_edge(p, outline)

			if not is_inside:
				# Tambahkan 1 cincin pasir tepi tepat di luar IslandOutline agar tile rounded edge
				# berada di luar CoastCollision, bukan memakan area walkable di dalam pulau.
				if dist <= 38.0:
					var out_west_ford := west_ford.size() >= 3 and Geometry2D.is_point_in_polygon(p, west_ford)
					var out_east_ford := east_ford.size() >= 3 and Geometry2D.is_point_in_polygon(p, east_ford)
					if not out_west_ford and not out_east_ford:
						sand_cells[cell] = true
				continue

			var wobble := sin(wx * 0.0045 + wy * 0.0031) * 48.0 + cos(wx * 0.008 - wy * 0.006) * 24.0

			# Cek selat dangkal (WestChannelFord & EastChannelFord):
			# 100% area zona RIVER harus terlihat sebagai air (jangan ditimpa pasir kering)
			# agar tidak ada tile pasir yang punya behaviour sungai/wading.
			var in_west_ford := west_ford.size() >= 3 and Geometry2D.is_point_in_polygon(p, west_ford)
			var in_east_ford := east_ford.size() >= 3 and Geometry2D.is_point_in_polygon(p, east_ford)
			if in_west_ford or in_east_ford:
				ford_cells[cell] = true
				continue

			# Semua tile daratan non-ford punya alas BeachSand solid (ring pantai keliling utuh)
			sand_cells[cell] = true
			inside_land_cells[cell] = true

			# Cek obstacle tebing/bukit solid (NWCliff & NEMound)
			var in_nw_cliff := nw_cliff.size() >= 3 and Geometry2D.is_point_in_polygon(p, nw_cliff)
			var in_ne_mound := ne_mound.size() >= 3 and Geometry2D.is_point_in_polygon(p, ne_mound)
			if in_nw_cliff or in_ne_mound:
				grass_cells[cell] = true
				cliff_cells[cell] = true
				continue

			# Tentukan kedalaman pantai & karakter pesisir (Opsi A)
			var is_south_beach := (wx < -1400.0 and wy > 3400.0)
			var is_east_beach := (wx > 2750.0)
			var is_central_cove := (wx > -2100.0 and wx < 1850.0 and wy > 1150.0)
			var is_west_cliff_coast := (wx < -3800.0 and wy > -2650.0 and wy < 3400.0)
			var is_north_cliff_coast := (wy < -2900.0 and wx > -2600.0 and wx < 2850.0)

			# Lebar sabuk pasir dari bibir laut (px)
			var sand_depth := 180.0
			if is_south_beach:
				sand_depth = 520.0
			elif is_east_beach:
				sand_depth = 420.0
			elif is_central_cove:
				sand_depth = 300.0
			elif is_west_cliff_coast:
				sand_depth = 90.0
			elif is_north_cliff_coast:
				sand_depth = 105.0

			# Tepian sekitar selat dibuat lebih berpasir
			var near_west_ford := absf(wx - (-2300.0)) < 580.0 and wy > 400.0 and wy < 1950.0
			var near_east_ford := absf(wx - 2400.0) < 720.0 and wy > -650.0 and wy < 1150.0
			if near_west_ford or near_east_ford:
				sand_depth = maxf(sand_depth, 240.0)

			var effective_dist := dist + wobble
			if effective_dist >= sand_depth:
				grass_cells[cell] = true
				# Sabuk tebing berbatu di pesisir Barat & Utara
				if is_west_cliff_coast and effective_dist < sand_depth + 270.0:
					cliff_cells[cell] = true
				elif is_north_cliff_coast and effective_dist < sand_depth + 220.0:
					cliff_cells[cell] = true

	# Pastikan area sekitar Camp tetap rumput rapi (tidak kepotong wobble pantai)
	for cy in range(-36, 37):
		for cx in range(-38, 39):
			var p := Vector2((float(cx) + 0.5) * TILE_PX, (float(cy) + 0.5) * TILE_PX)
			if p.length() < 1120.0 and sand_cells.has(Vector2i(cx, cy)):
				grass_cells[Vector2i(cx, cy)] = true

	# 3) Paint BeachSand (solid penuh di dalam IslandOutline, rounded edge hanya di cincin luar)
	for cell in sand_cells.keys():
		var atlas := _pick_sand_tile(cell, sand_cells, inside_land_cells)
		beach_layer.set_cell(cell, 0, atlas)

	# 4) Paint Grass (3x3 edge autotile terhadap pasir/laut)
	for cell in grass_cells.keys():
		var atlas := _pick_grass_tile(cell, grass_cells)
		grass_layer.set_cell(cell, 0, atlas)

	# 5) Paint CliffStone (3x3 cliff autotile)
	for cell in cliff_cells.keys():
		var atlas := _pick_3x3_tile(cell, cliff_cells, Vector2i(0, 0))
		cliff_layer.set_cell(cell, 0, atlas)

	# 6) Paint DirtPath (jalur navigasi utama antar POI & pantai)
	var path_cells := {}
	_carve_path(path_cells, [
		Vector2(0, 64), Vector2(-100, -220), Vector2(-200, -500),
	], 1, grass_cells, cliff_cells)
	_carve_path(path_cells, [
		Vector2(0, 64), Vector2(80, 680), Vector2(120, 1250), Vector2(100, 1520),
	], 1, grass_cells, cliff_cells)
	_carve_path(path_cells, [
		Vector2(0, 64), Vector2(-900, 420), Vector2(-1800, 950), Vector2(-2300, 1150),
	], 1, grass_cells, cliff_cells)
	_carve_path(path_cells, [
		Vector2(-2650, 1450), Vector2(-3100, 2350), Vector2(-3250, 3450), Vector2(-3200, 4680),
	], 1, grass_cells, cliff_cells)
	_carve_path(path_cells, [
		Vector2(0, 64), Vector2(1050, 180), Vector2(1900, 220),
	], 1, grass_cells, cliff_cells)
	_carve_path(path_cells, [
		Vector2(2900, 300), Vector2(3750, 480), Vector2(4550, 650),
	], 1, grass_cells, cliff_cells)

	for cell in path_cells.keys():
		var h := absi(cell.x * 13 + cell.y * 7) % 6
		var atlas := Vector2i(h % 3, h / 3)
		path_layer.set_cell(cell, 0, atlas)

	# 7) Paint DecorTiles (bunga, semak kecil, batu hias di tepi pantai & tebing)
	var flower_tiles: Array[Vector2i] = [Vector2i(6, 2), Vector2i(7, 2), Vector2i(5, 1), Vector2i(6, 1)]
	var rock_tiles: Array[Vector2i] = [Vector2i(7, 1), Vector2i(8, 1)]
	var mushroom_tiles: Array[Vector2i] = [Vector2i(3, 0), Vector2i(4, 0)]

	for cell in sand_cells.keys():
		if path_cells.has(cell) or ford_cells.has(cell):
			continue
		var p := Vector2((float(cell.x) + 0.5) * TILE_PX, (float(cell.y) + 0.5) * TILE_PX)
		if p.length() < 340.0:
			continue # Jaga pusat Camp bersih
		var r := _hash01(cell.x, cell.y, 91)
		if cliff_cells.has(cell):
			if r < 0.025:
				decor_layer.set_cell(cell, 0, rock_tiles[absi(cell.x + cell.y) % rock_tiles.size()])
		elif grass_cells.has(cell):
			if r < 0.018:
				decor_layer.set_cell(cell, 0, flower_tiles[absi(cell.x * 3 + cell.y) % flower_tiles.size()])
			elif r < 0.024 and p.length() > 1300.0:
				decor_layer.set_cell(cell, 0, mushroom_tiles[absi(cell.x + cell.y * 2) % mushroom_tiles.size()])
		else:
			# Area pantai pasir: sedikit batu pantai kecil di dekat perbatasan rumput
			if r < 0.012:
				decor_layer.set_cell(cell, 0, rock_tiles[absi(cell.x + cell.y) % rock_tiles.size()])


func _ensure_atlas_tiles(tile_set: TileSet, coords: Array[Vector2i]) -> void:
	if tile_set == null or tile_set.get_source_count() == 0:
		return
	var src := tile_set.get_source(0) as TileSetAtlasSource
	if src == null:
		return
	for c in coords:
		if not src.has_tile(c):
			src.create_tile(c)


func _pick_sand_tile(cell: Vector2i, grid: Dictionary, solid_cells: Dictionary) -> Vector2i:
	if solid_cells.has(cell):
		var h := absi(cell.x * 11 + cell.y * 17) % 6
		return Vector2i(h % 3, h / 3)
	var n := grid.has(cell + Vector2i(0, -1))
	var s := grid.has(cell + Vector2i(0, 1))
	var w := grid.has(cell + Vector2i(-1, 0))
	var e := grid.has(cell + Vector2i(1, 0))
	if n and s and w and e:
		var h := absi(cell.x * 11 + cell.y * 17) % 6
		return Vector2i(h % 3, h / 3)
	# Pakai blok 3x3 rounded di Tilled Dirt.png pada (1,3)..(3,5) hanya di cincin luar laut
	return _pick_3x3_tile(cell, grid, Vector2i(1, 3))


func _pick_grass_tile(cell: Vector2i, grid: Dictionary) -> Vector2i:
	var n := grid.has(cell + Vector2i(0, -1))
	var s := grid.has(cell + Vector2i(0, 1))
	var w := grid.has(cell + Vector2i(-1, 0))
	var e := grid.has(cell + Vector2i(1, 0))
	if n and s and w and e:
		var r := _hash01(cell.x, cell.y, 43)
		if r < 0.72:
			return Vector2i(1, 1)
		elif r < 0.88:
			return Vector2i(absi(cell.x + cell.y) % 3, 5)
		else:
			return Vector2i(absi(cell.x * 2 + cell.y) % 3, 6)
	return _pick_3x3_tile(cell, grid, Vector2i(0, 0))


func _pick_3x3_tile(cell: Vector2i, grid: Dictionary, origin: Vector2i) -> Vector2i:
	var n := grid.has(cell + Vector2i(0, -1))
	var s := grid.has(cell + Vector2i(0, 1))
	var w := grid.has(cell + Vector2i(-1, 0))
	var e := grid.has(cell + Vector2i(1, 0))
	var col := 1
	if not w and e:
		col = 0
	elif not e and w:
		col = 2
	var row := 1
	if not n and s:
		row = 0
	elif not s and n:
		row = 2
	return origin + Vector2i(col, row)


func _carve_path(
	path_cells: Dictionary,
	waypoints: Array[Vector2],
	half_width: int,
	grass_cells: Dictionary,
	cliff_cells: Dictionary
) -> void:
	for i in range(waypoints.size() - 1):
		var a := waypoints[i]
		var b := waypoints[i + 1]
		var dist := a.distance_to(b)
		var steps := maxi(int(ceil(dist / (TILE_PX * 0.5))), 1)
		for s in range(steps + 1):
			var t := float(s) / float(steps)
			var p := a.lerp(b, t)
			var cx := int(floor(p.x / TILE_PX))
			var cy := int(floor(p.y / TILE_PX))
			for dy in range(-half_width, half_width + 1):
				for dx in range(-half_width, half_width + 1):
					var c := Vector2i(cx + dx, cy + dy)
					if grass_cells.has(c) and not cliff_cells.has(c):
						path_cells[c] = true


func _ford_center_distance(p: Vector2, is_west: bool) -> float:
	if is_west:
		# WestChannelFord: x in [-2700, -1900], pusat x = -2300
		return absf(p.x - (-2300.0))
	# EastChannelFord: x in [1850, 2950], pusat x = 2400
	return absf(p.x - 2400.0)


func _poly_bounds(poly: PackedVector2Array) -> Rect2:
	var min_x := INF
	var min_y := INF
	var max_x := -INF
	var max_y := -INF
	for p in poly:
		min_x = minf(min_x, p.x)
		min_y = minf(min_y, p.y)
		max_x = maxf(max_x, p.x)
		max_y = maxf(max_y, p.y)
	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))


func _distance_to_polygon_edge(p: Vector2, poly: PackedVector2Array) -> float:
	var best_sq := INF
	var count := poly.size()
	for i in count:
		var a := poly[i]
		var b := poly[(i + 1) % count]
		var ab := b - a
		var len_sq := ab.length_squared()
		var t := 0.0
		if len_sq > 0.0001:
			t = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest := a + ab * t
		var d_sq := p.distance_squared_to(closest)
		if d_sq < best_sq:
			best_sq = d_sq
	return sqrt(best_sq)


func _hash01(x: int, y: int, salt: int) -> float:
	var h := (x * 374761393 + y * 668265263 + salt * 1442695041) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10000) / 10000.0
