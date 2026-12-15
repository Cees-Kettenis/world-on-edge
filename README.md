# World on Edge

Play a skirmish with up to eight commanders across twelve maps. For a five-player match open **Skirmish → More players › Iron Curtain**. Play solo or invite a second human over a [local network](docs/lan.md). The [Double Sold campaign](docs/campaign.md) follows a missing shipment through five missions. Choose any combination of the US, Germany, the UK, Russia, China, North Korea and Mexico. Each has its own [ability, passive bonus, unit and building](docs/nations.md). The alliances and scenarios are fictional.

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

**Teams** splits alternating seats into two groups. Adjust team letters to set up uneven sides, or choose **Free for all**. Click a colour, country, difficulty or style to cycle it. Right-click goes backwards. Click two map markers to swap starts. **Match rules** includes the optional eight-minute lighting cycle.

Allies share vision. **Alt + left click** on the ground or minimap sends a rally signal. A defeated commander can watch the remaining teams. At the end choose **Final moments / Stats** to review the last 15 seconds on the tactical map and compare income, production and kills. This review is available offline and to LAN hosts.

## Start playing

Open `project.godot` in Godot 4.7.2 and press **F5** to run the project. For a desktop release, extract the archive and follow `START-HERE.txt`. The game runs offline. Press **F11** for fullscreen or **F10** during a match to see the frame rate.

1. Choose **Skirmish** and **Start skirmish**. The first match defaults to the US against Russia on North Pass. Choose Relaxed for a longer opening. The [AI style](docs/ai.md) changes what the computer builds and how it plays. Difficulty controls the pace.
2. By default both sides start with **7,000 credits**. Press **D** to deploy. Click **Power plant**, wait for it to finish, then click the same portrait and left-click a green footprint on the map.
3. Add a refinery near the copper ore to start automatic deliveries. Build barracks, then press **A** or click **Special ability** under the minimap. Hover for the effect. The panel shows missing requirements and the cooldown. Build a war factory when you have both. Add a second power plant to support radar and aircraft.
4. An unclaimed oil pump sits near each base. Select an engineer and right-click a pump to capture it. Hold it for four uninterrupted seconds to complete the capture. Each captured pump pays **50 credits every five seconds** until the opponent takes it. Workshops repair nearby vehicles and substations supply power. A full miner delivers **400 credits** from regular ore or **800** from rich ore. Regular fields replenish one load every four seconds, up to four loads. Train a second miner at the war factory to fund several queues at once. Miners automatically seek reachable ore across the map, even beyond explored ground. Right-click a deposit with a miner selected to prioritise it.
5. Train medics, anti-armour infantry, pathfinders and shield guards under **E Units**. Use **W Sites** for bunkers, sky guards and watchtowers. Place, hover over or select a defence to see its coverage in cells. A watchtower shows sight range. You can build the **Radar station** after barracks and the **Airfield** after the war factory. Powered radar shows enemy contacts in sight. The map always accepts orders.
6. Open **Y Air** to build a drone, strike jet or airlifter. Each 6 × 5 airfield has three bays shared by jets and airlifters. Drones use no bays. A jet returns to its bay for service after a sortie. Press **D** to recall it early or right-click the home airfield to bring a plane back. Select troops and right-click a parked airlifter to board. Fly to open ground and press **D** after landing to unload.
7. In the default mode, protect your HQ and destroy the opposing one to win. If a construction vehicle is still undeployed, it counts as its owner's HQ.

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
- **Right-click an inn, warehouse or town hall** with infantry, shield guards or pathfinders to occupy it. Select the building and press **D** to evacuate. An engineer can restore a damaged building, capture a hospital or airport, take over key enemy buildings or open an extra bridge on Port Kestrel or Twin Rivers.
- For a faster opening, choose **Match Rules → Convoy**. Try alternate victory conditions, supply crates and different starting funds. With repacking enabled, select the HQ and press **D** to move it as a construction vehicle.

**Veterancy** rewards keeping individual troops, combat vehicles and jets alive. Destroy an enemy unit or armed defence to earn Veteran (+20% damage). Three kills in total earn Elite (+40% damage). One or two chevrons show the rank. Select a unit to see its progress. Both sides use the same rules, and new recruits start as Rookies.

## Controls and presentation

**Settings → Controls** lets you remap the command keys, enable edge scrolling and adjust pan speed, acceleration and zoom. Modern uses left click to select and right click to issue orders. Classic RTS uses left click for contextual orders and right click to deselect. The following shortcuts use the default Modern layout.

| Input | Action |
| --- | --- |
| Left click, left drag, Shift + left click | Select, box select or toggle units. Click open ground to clear the selection |
| Select barracks, factory, airfield or captured airport, then left-click open ground | Set or move the rally flag. New units gather there. An airport drops reinforcements on explored ground. Use **Clear rally** to reset |
| Right click | Move, interact, attack or set a rally point. Cancels an active placement or route preview |
| Double-click a unit / T / double tap T | Select matching units in view / same for the selected type / select that type across the map |
| Right drag | Preview a formation and choose which way the group faces |
| Ctrl + F1–F4 / F1–F4 | Save a camera position / jump to it |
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

Each unit type has its own field voice and movement sounds. Footsteps fade in when you zoom in on troops. The Effects slider controls footsteps, engines, firing and impacts. **Settings** also has independent music and radio levels. Press **Test radio** repeatedly to hear command, infantry, engineer, tank and pilot voices. The instrumental score combines electric guitar, bass, drums, synths and mechanical percussion. The menu opens with *Signal Rush*, followed by *Ironbound* and *Fault Line*. Under **Settings → Skirmish music**, audition and pin a song or leave **Auto mix** on to rotate all five [adaptive scores](docs/audio.md). See [credits](CREDITS.md) for the voice models and how to regenerate the soundtrack.

**Settings → Graphics** lets you set [effects, shadows, vegetation and animation](docs/world.md) separately and scale the HUD from 80% to 100%.

## Run from source

Use Godot 4.7.2 with Vulkan. No Python packages or external audio services are needed for play.

```sh
godot --headless --import
godot
```

The simulation runs at 20 ticks per second in [game/simulation](game/simulation). [The catalog](game/catalog.gd) defines costs, requirements, abilities and footprints. [The world renderer](game/world) places detailed isometric sprites on 3D terrain, with mipmaps for zoom, a depth buffer for overlap and batched scenery. [The UI](game/ui) sends orders and displays match state. The audio mixer plays local Ogg files.

```sh
# Run the release checks, or name individual suites such as rules and commands.
bash tools/test.sh
bash tools/test.sh rules commands

# These UI tests need a graphical session and temporary preferences.
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/play.gd
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/navigation.gd

# On a 1920 × 1080 display, run a five-minute automated opening and measure two camera scales.
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --disable-vsync --script tests/lobby.gd
godot --fullscreen --disable-vsync --script tools/benchmark.gd
godot --disable-vsync --script tools/benchmark.gd -- --stress
```

The [fairness checks](docs/fairness.md) cover scheduling, simultaneous damage and registration order. The renderer benchmark uses a 1920 × 1080 viewport. Its normal run samples five seconds at each zoom. Stress mode moves 250, 500 and 1,000 units across Iron Curtain at three zoom levels for three seconds each. This isolates movement and rendering costs. Combat and AI add more work. Add `-- --capture` for screenshots in `build/`.

## Desktop releases

GitHub Actions runs [Desktop release](.github/workflows/release.yml) on demand and on pushes of tags matching `v*-beta`. Regular branch pushes do not build packages.

- Run the workflow manually for a test build in the `world-on-edge-desktop` workflow artifact.
- To publish a release, set the numeric `config/version` in `project.godot` and push the matching tag. Beta 1 uses `1.0` and `v1.0-beta`. A version mismatch stops the build.
- To use custom release notes, save a GitHub draft with the matching tag before pushing it. The workflow attaches the verified packages and publishes the draft as the latest regular release.

The runner checks the Godot editor and export template hashes, imports the project, runs the headless tests in [tools/test.sh](tools/test.sh), and exports Linux x86-64, Windows x86-64 and universal macOS packages. It smoke-tests the Linux executable and includes SHA-256 checksums. The macOS build is ad-hoc signed and unnotarized.

## Current scope

Beta 1 supports two players on a trusted local network with no reconnect. Five spoken briefings include matching captions. Mid-match saves and a cinematic intro remain future work. Some units share audio and facing frames. Balance is provisional, and match length can fall outside the 15–25 minute target. The 120 FPS target at native 1080p still needs release testing on the intended RTX 2060 machine.

- [Simulator and tournament guide](docs/simulator.md)
- [Balance profiles](docs/profiles.md)
- [National artwork and roster](docs/national-art.md)
- [Original design plan](docs/plan.md)
- [North Pass zoom studies and early art concepts](docs/concepts.md)
- [Skirmish design notes](docs/skirmish.md)
- [Engineering plan](docs/engineering.md)
