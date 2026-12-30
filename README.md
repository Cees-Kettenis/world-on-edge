# World on Edge

Play a skirmish with up to eight commanders across fourteen maps. For a five-player match open **Skirmish → More players › Iron Curtain**. Play solo or invite a second human over a [local network](docs/lan.md). The [Double Sold campaign](docs/campaign.md) follows a missing shipment through six missions. Choose any combination of the US, Germany, the UK, Russia, China, North Korea and Mexico. Each has its own [ability, passive bonus, unit and building](docs/nations.md). The alliances and scenarios are fictional.

## Set up a skirmish

Use **+** and **−** for the player count. The first five maps are duels. **More players** switches to Iron Curtain with four AI opponents. Adding players beyond a map’s capacity automatically switches to a larger battlefield.

| Battlefield | Cells per side | Seats | Landscape |
| --- | ---: | ---: | --- |
| Port Kestrel, Copper Basin, North Pass | 100 | 2 | River crossings, desert and snow |
| Twin Rivers | 160 | 2 | Repairable crossings |
| Frostline | 200 | 2 | Mountain roads |
| Iron Curtain | 320 | 6 | Rail corridor and mill towns |
| Black Sea | 256 | 4 | Island ports |
| White Horizon | 384 | 8 | Frozen lakes and passes |
| Borderlands | 192 | 4 | Oil towns |
| Neon Harbour | 256 | 4 | Canals and warehouses |
| Broken Republic | 128 | 2 | Hill country |
| Northern Frontier | 320 | 6 | Ice shelf |
| Salt Crown | 240 | 6 | Salt lake and ridges |
| Tidal Lock | 336 | 8 | Tidal channels and shipyards |

**Teams** splits alternating seats into two groups. Adjust team letters to set up uneven sides, or choose **Free for all**. Click a colour, country, difficulty or style to cycle it. Right-click goes backwards. Click two map markers to swap starts. **Match rules** includes the optional eight-minute lighting cycle.

Allies share vision. **Alt + left click** on the minimap sends a rally signal. On the battlefield, clear the selection first in Classic mode. A defeated commander can watch the remaining teams. At the end choose **Final moments / Stats** to review the last 15 seconds on the tactical map and compare income, production and kills. This review is available offline and to LAN hosts.

## Start playing

Open `project.godot` in Godot 4.7.2 and press **F5** to run the project. For a desktop release, extract the archive and follow `START-HERE.txt`. The game runs offline. Press **F11** for fullscreen or **F10** during a match to see the frame rate.

1. Choose **Skirmish** and **Start skirmish**. The first match defaults to the US against Russia on North Pass. Choose Relaxed for a longer opening. The [AI style](docs/ai.md) changes what the computer builds and how it plays. Difficulty controls the pace.
2. By default both sides start with **7,000 credits**. Press **D** to deploy. Click **Power plant**, wait for it to finish, then click the same portrait and left-click a green footprint on the map. Hover over a building or preview its footprint to see how much power you will have left. A shortfall can take radar offline.
3. Add a refinery near the copper ore to start automatic deliveries. Build barracks, then press **A** or click **Special ability** under the minimap. Hover for the effect. The panel shows missing requirements and the cooldown. Build a war factory when you have both. Add a second power plant to support radar and aircraft.
4. An unclaimed oil pump sits near each base. Select an engineer and left-click a pump to capture it. Hold it for four uninterrupted seconds to complete the capture. Each captured pump pays **50 credits every five seconds** until the opponent takes it. Workshops repair nearby vehicles and substations supply power. A full miner delivers **400 credits** from regular ore or **800** from rich ore. Regular fields replenish one load every four seconds, up to four loads. Train a second miner at the war factory to fund several queues at once. Miners automatically seek reachable ore across the map, even beyond explored ground. Left-click a deposit with a miner selected to prioritise it.
5. Train medics, anti-armour infantry, pathfinders and shield guards under **E Units**. Use **W Sites** for bunkers, sky guards and watchtowers. Place, hover over or select a defence to see its coverage in cells. A watchtower shows sight range. You can build the **Radar station** after barracks and the **Airfield** after the war factory. Powered radar shows enemy contacts in sight. The map always accepts orders.
6. Open **Y Air** to build a drone, strike jet or airlifter. Each 6 × 5 airfield has three bays shared by jets and airlifters. Drones use no bays. A jet returns to its bay for service after a sortie. Press **D** to recall it early or left-click the home airfield to bring a plane back. Select troops and left-click a parked airlifter to board. Fly to open ground and press **D** after landing to unload.
7. In the default mode, protect your HQ and destroy the opposing one to win. If a construction vehicle is still undeployed, it counts as its owner's HQ.

## Save and resume

In a solo battle, press **Tab** to pause for orders. Select a squad, give it orders, then switch to the next squad. The numbers on the map show the sequence. **Backspace** removes the last order. **Esc** discards the plan. **Tab** or **Enter** sends the orders together. Use a facing order to put armour in front, with medics and engineers behind. The line narrows on bridges.

Press **Esc** in an offline match and choose **Save** to keep playing or **Save & Exit** to return to the menu. Each mode has one slot. Confirm before replacing an existing save. **Resume skirmish** and **Resume mission** reopen the battle paused, with the camera, selection, queues and orders restored. The skirmish uses its saved balance profile until you leave it.

Skirmishes and missions use separate files in the game data directory, `skirmish.save` and `mission.save`. Loading a save keeps it available. Campaign unlocks and the last completed replay are separate. LAN matches and replay playback cannot be saved.

In the last skirmish replay, press **[** or **]** to jump to just before a recorded fight. Click a unit and press **F** to follow it. Toggle the HUD with **F8**, freeze playback with **Pause**, and use **−** and **+** for 1× through 8× playback. Older recordings lack battle markers. Use the same game version for recording and playback because changes in AI decisions can change the outcome.

## Other ways to play

- **Campaign** follows two crews who have been promised the same shipment of generators. Unlock missions by completing objectives. Progress saves between missions.
- **Multiplayer** connects two human players and up to six host-controlled bots on a trusted LAN. Choose the host address or search for a game. The host runs the simulation, so opening the menu leaves the clock running. Both machines need the same build.
- **Last Replay** opens your last completed offline skirmish. You can also click **Watch Replay** after a victory, defeat, draw or surrender. Move the camera, inspect units and click Speed for 1×, 2×, 4× or 8× playback. Each completed skirmish replaces the recording in `user://last-skirmish.woe`. It contains the balance settings and accepted commands. Use the same game version to play it back.

## Test the balance

Open **Skirmish → Tools** or **Settings → Simulator**. Compare AI matchups from both starts, switch off an ability, try troops in open ground and three garrisons, or pit mixed squads against defences. Run a tournament and export its results as JSON. In a simulated skirmish, click **Replay** to scrub through a tactical map and charts. **Settings → Balance Profiles** edits prices, production time, health, damage, range and speed for offline skirmishes and simulations. Campaign and LAN use the bundled values. See [simulator controls and command-line examples](docs/simulator.md).

The first planned waves start at 8:00 on Relaxed, 5:30 on Standard and 3:55 on Hard. The opening group has at most 4, 8 or 14 units respectively. The AI can defend its own territory immediately. Timings use the match clock, so keep **Speed** at 1× for the most time to react.

## What to try in skirmish

- The **coloured diamonds** mark the other starts. The minimap shows buildings near it from the opening seconds. For live vision across the whole map, play a NATO country, build a radar station and operations centre, then choose **Skywatch** under **Q Base**. Keep 65 power spare.
- The **Eastern Pact** gets **Geothermal works** for 250 power and full production speed during shortages. **Mexico** gets **Trade exchange** for 25% more credits per ore delivery. Both unlock with the operations centre.
- **Left-click an inn, warehouse or town hall** with infantry, shield guards or pathfinders to occupy it. Select the building and press **D** to evacuate. An engineer can restore a damaged building, capture a hospital or airport, take over key enemy buildings or open an extra bridge on Port Kestrel or Twin Rivers.
- Send an engineer to an enemy bridge depot to destroy its shortcut. The owner gets a warning and has four seconds to interrupt the engineer. Ground units on the span are lost. Either side can rebuild.
- On Black Sea, Neon Harbour and Tidal Lock, heavy carriers cross water as armed boats. Load up to four troops on shore and beach the carrier before unloading. Capture a shipyard to launch a carrier every 90 seconds. Shipyards also repair nearby vehicles.
- Build your national facility and keep it powered for three minutes. Click the charged strike under your regular ability, then click visible ground. Everyone gets a six-second warning and a minimap marker.
- For a faster opening, choose **Match Rules → Convoy**. Try alternate victory conditions, supply crates and different starting funds. With repacking enabled, select the HQ and press **D** to move it as a construction vehicle.

**Veterancy** rewards keeping individual troops, combat vehicles and jets alive. Destroy an enemy unit or armed defence to earn Veteran (+20% damage). Three kills in total earn Elite (+40% damage). One or two chevrons show the rank. Select a unit to see its progress. Both sides use the same rules, and new recruits start as Rookies.

## Controls and presentation

**Settings → Controls** lets you remap the command keys, enable edge scrolling and adjust pan speed, acceleration and zoom. Modern uses left click to select and right click to issue orders. Classic RTS uses left click for contextual orders and right click to deselect. Classic RTS is the default for new profiles and the layout below. Saved preferences take priority.

| Input | Action |
| --- | --- |
| Left click, left drag, Shift + left click | Select, box select or toggle units. Click open ground to move selected units or click a target to interact or attack |
| Select barracks, factory, airfield or captured airport, then left-click open ground | Set or move the rally flag. New units gather there. An airport drops reinforcements on explored ground. Use **Clear rally** to reset |
| Right click | Clear selection or cancel an active placement or route preview |
| Double-click a unit / T / double tap T | Select matching units in view / same for the selected type / select that type across the map |
| Right drag | Preview a formation and choose which way the group faces |
| Ctrl + F1–F4 / F1–F4 | Save a camera position / jump to it |
| Middle drag, arrows, wheel | Pan or zoom at the pointer |
| A | Activate your national ability. China then places a refinery near a miner |
| Q / W / E / R / Y | Base buildings, sites and defences, troops, vehicles, aircraft |
| Right click a production tile | Pause an active job, then cancel and refund. Removes a queued copy first |
| Ctrl + 1–9, number, double tap | Save, recall or centre a group |
| Ctrl + Shift, Ctrl or Alt with left click | Attack move, target a ground location or force movement |
| Ctrl + Alt + left click | Escort an ally |
| Z or Route, click points, Enter or GO | Plot a numbered route on the field or minimap. Backspace undoes a point and Esc cancels. You can also hold Z and release to send |
| Shift + left click ground or Shift + right click minimap | Append a waypoint to the current move order |
| Minimap | Left-click or drag to navigate. Right-click to send selected units |
| D / S / G / X | Deploy, repack, evacuate, unload or recall a jet / stop / hold position / scatter |
| H / Space / F | Home, latest alert, follow selection |
| K / L | Repair or sell a building |
| Esc | Pause, change the mix, restart or surrender |

Combat reports include approaching enemies, incoming fire, wounded troops, vehicle damage and bridge crossings. Nearby fire pans across the screen. Distant heavy impacts sound muffled. Each unit type has its own field voice and movement sounds. Footsteps fade in when you zoom in on troops. The Effects slider controls footsteps, engines, firing and impacts. **Settings** also has independent music and radio levels. Press **Test radio** repeatedly to hear command, infantry, engineer, tank and pilot voices. The instrumental score combines electric guitar, bass, drums, synths and mechanical percussion. The menu opens with *Signal Rush*, followed by *Ironbound* and *Fault Line*. Under **Settings → Skirmish music**, audition and pin a song or leave **Auto mix** on to rotate all five [adaptive scores](docs/audio.md). See [credits](CREDITS.md) for the voice models and how to regenerate the soundtrack.

**Settings → Graphics** lets you set [effects, shadows, vegetation and animation](docs/world.md) separately and scale the HUD from 80% to 100%.

## Run from source

Use Godot 4.7.2 with Vulkan. No Python packages or external audio services are needed for play.

```sh
godot --headless --import
godot
```

A checkout runs with GDScript alone. For large battles on x86-64 Linux, run `bash tools/build-native.sh` before importing the project. This builds [FrontCombat](native/front.cpp) into the ignored `game/native/` directory. The desktop releases include this extension. For large formations it searches for targets across Godot worker threads using a snapshot of positions and fog of war. It also draws each team’s visibility circles into two masks for current and explored terrain. Damage and vehicle separation resolve in a fixed order. When units collide, the simulation checks the affected cells against the current navigation grid. The [large battle test](tests/large_battle.gd) checks results against the portable simulation.

The simulation runs at 20 ticks per second in [game/simulation](game/simulation). [The catalog](game/catalog.gd) defines costs, requirements, abilities and footprints. [The world renderer](game/world) places detailed isometric sprites on 3D terrain, with mipmaps for zoom, a depth buffer for overlap and batched scenery. [The UI](game/ui) sends orders and displays match state. The audio mixer plays local Ogg files.

At each simulation tick, the renderer uploads a shared texture of visible units. The GPU interpolates their positions between ticks, selects painted frames and moves the shadows and markers with them. Tracers, smoke, sparks and debris follow the same match clock, including pause and replay speed changes. The CPU resolves orders, collisions, damage and visibility so the simulation and replays can run without a graphics device.

```sh
# Run the release checks, or name individual suites such as rules and commands.
bash tools/test.sh
bash tools/test.sh rules commands

# Time 600 simulation updates in the same 1,000-unit battle without drawing frames.
godot --headless --script tools/benchmark.gd -- --simulation --timings

# These UI tests need a graphical session and temporary preferences.
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/play.gd
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/navigation.gd
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/command_view.gd
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/audio.gd

# On a 1920 × 1080 display, run a five-minute automated opening and measure two camera scales.
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/lobby.gd
godot --fullscreen --disable-vsync --script tools/benchmark.gd
godot --disable-vsync --script tools/benchmark.gd -- --stress
godot --disable-vsync --script tools/benchmark.gd -- --battle
godot --disable-vsync --script tools/benchmark.gd -- --sustained
godot --disable-vsync --script tools/benchmark.gd -- --sustained --fixed-ticks --timings
```

The [fairness checks](docs/fairness.md) cover scheduling, simultaneous damage and registration order. The renderer benchmark uses a 1920 × 1080 viewport. Its normal run samples five seconds at each zoom. Stress mode moves 250, 500 and 1,000 units across Iron Curtain at three zoom levels for three seconds each. The separate battle test starts 500 units on each side within firing range and reports survivors after three seconds. It holds both armies still during renderer warm-up. Both tests use the normal simulation and scripted orders without AI commanders.

Use `--sustained` for a 30-second battle with two AI commanders. The camera moves around the centre of Iron Curtain. Each side starts with 500 troops. Once per game second the benchmark replaces losses in the original roster. It reports frame times, hits, replacements and the number left alive. This count fluctuates between waves and excludes the AI’s own production. Add `--capture` after the argument separator for screenshots in `build/`.

Run `--simulation` to time just the match updates in this battle. The benchmark reports mean, 95th and 99th percentile update times and whether native combat was available. It excludes army placement and replacement between ticks. Add `--timings` to save one row per tick in `user://simulation-timings.csv`.

For repeatable comparisons, `--fixed-ticks` ends a sustained run at 600 simulation updates. FPS still uses elapsed wall time. Check the reported ticks, hits and replacements before comparing runs. With `--timings` the benchmark saves frame durations, tick numbers and GPU times to a CSV in the disposable profile. GPU measurements cover the game viewport and can arrive a few frames late.

## Desktop releases

GitHub Actions runs [Desktop release](.github/workflows/release.yml) on demand and on pushes of tags matching `v*-beta`. Regular branch pushes do not build packages.

- Run the workflow manually for a test build in the `world-on-edge-desktop` workflow artifact.
- To publish a release, set the numeric `config/version` in `project.godot` and push the matching tag. Beta 1 uses `1.0` and `v1.0-beta`. A version mismatch stops the build.
- To use custom release notes, save a GitHub draft with the matching tag before pushing it. The workflow attaches the verified packages and publishes the draft as the latest regular release.

The workflow verifies the editor, engine source and downloaded toolchains. It compiles and caches compact templates for each platform. The packaging job imports the project, runs the headless tests in [tools/test.sh](tools/test.sh), and exports Linux x86-64, Windows x86-64 and three macOS packages. Apple Silicon users can download arm64 and Intel users can download x86_64. The universal bundle runs on both. It smoke-tests the Linux executable and includes SHA-256 checksums. The macOS build is ad-hoc signed and unnotarized.

To package locally on Linux, install Godot 4.7.2, FFmpeg with libvorbis, curl, zip, unzip, g++, Python 3 with venv and pip, and LLVM with llvm-lipo. The native build downloads pinned godot-cpp and Zig toolchains into `build/native/` on first use. The release script prefers compact templates in `build/templates/4.7.2.stable/` and uses installed Godot templates for any missing platforms. Set `WOE_STOCK_ENGINE=1` to use installed templates for every platform.

- Install SCons 4.11.1 and the Linux build dependencies in the release workflow. Run `bash tools/build-template.sh linux` and `bash tools/build-template.sh windows` on x86-64 Linux. The Windows build uses LLVM-MinGW and Vulkan with an OpenGL fallback. Build Linux on Ubuntu 24.04 for the same system library baseline as CI.
- On a Mac with Xcode and SCons, run `bash tools/build-template.sh macos`. Copy the resulting `macos.zip` and `MoltenVK-LICENSE.txt` into the same versioned template folder on the packaging machine.
- Run `bash tools/build-release.sh` to put all five archives in `dist/`. The full test run splits the AI duels across three processes while the other suites run.

The release script tests and exports a temporary copy. It uses Godot's lossy texture import at 0.95 quality with the original dimensions and mipmaps. It re-encodes long recordings over 1 MiB in the top-level audio folder at Vorbis quality 2, keeping both stereo arrangements of each skirmish song. The editor keeps the original PNGs and recordings. For a comparison build with the original imports and audio, run `WOE_ORIGINAL_ASSETS=1 bash tools/build-release.sh dist/original`.

## Current scope

Beta 1 supports two players on a trusted local network with no reconnect. Six spoken briefings include matching captions. A cinematic intro remains future work. Some units share audio and facing frames. Balance is provisional, and match length can fall outside the 15–25 minute target. The 120 FPS target at native 1080p still needs release testing on the intended RTX 2060 machine.

- [Simulator and tournament guide](docs/simulator.md)
- [Balance profiles](docs/profiles.md)
- [National artwork and roster](docs/national-art.md)
- [Original design plan](docs/plan.md)
- [North Pass zoom studies and early art concepts](docs/concepts.md)
- [Skirmish design notes](docs/skirmish.md)
- [Engineering plan](docs/engineering.md)
