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
		var view := world.views[tank.id] as MeshInstance3D
		var color: int = sim.seats[0].color
		var west := world.uses_western_art(0)
		check(view.mesh == world.art.moving(kind, color, 1, -1, west), kind + " painted tank frame")
		tank.aim = PI / 4.
		tank.fired = sim.tick
		world.sync(1.)
		check(
			view.mesh == world.art.moving(kind, color, 2, -1, west), kind + " turns when stationary"
		)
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
			var view := world.views[miner.id] as MeshInstance3D
			var mesh := world.art.moving("miner", sim.seats[side].color, facing, -1, western)
			check(view.mesh == mesh, "Miner uses painted direction %d" % facing)
			if facing == 1:
				var mat := mesh.surface_get_material(0) as ShaderMaterial
				check(
					mat.get_shader_parameter("atlas") == world.art.sheet("miner", western),
					"Miner matches factory portrait"
				)
		sim.remove(miner)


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
				check(
					world.views[scout.id].get_meta("pose", -1) % 10 in [0, 1, 2, 3, 4, 5],
					"National infantry walk cycle"
				)
				await capture("assembly-%d" % map)
		check(world.effects.assemblies.is_empty(), "Completed assemblies")
		if level:
			check(world.atmosphere.tracks.visible_instance_count > 0, "Moving vehicle tracks")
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
		if map == 1:
			check_street(world)
		world.queue_free()
		await process_frame
	print("World checks ", "failed" if failed else "passed")
	quit(int(failed))
