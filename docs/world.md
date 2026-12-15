# Battlefield rendering

The battlefield renders the simulation at its interpolated match time. Pausing freezes the wind, weather, cloud shadows, smoke and vehicle tracks. Visual workers, parked vehicles and debris have no hit boxes, orders or effect on movement, visibility or income.

Set `world.quality` before calling `world.setup(sim)`. Missing settings default to medium. Pick each setting separately.

| Setting | Low (0) | Medium (1) | High (2) |
| --- | --- | --- | --- |
| `effects` | Keep combat cues and the last 10 rubble sites | Weather, exhaust, dust trails, 768 track segments and 25 rubble sites | Denser weather, 2,048 track segments and 45 rubble sites |
| `shadows` | Retain foundation and aircraft contact marks | Ground contact shadows and moving cloud cover | Also cast directional shadows and deepen cloud cover |
| `vegetation` | Thin the smallest shrubs and grass | More tree clusters, parked vehicles, benches and planters | Denser tree clusters |
| `animation` | Stride frames, smooth movement and construction scaffolds | Wind, suspension, weight shifts and one construction worker | Two workers and subtle idle motion at close zoom |

Rain crosses temperate maps, dust blows across the desert and snow drifts over winter maps. Weather uses one camera-relative batch. The renderer collects visible vehicle tracks near the camera once per simulation tick. A second batch reuses the oldest track slots. Marks fade out after ten seconds of match time.

Buildings show damage at 66% and 33% health. Repairs reverse the damage. Destruction leaves debris when the visible impact lands. Rebuilding over any part of the original footprint removes it. Selling a structure leaves no debris.

Tanks use painted directional frames for each faction and national variant. They face their travel direction while moving and turn toward the target when firing from a standstill. Ore miners use the directional artwork from their faction’s factory portraits. The illustrated ore is static. Select a miner to see the value of the current load. Infantry use directional stride frames and react to incoming fire. Industrial sites have rotating flywheels. The wide view reduces motion detail below 0.72×. Standard zoom adds street activity. Close views above 1.35× make mechanical details easier to see.

The seven regional maps use the same grid for water, roads, rail embankments and placement. Civilian traffic, trains, boats, emergency vans and workers are visual only. Their timing follows the simulation clock. Cars follow the road tangent through bends. Pedestrians take distance-based steps, pause before turning and move to the end of their path during nearby fighting. The optional day cycle changes lighting over eight minutes and leaves unit sight unchanged.

## Verification

Run `godot --headless --script tests/world.gd` to exercise the five original maps. Run `tests/teams.gd` for regional deployment and `tests/lobby.gd` with a display for the new setup, simulator and review screens. For visual inspection, run `godot --audio-driver Dummy --script tests/world.gd -- --capture` with a display. The test prints the paths to the construction, damage and destruction screenshots under Godot's user data directory.

These checks cover rendering behavior. Verifying the 120 FPS goal requires a 1920 × 1080 match on the target PC, including a busy late-game battle. Start with medium settings and measure frame times against the 8.33 ms budget.
