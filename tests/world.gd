extends SceneTree
## Exercise each climate and quality level without requiring a window.
const World = preload("res://game/world/battlefield.gd")
const Match = preload("res://game/simulation/match.gd")
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failed = true


func capture(name: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless":
		return
	for frame in 5:
		await RenderingServer.frame_post_draw
	var path := "user://world-%s.png" % name
	check(root.get_texture().get_image().save_png(path) == OK, "Screenshot write")
	print(ProjectSettings.globalize_path(path))


func check_tank_art(world: World) -> void:
	var sim := world.sim
	var home: Vector2i = sim.players[0].home
	for kind in ["armour", "sentinel", "mammoth"]:
		var tank := sim.add(kind, 0, home + Vector2i(3, 3))
		tank.heading = 0.
		tank.previous_heading = 0.
		world.sync(1.)
		var batch: World.UnitBatches.Batch = world.troops.groups[kind][0]
		var west := world.uses_western_art(0)
		var crops: PackedVector4Array = batch.paint.get_shader_parameter("crops")
		var index := world.troops.slots[tank.id] * world.troops.STRIDE
		check(crops[1] == world.art.mobile_frame(kind, 1, -1, west).crop(), kind + " painted tank frame")
		tank.aim = PI / 4.
		tank.fired = sim.tick
		world.sync(1.)
		var heading := world.troops.state.data[index + 1]
		check(is_equal_approx(heading.w, tank.aim) and heading.z == tank.last_aim, kind + " aim when stationary")
		check(crops[2] == world.art.mobile_frame(kind, 2, -1, west).crop(), kind + " turned frame")
		sim.remove(tank)


func check_miner_art(world: World) -> void:
	var sim := world.sim
	var pos: Vector2i = sim.players[0].home + Vector2i(3, 3)
	for side in 2:
		var miner := sim.add("miner", side, pos)
		var western := world.uses_western_art(side)
		for facing in 8:
			miner.heading = (facing - 1) * PI / 4.
			miner.previous_heading = miner.heading
			world.sync(1.)
			var batch: World.UnitBatches.Batch = world.troops.groups.miner[side]
			var frame := world.art.mobile_frame("miner", facing, -1, western)
			var crops: PackedVector4Array = batch.paint.get_shader_parameter("crops")
			var shapes: PackedVector4Array = batch.paint.get_shader_parameter("shapes")
			var sheet := "alternate" if shapes[facing].w else "atlas"
			check(crops[facing] == frame.crop(), "Miner uses painted direction %d" % facing)
			check(batch.paint.get_shader_parameter(sheet) == frame.atlas, "Miner uses correct sheet")
			if facing == 1:
				check(frame.atlas == world.art.sheet("miner", western), "Miner matches factory portrait")
		sim.remove(miner)


func check_formation(world: World) -> void:
	var sim := world.sim
	var home: Vector2i = sim.players[0].home
	var troops := []
	for i in 160:
		var soldier := sim.add("infantry", 0, home + Vector2i(i % 10 - 5, i / 10 - 4))
		troops.append(soldier)
	world.sync(1.)
	var batch: World.UnitBatches.Batch = world.troops.groups.infantry[0]
	var group := batch.instances
	check(world.troops.state.rows >= 2, "Growing the formation crosses a texture row")
	var revision := world.troops.revision
	var last := world.troops.slots[troops.back().id] * world.troops.STRIDE
	check(world.troops.state.data[last + 2].y == troops.back().id, "Last soldier has a distinct record")
	world.sync(.25, true)
	check(revision == world.troops.revision and world.troops.timing.x == .25, "Reuse the snapshot between ticks")
	var focus := world.focus
	world.focus += Vector2(4, 0)
	world.sync(.75, true)
	check(world.troops.revision > revision, "Moving the camera refreshes visibility while paused")
	world.focus = focus
	world.sync(1.)
	var count := group.visible_instance_count
	check(count >= troops.size(), "Growing the formation preserves its earlier members")
	var shadows := world.troops.shadows.instances.visible_instance_count
	for i in 20:
		troops[i].aboard = 1
	world.sync(1.)
	check(group.visible_instance_count == count - 20, "Passengers leave the visible formation")
	check(world.troops.shadows.instances.visible_instance_count == shadows - 20, "Hide passenger shadows")
	var fallen: Match.E = troops.back()
	fallen.hp = 0
	sim.hit.emit(troops[50], fallen.pos, fallen)
	sim.remove(fallen)
	world.sync(.5)
	check(group.visible_instance_count == count - 20, "Hold the final pose until the shot lands")
	sim.tick += 5
	world.sync(1.)
	check(group.visible_instance_count == count - 21, "Remove the model after impact")
	check(not batch.held.has(fallen.id) and not world.troops.slots.has(fallen.id), "Release the final pose")


func check_aircraft(world: World) -> void:
	var sim := world.sim
	var home: Vector2i = sim.players[0].home
	var fleet: Array[Match.E] = []
	for kind in Match.C.FLYERS:
		var plane := sim.add(kind, 0, home + Vector2i(3 * fleet.size() - 3, 3))
		plane.previous_altitude = .5
		plane.altitude = 1.5
		plane.previous_bank = -.125
		plane.bank = .25
		fleet.append(plane)
	world.sync(.5)
	var units := world.troops
	check(units.air_shadows.instances.visible_instance_count == fleet.size(), "Aircraft cast individual shadows")
	for plane in fleet:
		var slot := units.slots[plane.id]
		check(slot >= units.air_shadows.first, "Air and ground shadow slots are disjoint")
		var action := units.state.data[slot * units.STRIDE + 2]
		check(action.x == -.125 and action.z == .25 and action.y == plane.id, "Interpolated bank and marker ID")
		var height := units.state.data[slot * units.STRIDE + 3]
		check(height.x == .5 and height.y == 1.5, "Aircraft altitude data")
	await capture("aircraft")
	for plane in fleet:
		sim.remove(plane)
	world.sync(.75)
	check(units.air_shadows.instances.visible_instance_count == 0, "Remove aircraft shadows")


func check_street(world: World) -> void:
	var life := world.life
	var lanes := 0
	for r in life.routes:
		if r.kind not in life.PARKED:
			continue
		var path: Curve2D = r.curve
		check(path != null, "Traffic follows the curved road")
		if not path:
			continue
		lanes += 1
		for i in 100:
			var p := path.sample_baked(r.distance * i / 100.)
			var lane := p.y - world.Landscape.bend(p.x, world.sim.field.size)
			check(absf(absf(lane) - .54) < .03, "Car stays in its lane")
	check(lanes >= 2, "Traffic in both directions")
	life.route("civilian", Vector2(10, 10), Vector2(12, 10), .5, 0., false)
	var route: Dictionary = life.routes.back()
	var paused := life.walk_pose(route, 4.4)
	check(is_equal_approx(paused.x, 12.) and paused.w == 0., "Walker pauses before turning")
	check(life.walk_pose(route, 5.4).x < 12., "Walker heads back")
	life.update(world, 6.)
	life.alarm(Vector2(13, 10))
	check(life.walk_pose(route, 9.).x == 10., "Walker takes cover")
	check(life.walk_pose(route, 16.01).x < 10.01, "Walker resumes from cover")
	life.routes.pop_back()


func run() -> void:
	for map in 5:
		var level := [1, 2, 2, 0, 1][map] as int
		var sim := Match.new(map, 0, 3, -1)
		check(sim.deploy(0), "Deployment")
		var home: Vector2i = sim.players[0].home
		var corner := home + Vector2i(-5, -2)
		var power := sim.add("power", 0, corner)
		sim.add("refinery", 0, home + Vector2i(4, -3))
		var miner := sim.add("miner", 0, home + Vector2i(-3, 4))
		sim.order(miner, "move", home + Vector2i(6, 4))
		var scout := sim.add("ranger", 0, home + Vector2i(-3, 3))
		sim.order(scout, "move", home + Vector2i(6, 3))
		sim.update_vision()
		var world := World.new()
		world.quality = {
			"effects": level, "animation": level, "shadows": level, "vegetation": level
		}
		root.add_child(world)
		world.setup(sim)
		world.zoom = 2.
		world.orient()
		check(world.effects.assemblies.has(power.id), "Power assembly")
		check(world.effects.assemblies[power.id].crew.size() == level, "Assembly workers")
		check((world.atmosphere.tracks != null) == (level > 0), "Track budget")
		check(world.wind_materials.is_empty() == (level == 0), "Wind budget")
		for tick in 46:
			sim.step()
			world.sync(.5)
			if tick == 10:
				var slot := world.troops.slots[scout.id] * world.troops.STRIDE
				var batch: World.UnitBatches.Batch = world.troops.groups.ranger[0]
				var crops: PackedVector4Array = batch.paint.get_shader_parameter("crops")
				check(world.troops.state.data[slot + 3].w < 0., "Infantry has a walk cycle")
				check(world.troops.state.data[slot + 2].x > 0., "National infantry stride")
				check(crops[8] != crops[13] and crops[8] == crops[14], "National infantry walk frames")
				await capture("assembly-%d" % map)
		check(world.effects.assemblies.is_empty(), "Completed assemblies")
		if level:
			check(world.atmosphere.tracks.visible_instance_count > 0, "Moving vehicle tracks")
			var clouds := world.effects.dust
			check(not clouds.is_empty() and clouds.size() <= 14, "Bounded vehicle dust batches")
		else:
			check(world.effects.dust.is_empty(), "Disable dust with effects")
		for stage in [1, 2, 0]:
			power.hp = power.max_hp * [1., .5, .22][stage]
			sim.step()
			world.sync(.5)
			check(world.views[power.id].get_meta("damage", 0) == stage, "Damage and repair stages")
			if stage == 2:
				await capture("damage-%d" % map)
		power.hp = 0
		sim.hit.emit(miner, power.pos, power)
		sim.remove(power)
		for tick in 5:
			sim.step()
			world.sync(.5)
		check(world.rubble.size() == 1, "Rubble after impact")
		await capture("rubble-%d" % map)
		sim.add("power", 0, corner - Vector2i.ONE)
		sim.step()
		world.sync(.5)
		check(world.rubble.is_empty(), "Building over rubble")
		if map == 0:
			check_tank_art(world)
			check_miner_art(world)
			await check_aircraft(world)
			check_formation(world)
		if map == 1:
			check_street(world)
		world.queue_free()
		await process_frame
	print("World checks ", "failed" if failed else "passed")
	quit(int(failed))
