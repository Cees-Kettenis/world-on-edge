# World on Edge

Play a one-on-one skirmish against the computer on North Pass, Port Kestrel or Copper Basin. Pick any pairing of the US, Germany, the UK, Russia, China, North Korea and Mexico. Each has a different ability. The alliances and scenarios are fictional.

## Start playing

Open `project.godot` in Godot 4.7.2 and press **F5** to run the project. For a desktop release, extract the archive and follow `START-HERE.txt`. The game runs offline. Press **F11** for fullscreen or **F10** during a match to see the frame rate.

1. Choose **Skirmish** and **Start skirmish**. The first match defaults to the US against Russia on North Pass. Choose Relaxed for a longer opening.
2. Press **D** to deploy. Click **Power plant**, wait for it to finish, then click the same portrait and left-click a green footprint on the map.
3. Add a refinery near the copper ore to start automatic deliveries. Add barracks to unlock troops, walls and your national ability. Build a war factory when you have both. A second power plant helps keep radar online when you build the operations centre.
4. Train an engineer and send them into a public building to take ownership. The workshop repairs nearby vehicles, the oil pump generates credits and the substation supplies power. Explore to find more ore.
5. Protect your HQ and destroy the opposing one to win. If a construction vehicle is still undeployed, it counts as its owner's HQ.

| Input | Action |
| --- | --- |
| Left click, drag, Shift + click | Select, give contextual orders, box select or change your selection |
| Right click, right or middle drag, wheel | Cancel or deselect, pan, zoom at the pointer |
| Q / W / E / R | Base buildings, fortifications, troops, vehicles |
| Right click a production tile | Pause an active job, then cancel and refund. Removes a queued copy first |
| Ctrl + 1–9, number, double tap | Save, recall or centre a group |
| Ctrl + Shift + click, Ctrl + click, Alt + click | Attack move, target a ground location or force movement |
| Ctrl + Alt + click, hold Z and click | Escort an ally or plan waypoints |
| D / S / G / X | Deploy or unload, stop, hold position, scatter |
| H / Space / F | Home, latest alert, follow selection |
| K / L | Repair or sell a building |
| Esc | Pause, change the mix, restart or surrender |

**Settings** has independent music, radio and effects levels and a radio test. The menu plays *Cold Iron*, and *Pressure* takes over in a match. See [credits](CREDITS.md) for the voice models and how to regenerate the soundtrack.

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
