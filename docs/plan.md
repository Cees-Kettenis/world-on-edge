# World on Edge development plan

**The first AI skirmish is playable.** See the [launch instructions](../README.md) for the current build. It includes three maps, seven countries, AI at three difficulty levels, a menu, an original industrial metal score and radio voices. North Pass is the first-launch map. The checklist below also covers work beyond this build. Balance, artwork and performance still need playtesting.

![Proposed title screen](boards/title.svg)

| Review | Decisions covered |
| --- | --- |
| [Opening, interface, art and sound](presentation.md) | Five-second intro, menu, setup, HUD, results, accessibility and first sound mix |
| [Skirmish rules and content](skirmish.md) | Countries, special abilities, architecture, maps, ore, production, engineers and AI |
| [Controls and story](design.md) | Classic mouse conventions, keyboard shortcuts and later campaign pitch |
| [Engineering](engineering.md) | Godot structure, coding conventions, content workflow, tests and later LAN support |

Use the [revised North Pass scale](concepts.md#north-pass-scale-revision) and [base layout](skirmish.md#room-to-build) for the first blockout.

Target **120 FPS at native 1920 × 1080** on Cees's home PC with a Core i7 and RTX 2060. Keep the compact buildings and reveal finer detail as the camera zooms in. The [frame-time test](engineering.md#120-fps-at-full-hd) starts with the first working base. Performance remains unverified until a release build runs on that PC.

## The first match to prove

Start as the US against Russia. Deploy the construction vehicle. Place power, barracks and an ore refinery. Watch the miner head out while the war factory builds. Send an engineer for the substation or take the longer road to the oil pump. Decide whether to spend the next 650 credits on a second miner. See the opponent contest a site, use the country ability, finish the match and swap sides.

If the same opening wins every time, change the distances, payouts or timings before adding content. The best first playtest question is "What would you try differently in a rematch?"

## Work order

### 1. Prove controls and visual scale

- [x] Set up Godot 4.7.2, typed GDScript, a headless test runner and launch instructions.
- [x] Block out Port Kestrel with both bridges, two bases, placeholder miners and a mixed group. Implement camera bounds, zoom, drag selection, move, stop, cancel and group recall.
- [ ] Fill the three spare plots in the sample base, send miners through one opening and a mixed group through the other. Confirm both routes stay usable with the perimeter built and the sidebar open.
- [ ] Finish one factory and miner at [three zoom levels](presentation.md#detail-as-you-zoom). Test the first zoom, repeated zooms and camera pans before modelling all seven rosters. Record the blockout performance separately from the detailed scene.
- [ ] Test two visual treatments at normal zoom. Compare seven country silhouettes and review the title study and a one-minute audio sketch with Cees.

**Review when** a group can cross either bridge and redirect without individual corrections. Decide the camera distance and art treatment before producing finished models. Placeholder gameplay can continue during review.

### 2. Make the opening playable

- [ ] Implement the [classic controls](design.md#camera-and-controls) and [sidebar construction](skirmish.md#sidebar-construction). Test deployment, four tabs, progressive spending, hold, resume, refunds, placement, power, radar, rally points and ore collection.
- [ ] Add engineers and all three public site rules. Start with pumps and substations on Kestrel. Test the workshop on a small fixture.
- [ ] Add contextual cursors, production sounds, ownership changes and low power feedback.

**Review when** a new player can get a vehicle out within two minutes, claim a site, lose it and restore production. Test whether they understand the power shortage without help.

### 3. Complete one AI match

- [x] Add combat, vision, HQ defeat, surrender, draws, pause and restart. Finish the unit progression including drones and carriers.
- [x] Add the US and Russia, their powers and Standard AI. Make the computer recover from a lost miner and compete for ore and public buildings.
- [ ] Build a simple setup screen, results and rematch. Log a match summary and test each starting bank.
- [ ] Repeat the Full HD test during a busy AI match. Check simulation and rendering costs before adding more countries.

**Review when** people can win and lose a complete match, understand the result and choose a different plan for the rematch. Aim for 15 to 25 minutes without a forced timer.

### 4. Expand the roster and terrain

![Proposed map layouts](boards/maps.svg)

- [ ] Add Germany, the UK, China, North Korea and Mexico through the content catalogue. Test each ability with both human and AI players.
- [ ] Build Copper Basin and North Pass. Derive previews from map data. Verify routes, starting space, ore and capture times from both ends.
- [ ] Add Relaxed and Hard AI, random opponents, start swapping and mirror matches. Test ability timing, ore income and match length across maps.

**Review when** the same country has a reason to open differently on each map, and adding a country with an existing ability requires only content changes.

### 5. Finish the experience from launch to rematch

- [ ] Produce the chosen models, lighting, effects and animations. Implement the skippable intro, title, setup and settings. Finish HUD scaling, classic and alternate inputs and rebinding.
- [ ] Mix original music, map ambience, voice responses and alerts. Check subtitles, reduced motion, volume controls and saved preferences.
- [ ] Play a clean exported build without the editor. Check every setup combination, repeat the 120 FPS test on each map on the home PC and run multiple rematches without restarting.

**Release when** a new player can launch, learn the opening, finish, change opponents and play again without outside instructions. Record the hardware, actual performance and known limitations.

## After AI skirmish

Bring the same skirmish to two computers over LAN, first by direct IP, then with discovery, ready checks and rematches. Use the existing Cinder League lobby work where it fits. Build the campaign after that, starting with *Night shift*, then the remaining Baltic missions and the US and Mexico chapter. Keep campaign-specific generators and convoys out of the ore economy.

Estimate the remaining schedule after measuring the first map, a finished factory and miner, and one complete AI match. Those are the largest unknowns.
