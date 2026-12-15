# First impressions, interface and sound

## Launch to first order

![Proposed World on Edge title screen with an annotated harbour chart and Skirmish highlighted](boards/title.svg)

This is a menu study. The chart gives the game a visual identity while the 3D art is still open for review.

### The first five seconds

| Time | Picture | Sound |
| --- | --- | --- |
| 0 to 1 second | Fade up from ink black to harbour contours. Put a small island of warm light over the port. | Distant harbour air and a short low note |
| 1 to 3 seconds | Trace a route between the piers. Stop the line at the crossing as the orange brackets close around it. | A pencil scratch follows the line. A second note answers the first. |
| 3 to 5 seconds | The camera settles into the composition above. Reveal the title, then give Skirmish keyboard focus. | A mechanical click lands on the first beat of the menu track. |

Any click, key or gamepad confirm skips straight to the menu. Consume the skip input so it cannot launch a match. Play the sequence once on first launch. Later launches open directly on the menu. Offer Replay intro in Settings. Reduced motion starts on the still frame. Never require a network connection.

Keep **Skirmish**, **Settings** and **Quit** on the first screen. Add LAN inside Skirmish when there is a working lobby. Give Campaign its own menu entry when there is a playable mission. Keep unavailable modes out of the first build.

### Setting up a match

The left half of the screen shows the selected map, two starting positions, ore and capturable buildings. A single sentence below it describes the choice that makes the map interesting. Preview the same coordinates the game loads. Click a starting position to swap.

The right half holds the two players. Group the country picker under NATO, Eastern Pact and Independent. Selecting a country shows its factory silhouette, ability name, exact effect and cooldown. Put the opponent's country and difficulty below. Allow random countries and mirror matches. Keep colours distinct and use different ownership symbols even when colours are similar.

The first visit defaults to North Pass, USA against Russia, Standard AI. **Start skirmish** is always visible. Remember the last setup. A returning player can repeat it in two clicks from the main menu. Escape returns without discarding choices.

While loading, keep the map in place, highlight the player's HQ and show one contextual tip. Start with the mobile construction vehicle selected. Prompt "Press D or click again to deploy." Then highlight the power plant. Show the first miner leaving when the refinery opens. Never stop the clock for a tutorial pop-up.

### During the match

At 1920 × 1080, start with a 320-pixel sidebar on the right. Test at 1280 × 720 and ultrawide before fixing sizes. Reserve the rest for the map.

| Area | Contents | Interaction |
| --- | --- | --- |
| Sidebar top | Credits, power used and capacity, minimap and view outline | Show enemy contacts with a powered radar station or operations centre. Left-drag to navigate and right-click to order units. Hover power to preview the next building. |
| Below map | Country ability and charge indicator | Show effect, remaining time and any missing condition. |
| Production | Q Base, W Sites, E Units, R Mech, Y Air | Show cost, queue count, progress sweep, hold and ready states. A locked option names its missing building. |
| Lower left | Selected unit portraits, health and orders | Collapse with no selection. Show cargo on miners and capacity on carriers. |
| Above the field | One urgent alert and a short event history | Space jumps to the latest location. Stack repeat notices into one count. |
| World | Placement outline, ore remaining, engineer flag and progress | A shape and short message explain blocked orders without relying on colour. |

Keep the pointer over the battlefield when switching production tabs by keyboard. Preserve selection. Start edge scrolling at the outer window edge. Give immediate feedback on accepted input even while the unit is waiting for a route. Pause single-player with Escape. Offer resume, settings, restart with confirmation, and surrender. Rebinding a control warns about conflicts and offers a reset.

### After the match

Freeze the field and show victory, defeat or draw with the reason. Present duration, ore delivered, site income, territory changes and ability uses. Compare both players. Offer **Rematch**, **Change setup**, **Main menu**. Rematch keeps the same opponents and map. Change setup offers a side swap. Neither action replays the intro.

## Early art direction

See the [Port Kestrel, North Pass and Copper Basin studies](concepts.md).

Aim for the look of a contemporary industrial landscape from above. Put detail where it tells the player something. A miner settles lower when loaded. A factory opens its doors as a vehicle leaves. A captured substation lights up. Keep roads, shadows and foliage quiet behind those movements.

- **Camera.** Fixed orientation, orthographic projection. Start 45 degrees around the map, looking down 35 degrees. Test three zoom steps. Judge normal zoom with the sidebar open. Fit the full starting clearing and the first ore route into view. Keep units easy to select. Check placement at the same zoom before and after changing asset sizes.
- **Map edges.** Keep the playable boundary fixed. Continue roads, river bends and distant slopes beyond it as scenery. On Kestrel the canal leads out to sea. In Copper Basin a conveyor disappears behind the quarry rim. At North Pass a road winds into the hills. Keep the camera bounded, shade out-of-bounds cells in placement mode and signal the limit at the pointer. Only playable land appears on the minimap.
- **Travel.** Keep the two starts about 70 cells apart. Create depth with landmarks and changes in terrain density. Compare the first scout trip and the home mining cycle with a nearby refinery across maps before lengthening any routes.
- **Materials.** Try weathered concrete, painted sheet metal, worn road edges and wet surfaces. Avoid mirror-like pavement, excessive bloom and blur. Use a consistent sun direction, short contact shadows and readable faces in shade.
- **Map palettes.** Kestrel uses slate water, faded green and warm pier lights. Copper Basin uses dusty ochre and pale stone. North Pass pairs blue-grey rock with patchy snow. Mark ore with a distinct amber crystal shape and a dark rim on every terrain.
- **Interface.** Use charcoal and warm ivory, with burnt orange for the focused action. Reserve red and blue on the map for ownership when those colours are selected. Use a heavy sans serif for the title, a readable sans serif for controls and tabular digits for costs. Test font licensing before distribution.

### Detail as you zoom

Keep the [compact North Pass layout](concepts.md#north-pass-scale-revision) at normal zoom. Let the wheel move smoothly through the following reference views, anchored on the ground under the pointer. Zooming changes how much land fits on screen. The 3 × 3 factory always occupies the same nine cells. Its doors, selection outline, rally point and vehicle exit stay aligned.

| View | Width of one ground diamond at Full HD | What the player sees |
| --- | ---: | --- |
| Overview | 32 px | Large roof shapes, team bands, open gates, groups of units and loaded miners. Simplify distant props and smoke. |
| Normal play | 48 px | Crisp roof seams, moving doors, working machinery, readable infantry and clear paths through the walls. |
| Close view | 108 px | Recessed windows, railings, moving fans, tyre tread, snow caught on roof edges and warm light inside the factory bay. |

These are framing targets for the first test. At normal zoom the 20-cell clearing spans about 960 pixels across the 1,600-pixel play area beside the sidebar. A factory footprint grows from 144 to 324 pixels across when zooming in. Keep the UI at the player's chosen size throughout.

Make the first wheel movement rewarding. Let surface detail resolve gradually, then add small pieces of geometry where they change the outline. Hold the camera over an unloading miner, zoom in and back out, then repeat with a building ready to place. Watch for abrupt changes to shadows, flickering railings, disappearing cargo or a placement outline that drifts off its tile.

### First art review

Make two studies of the same ten-second scene. A miner unloads beside a factory while infantry cross behind it. Use one pass with subdued markings and realistic proportions, then another with simpler roof shapes, broader markings and slightly larger units. Match camera, time of day and motion. Use the [seven country briefs](skirmish.md#art-direction-for-review) to draw a factory roofline and miner profile for each country before modelling the full rosters.

Show the scene at play size with labels off. Can a new player identify the miner, its load, the factory entrance and the owner? Repeat on snow and with the team colours swapped. Have Cees choose the direction before producing the remaining assets. The previous harbour illustration is excluded.

## Sound direction

The industrial metal soundtrack uses low-tuned guitars, picked bass and acoustic drums. Three songs rotate in the menu. Five other songs each have a construction and combat arrangement. Bass and kick follow the main riff. Steel strikes reinforce existing accents. A single lead guitar carries the chorus. The radio keeps its own volume and lowers music by 9 dB during speech. See [playback and rendering](audio.md) and [credits](../CREDITS.md).

The following table describes possible additions to this first mix.

| Moment | Direction | Player information |
| --- | --- | --- |
| Menu to setup | Keep the riff from *Signal Rush* continuous and thin the drums while reading country details. | A dry click confirms selection. A softer tick follows keyboard focus. |
| Base building | Add a light pulse as the first plant comes online. Let machinery carry the rhythm. | A rising pair of notes signals completion. A dull knock indicates blocked placement. |
| Economy | Diesel under load, brief gravel pour, one cash-register tap at unload | Hear the first delivery clearly. Later deliveries fade with distance. |
| Capture | Ratchet during progress, metal latch on success, short descending cue on loss | Pair each cue with a flag change and map pulse. |
| Pressure | Add drums and distorted bass during sustained fighting. Hold for several bars before fading. | Keep short spoken alerts above the music. Give HQ danger priority over production. |
| Map ambience | Buoys and gulls at Kestrel, gravel and wind in Copper Basin, creaking pines in North Pass | Local sounds follow the camera and soften as it zooms out. |

Use short original voice lines with clear diction. Examples include "Miner ready", "Site secured" and "Power low". Record three takes per frequent acknowledgement. One group order earns one response. Avoid exaggerated accents. Let the country ability have its own sound, such as a shift whistle for Germany or a hydraulic lift for Britain. Give China's modular refinery a short sequence of locking clicks. Let North Korea's reserve grid start with a generator winding up and show the countdown visually.

Route music, effects, ambience, voices and UI through separate volume controls under master volume. Duck music under speech. Rate-limit repeat alerts and suppress stale messages. Offer subtitles, visual alerts, reduced motion, UI scale, edge scrolling, zoom speed, fullscreen and key bindings. Save preferences outside match state.

**First audio review.** Mix one minute with the intro, a delivery, a build completion, a capture and simultaneous warnings. Check headphones, laptop speakers and a muted run. Critical information must survive the muted run. Track creator, source, license and required credit for every sound, font, model and texture.
