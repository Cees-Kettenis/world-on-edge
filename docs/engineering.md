# Engineering plan

Start with Godot 4.7.2 and typed GDScript. Build one small map first and use the same match rules for human and computer players. The paths below describe the proposed project. Create each folder when it has a job.

## Boundaries

| Area | Owns | Example |
| --- | --- | --- |
| `game/app/` | Startup, preferences, scene transitions and match lifetime | Rematch discards the old simulation and reuses setup choices. |
| `content/` | Editable typed Resource definitions and map layouts | Germany references a production-speed effect and a factory model. |
| `game/simulation/` | Match clock, IDs, orders, grid, economy, production, capture, combat, vision and victory | An unload credits the owner exactly once. |
| `game/ai/` | Decisions based on the player's visible match state | Choose a site and issue the same capture order as a human. |
| `game/world/` | Camera, 3D models, animation, selection markers and interpolation | Display ore in the bed only when the miner holds cargo. |
| `game/ui/` | Menus, pointer interpretation, shortcuts, sidebar and results | A click requests construction and displays any rejection reason. |
| `game/audio/` | Music layers, ambience, voice queue and volume buses | Collapse ten acknowledgements into one. |
| `tests/` | Headless rules, content checks and short match scenarios | Capture a substation, lose it and verify power returns to its prior value. |

**One order path.** A click or AI decision creates an order with player ID, unit IDs, action and target. The simulation checks ownership and prerequisites when accepting an order. It debits active jobs as work advances. Track cumulative integer cost from completed ticks and debit only the difference. Never advance unfunded work. Rotate the first queue served each tick under scarce funds. Keep manual holds distinct from a lack of funds. It applies accepted changes and returns events and a player-specific view. UI, visuals and audio consume those results. A factory animation must never grant a unit. Pausing, skipping or disabling the animation cannot change production.

Start at 20 fixed ticks per second. Use integer ticks for queues and cooldowns, integer credits for money and a seeded match generator for randomness. Keep the simulation runnable without a rendered scene. Use stable IDs and a consistent order for simultaneous completions. Keep hidden state out of player views. Log starting settings, seed and accepted orders for reproducing bugs. Test the same inputs headlessly before assuming reproducibility.

Use the [base layout](skirmish.md#room-to-build) as a placement test. Load both starts on every map. Check all 400 cells are initially buildable, place the sample buildings and perimeter, fill the three remaining plots and route infantry and miners simultaneously. Check that selling releases the exact occupied cells. Keep the same grid bounds at every zoom and exclude background scenery from navigation, vision and placement.

Use one grid for terrain, footprints and route costs. Keep moving units separate from permanent obstacles. Assign nearby reachable destinations to groups and recalculate routes when exits change. Profile miners in a narrow pass before introducing specialised pathfinding.

## 120 FPS at Full HD

The target is native 1920 × 1080 at 120 FPS during normal play, including zooming. That leaves 8.33 ms per frame. Cees reports a Core i7 4700K and GeForce RTX 2060. Record the exact CPU and GPU identifiers, driver, OS, graphics settings and build revision with the first home PC run. Results from other machines are useful for spotting regressions but cannot establish a pass.

### Rendering the same base at every zoom

- Change the [orthographic camera size](https://docs.godotengine.org/en/stable/classes/class_camera3d.html#class-camera3d-property-size). Use Godot's [screen-space mesh LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html) for imported models. Inspect generated meshes for damage to rooflines, door openings and team markings.
- Switch small optional parts by projected size. Camera distance can stay constant throughout orthographic zoom. For the first factory, try showing railings above 240 pixels of projected footprint width and hiding them below 210. Test the thresholds while scrolling slowly. Calculate the common tile scale when zoom or viewport size changes. Avoid a per-frame script on every wall segment.
- Keep one shared model origin and a stable selection and collision shape. Use [mipmaps and compressed textures](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html) for 3D surfaces. Bake shallow details into normal maps. Prepare the match's close-up meshes and materials during loading and [check first-use shader compilation](https://docs.godotengine.org/en/stable/tutorials/performance/pipeline_compilations.html) so a wheel input never has to wait for a file read.
- Group repeated trees and walls into small spatial batches where profiling supports it. Godot [culls a MultiMesh as a group](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html). Keep individual wall occupancy in the simulation. Reduce decorative shadow casters and particle counts before removing useful visual cues.
- Keep the simulation at 20 ticks per second and interpolate unit motion between updates. At the target frame rate that gives six displayed frames per tick. Update selection and the camera every frame. Never let the zoom level change visibility rules, paths, ore payouts or AI decisions.

### Repeatable performance check

1. Run an exported release build at 100% render scale, uncapped with VSync off for measurement. Record the first camera sweep separately to catch loading hitches. Then repeat each 60-second sequence three times with the same seed, orders, camera path and HUD.
2. Pan across a developed base with its wall ring and both traffic lanes active. Zoom from overview through normal to close while the factory opens and a miner unloads. Repeat the zoom around the detail thresholds. Finally follow two groups through a crowded crossing with both economies and the AI running. Log total and visible units so runs are comparable.
3. For each sequence report average FPS, median, 95th and 99th percentile frame times, worst frame and frames above 16.67 ms. Check CPU, simulation tick and GPU timings separately. The proposed pass is at least 120 FPS on average and 95% of frames within 1/120 second in each normal-play run. Investigate first-use and recurring hitches even when the average passes.
4. If the CPU is late, inspect shared route searches, simultaneous AI work and draw submission. If the GPU is late, compare shadow cost, transparent effects and decorative detail. Rerun the same sequence after each change. Keep resolution and gameplay fixed for the reference test.

## Adding content

| Addition | Change | Check |
| --- | --- | --- |
| Country | Define a stable ID, side, display name, architecture set, ability reference and localisation keys. Add it to the content catalogue. | Picker, random selection, AI and mirror match use it without country-name branches. |
| Ability | Configure effect, target rules, duration, cooldown, icon, cue and AI trigger. Write a new effect only for behaviour existing ones cannot express. | Invalid activation keeps the charge. Pausing freezes the timer. Each activation has exactly one result. |
| Map | Define terrain cells, start areas, deposits, public sites, prop set, lighting and ambience. Generate preview from those cells. | Validate reachability, mirrored travel times, clear exits and build space. |
| Unit or building | Specify ID, prerequisites, producer, price, build time, footprint, attributes and presentation references. | Reject missing producers, circular dependencies, impossible footprints and duplicate IDs. |
| Public site | Define capture time, entrance, ownership effect and feedback. | Transfer it repeatedly. No income, power or healing may linger after loss. |

Treat shared definitions as read-only. Store changing values such as cargo and cooldowns in the match. Validate the catalogue before launching a match and report the offending file and ID. Keep prices and durations in one place. Generate tooltips and AI affordability checks from those values.

## Coding and review

- Use typed parameters and return values, descriptive names and small scripts with a single owner for each rule. Use snake_case for files and functions, PascalCase for named classes and UPPER_SNAKE_CASE for constants.
- Prefer direct calls for orders and signals for completed events. Pass dependencies into scenes. Keep match state out of global singletons. Add no universal event bus or plugin system up front.
- Name units explicitly, for example `cooldown_ticks` and `cost_credits`. Comment the reason behind unusual rules. Keep player-facing text in translation keys.
- Keep Godot UIDs with their sources, ignore generated editor caches and keep source artwork separate from imported game assets. Maintain an asset credits file. Document launch, test and export commands when they exist.
- For each rule change, run the affected headless scenarios and test its visible consequences in a real match. Include a regression case for any fixed exploit or duplicate reward. Update content notes when a player-facing rule changes.

## Checks before expanding

1. Import a clean checkout and load every country and map. Run a setup smoke test for all 245 combinations of player country, AI country and map at Standard difficulty, including mirrors.
2. Test cancellations, queue loss, blocked exits, ore depletion, simultaneous captures, low power recovery, pause, forced draws and rematch cleanup.
   Check that moving a miner out of range cancels a pending refinery placement without spending the charge. Test temporary power expiry after a substation changes hands and across pause and resume.
   Start a 400-credit plant with only 200 credits. It should stall halfway and automatically resume on income. Repeat with a manual hold. Verify that a second right-click refunds only actual spend once. Reopen a ready footprint after right-clicking on the field. Try an invalid tile, then place it and confirm the queue releases once. Check that only a paid refinery spawns a miner.
3. Run AI games from both starts. Look for idle economies, repeated unreachable orders, hidden information leaks and matches that never finish. Review the logs before adjusting costs.
4. Verify mouse hit areas at both zoom limits, remapped controls, readable selection in snow and all urgent feedback with audio muted. Measure frame time and simulation time separately during a crowded crossing.

## Later LAN work

Review The Cinder League's `lan_session.gd` and LAN tests for discovery, direct IP, lobby lifecycle and secure connections. Reuse applicable pieces with attribution and separate game identifiers and ports. Replace its turn-based match protocol. The host should validate orders and send only each player's visible updates. Test busy crossings on two machines before settling on the transport. Compare lobby versions, ore payouts, captures, match results, disconnects and rematches. Keep network transport outside the simulation.
