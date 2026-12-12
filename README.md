# World on Edge

Play a one-on-one skirmish against the computer on five maps. North Pass, Port Kestrel and Copper Basin are 100 × 100 cells. For more room, use the map arrows in **Skirmish** to choose **Twin Rivers** (160 × 160) or **Frostline** (200 × 200). Pick any pairing of the US, Germany, the UK, Russia, China, North Korea and Mexico. Each has a different ability. The alliances and scenarios are fictional.

## Start playing

Open `project.godot` in Godot 4.7.2 and press **F5** to run the project. For a desktop release, extract the archive and follow `START-HERE.txt`. The game runs offline. Press **F11** for fullscreen or **F10** during a match to see the frame rate.

1. Choose **Skirmish** and **Start skirmish**. The first match defaults to the US against Russia on North Pass. Choose Relaxed for a longer opening.
2. By default both sides start with **7,000 credits**. Press **D** to deploy. Click **Power plant**, wait for it to finish, then click the same portrait and left-click a green footprint on the map.
3. Add a refinery near the copper ore to start automatic deliveries. Build barracks, then press **A** or click **Special ability** under the minimap. Hover for the effect. The panel shows missing requirements and the two-minute cooldown. Build a war factory when you have both. Add a second power plant to support radar and aircraft.
4. An unclaimed oil pump sits near each base. Select an engineer and right-click a pump to capture it. Hold it for four uninterrupted seconds to complete the capture. Each captured pump pays **50 credits every five seconds** until the opponent takes it. Workshops repair nearby vehicles and substations supply power. A full miner delivers **400 credits** from regular ore or **800** from rich ore. Regular fields replenish one load every four seconds, up to four loads. Train a second miner at the war factory to fund several queues at once. Miners automatically seek reachable ore across the map, even beyond explored ground. Right-click a deposit with a miner selected to prioritise it.
5. Train medics, pathfinders and shield guards under **E Units**. Use **W Sites** for bunkers, sky guards and watchtowers. Place, hover over or select a defence to see its coverage in cells. A watchtower shows sight range. You can build the **Radar station** after barracks and the **Airfield** after the war factory. Powered radar shows enemy contacts in sight. The map always accepts orders.
6. Open **Y Air** to build a drone, strike jet or airlifter. Each 6 × 5 airfield has three bays shared by jets and airlifters. Drones use no bays. A jet returns to its bay for service after a sortie. Press **D** to recall it early or right-click the home airfield to bring a plane back. Select troops and right-click a parked airlifter to board. Fly to open ground and press **D** after landing to unload.
7. In the default mode, protect your HQ and destroy the opposing one to win. If a construction vehicle is still undeployed, it counts as its owner's HQ.

## What to try in skirmish

- The **red diamond** marks the enemy start. The minimap shows buildings near it from the opening seconds. For live vision across the whole map, play a NATO country, build a radar station and operations centre, then choose **Skywatch** under **Q Base**. Keep 65 power spare.
- The **Eastern Pact** gets **Geothermal works** for 250 power and full production speed during shortages. **Mexico** gets **Trade exchange** for 25% more credits per ore delivery. Both unlock with the operations centre.
- **Right-click an inn, warehouse or town hall** with infantry, shield guards or pathfinders to occupy it. Select the building and press **D** to evacuate. An engineer can restore a damaged building, capture a hospital or airport, take over key enemy buildings or open an extra bridge on Port Kestrel or Twin Rivers.
- For a faster opening, choose **Match Rules → Convoy**. Try alternate victory conditions, supply crates and different starting funds. With repacking enabled, select the HQ and press **D** to move it as a construction vehicle.

**Veterancy** rewards keeping individual troops, combat vehicles and jets alive. Destroy an enemy unit or armed defence to earn Veteran (+20% damage). Three kills in total earn Elite (+40% damage). One or two chevrons show the rank. Select a unit to see its progress. Both sides use the same rules, and new recruits start as Rookies.

| Input | Action |
| --- | --- |
| Left click, left drag, Shift + left click | Select, box select or toggle units. Click open ground to clear the selection |
| Select barracks, factory, airfield or captured airport, then left-click open ground | Set or move the rally flag. New units gather there. An airport drops reinforcements on explored ground. Use **Clear rally** to reset |
| Right click | Move, interact, attack or set a rally point. Cancels an active placement or route preview |
| Middle drag, arrows, wheel | Pan or zoom at the pointer |
| A | Activate your national ability. China then places a refinery near a miner |
| Q / W / E / R / Y | Base buildings, sites and defences, troops, vehicles, aircraft |
| Right click a production tile | Pause an active job, then cancel and refund. Removes a queued copy first |
| Ctrl + 1–9, number, double tap | Save, recall or centre a group |
| Ctrl + Shift, Ctrl or Alt with right click | Attack move, target a ground location or force movement |
| Ctrl + Alt + right click | Escort an ally |
| Z or Route, click points, Enter or GO | Plot a numbered route on the field or minimap. Backspace undoes a point and Esc cancels. You can also hold Z and release to send |
| Shift + right click ground or minimap | Append a waypoint to the current move order |
| Minimap | Left-click or drag to navigate. Right-click to send selected units |
| D / S / G / X | Deploy, repack, evacuate, unload or recall a jet / stop / hold position / scatter |
| H / Space / F | Home, latest alert, follow selection |
| K / L | Repair or sell a building |
| Esc | Pause, change the mix, restart or surrender |

Each unit type has its own field voice and movement sounds. Footsteps fade in when you zoom in on troops. The Effects slider controls footsteps, engines, firing and impacts. **Settings** also has independent music and radio levels. Press **Test radio** repeatedly to hear command, infantry, engineer, tank and pilot voices. The menu plays *Cold Iron*, and *Pressure* takes over in a match. See [credits](CREDITS.md) for the voice models and how to regenerate the soundtrack.

## Run from source

Use Godot 4.7.2 with Vulkan. No Python packages or external audio services are needed for play.

```sh
godot --headless --import
godot
```

The simulation runs at 20 ticks per second in [game/simulation](game/simulation). [The catalog](game/catalog.gd) defines costs, requirements, abilities and footprints. [The world renderer](game/world) places detailed isometric sprites on 3D terrain, with mipmaps for zoom, a depth buffer for overlap and batched scenery. [The UI](game/ui) sends orders and displays match state. The audio mixer plays local Ogg files.

```sh
godot --headless --script tests/rules.gd
godot --headless --script tests/duel.gd
# The last check needs a graphical session. Isolate its setup preferences on Linux.
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --script tests/play.gd
```

## Desktop releases

GitHub Actions runs [Desktop release](.github/workflows/release.yml) on demand and on pushes of tags matching `v*-alpha`. Regular branch pushes do not build packages.

- Run the workflow manually for a test build in the `world-on-edge-desktop` workflow artifact.
- To publish a release, set the numeric `config/version` in `project.godot` and push the matching tag. For example, `0.1.0` requires `v0.1.0-alpha`. A version mismatch stops the build.

The runner checks the Godot editor and export template hashes, imports the project, runs the rules and AI tests, and exports Linux x86-64, Windows x86-64 and universal macOS packages. It smoke-tests the Linux executable and includes SHA-256 checksums. The macOS build is ad-hoc signed and unnotarized.

## Current scope

This first playable build focuses on AI skirmish. LAN, campaign missions, saved matches, remapping and the full cinematic intro are future work. The camera is fixed. Units have limited facing frames and share artwork across countries. Site and building information under fog is simplified. Balance is provisional. Automated matches run shorter than the proposed 15–25 minutes. The 120 FPS target at native 1080p still needs testing on the intended RTX 2060 machine.

- [Development plan](docs/plan.md)
- [North Pass zoom studies and early art concepts](docs/concepts.md)
- [Intro, menus, art and sound](docs/presentation.md)
- [Countries, abilities, maps and economy](docs/skirmish.md)
- [Controls and future campaign](docs/design.md)
- [Code structure and testing](docs/engineering.md)
