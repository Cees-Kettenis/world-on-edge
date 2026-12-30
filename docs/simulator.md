# Testing skirmish balance

Choose the map, countries, difficulty and rules in **Skirmish**, then click **Tools**. The simulator also opens from **Settings**. It runs locally using the same 20 Hz match logic as live play. It doesn't require a service or an AI account. Press Escape to return to setup. Changing a test or a pilot starts a fresh pair and leaves your saved preferences alone.

## Simulate a full lobby

**Lobby** starts automatically with three or more players. The AI plays every seat, including yours. The table shows when each commander launched a wave and how many distinct opponents it hit. **Rotate starts** advances everyone by one position without changing the live lobby. **History** pauses the simulation for a tactical replay of the last 15 seconds and cumulative charts. The other modes use two sides.

## Compare two games

**Duel** plays the selected matchup twice. In the second game blue and red swap starting locations. The colours, countries, opening units, rules and AI styles stay with the same sides. If the same location wins twice, repeat with identical countries and check early income before attributing the result to a country bonus.

**Ability impact** keeps the same starting locations. Select the country ability at the upper right to switch sides. The second game disables only that national ability. The other country's ability and both landmarks stay available. Check the activation count first. A repair ability might never trigger if all vehicles are undamaged. Different choices later in the match can amplify a small opening difference.

Click each side's button to cycle through three deterministic controllers.

| Pilot | What it tests |
| --- | --- |
| Stock | Regular skirmish AI at the chosen difficulty. Exercises aircraft, landmarks, garrisons and the economy. |
| Hold | Builds a short ore route and two defence posts. Keeps four units back and tries to send a larger group after six minutes. |
| Tempo | Takes nearby sites and occupies buildings. Sends a ground wave from two minutes, then tries again every 45 seconds. |

Hold and Tempo are test opponents written independently by two GPT-6.3 Astra agents using High reasoning. They use fixed schedules. The selected difficulty changes Stock only. A pilot can fail to break a defence or spend its income. Look at both starts before changing costs. A time limit at 30 simulated minutes is reported separately from victory and a draw.

**First wave** measures when the AI sends the group. **First hit** measures damage to an opposing base structure, including defences. Local encounters can happen earlier. Production measures successful paid queue completions. Vehicles include paid miners. The first combat vehicle excludes miners. Starting forces, bundled miners, national reinforcements and airport drops don't count as production. Ore credits include delivery bonuses. Oil is reported separately.

### Review a match

Open **Replay** on either result while the game runs or after it finishes. Drag the green timeline to find a turning point. Press Space to pause or resume. Cycle through 1×, 5×, 15×, 30× and 60× playback. Escape closes the replay. The games continue in the background. The tactical view keeps a snapshot every simulated second and at the end of the match. Restarting the comparison or leaving the simulator discards those snapshots.

The map shows both armies with fog lifted. Dots represent mobile units, squares show buildings, rings mark command units and headquarters, and gold marks unclaimed sites. Transported and garrisoned troops travel with their host marker. **Income** sums ore deliveries and oil payments. **Army value** sums the credit cost of each surviving armed mobile unit multiplied by its remaining health fraction. This includes passengers and excludes static defences, noncombatants and experience bonuses.

## Run a tournament

**Tournament** starts with three countries. It uses the two selections from setup and fills remaining slots from the US, Russia and Mexico. Switch to all seven countries for a full round robin. Every pair plays on both sides of the map. Three countries play six games per seed, seven play 42. Teams rotate across pairings so each country gets as many games as blue as it does as red in an odd-sized field. Use the same pilot on both sides to compare country bonuses.

Start with one seed. For 5, 25 or 100 seeds the simulator enables mirrored supply crates for the tournament. Both legs of each pairing use the same seed. The next round increases it by one. Each game runs to completion or 30 minutes. Large batches can take hours. Pause and resume without losing the current game. Changing the pilot, roster size or seed count starts over.

The table divides wins by all completed games, including draws and time limits. The right panel separates wins by starting location from wins by team. A small sample can identify a mismatch worth testing. Check a second map and different opponents before adjusting a country. **Export JSON** replaces `user://tournament.json` in Godot's user data folder with the settings, balance overrides, standings and completed games so far. It omits the game in progress.

**Balance** opens the profile editor. Choose a preset or edit values to compare costs, production times, health, damage, range and speed. Save tournament results before leaving the screen. The terminal defaults to the standard catalog and accepts an explicit preset or override file.

## Compare troops and shelters

Under **Troops**, choose one unit type and 1–12 units per side. Use the displayed credit totals to compare equal budgets. The default pits six infantry against an armoured vehicle, 900 credits each. Both sides advance on open ground. Eligible blue troops also try each shelter, with spare troops outside. The roadside inn seats four, the warehouse five and the town hall six.

The flat test field excludes bases and outside reinforcements. Each encounter repeats with starting positions reversed. Both sides can fire simultaneously. In JSON and CSV, the legacy `first` field identifies the team on the left. The results show survivors, duration and forced evacuation. The test stops after 90 simulated seconds. These controlled fights measure those specific groups, without support from the rest of a base.

In a siege trial, an attacker can hit the edge of a building while standing outside the defenders' range. After 45 seconds, if Wardens repair the building to full health between shots, the simulator orders the attacker to close the gap. This order only applies in the simulator.

**Mixed forces** compares six mobile formations. Blue can also choose an outpost, bunker or defence line. Each formation costs 1,800 credits under the standard rules. The screen reports actual prices under the active profile. Each pairing runs at starting distances of 12, 16 and 22 cells with both orientations. Counts show surviving mobile units and remaining defences. These fixtures use the same country for both armies, so country-specific bonuses from other nations are absent.

## Run the same tests from the terminal

From the project root, use Godot 4.7.2. These commands write JSON to standard output.

```sh
godot --headless --no-header --script tools/simulate.gd -- --mode=troops --left=infantry --left-count=6 --right=armour --right-count=1
godot --headless --no-header --script tools/simulate.gd -- --left=hold --right=tempo --map=2 --level=1 --trace=1
godot --headless --no-header --script tools/simulate.gd -- --mode=ability --disable=blue --blue=0 --red=3
godot --headless --no-header --script tools/simulate.gd -- --crates=1 --seed=42 --pairs=3
godot --headless --no-header --script tools/simulate.gd -- --mode=tournament --countries=0,3,6 --crates=1 --level=2 --seed=42
godot --headless --no-header --script tools/simulate.gd -- --mode=mixed --left=outpost --right=combined --seed=42 --pairs=100
godot --headless --no-header --script tools/simulate.gd -- --mode=troops --left=breaker --left-count=3 --right=armour --right-count=1 --balance=quick
```

Use `--scenario=/path/to/scenario.json` to load a JSON object with the same keys. A complete simulator report works too. For example, `--scenario=user://tournament.json` starts the entire exported schedule from the beginning with the saved balance values. Explicit arguments override the file, including `--balance`. For example, this compares equal spending with three infantry against two pathfinders.

```json
{"mode":"troops","left":"infantry","left-count":3,"right":"pathfinder","right-count":2}
```

| Option | Values |
| --- | --- |
| mode | skirmish, ability, tournament, troops or mixed |
| left, right | Blue and red pilots. Use stock, hold or tempo. For troops or mixed, choose the forces below. |
| balance | standard, quick, resilient, or a JSON override path such as `user://balance.override.json` |
| personality | Stock pilots use 0 Balanced, 1 Defensive, 2 Aggressive, 3 Industrial, 4 Air superiority, 5 Territorial or 6 Adaptive |
| countries | Tournament only. Comma-separated unique IDs. Defaults to all seven. |
| blue, red | Countries in order from 0 to 6. US, Germany, UK, Russia, China, North Korea, Mexico. |
| map | 0 Port Kestrel, 1 Copper Basin, 2 North Pass, 3 Twin Rivers, 4 Frostline |
| level | 0 Relaxed, 1 Standard, 2 Hard |
| funds, army, victory | Zero-based choice in each row of Match Rules |
| swap, crates, repack | 0 off, 1 on |
| disable | blue or red in ability mode |
| trace | Use 1 in skirmish or ability mode for a snapshot every simulated minute, in addition to the final result |
| seed, pairs | Run 1–100 pairs. For full matches, enable crates to run multiple seeds. Mixed tests vary spacing and formation instead. |

**Troops** accepts infantry, guard, pathfinder, scout, armour, breaker, carrier, ranger, sentinel, spotter, mammoth, outrider, warden or vaquero. Set `--left-count` and `--right-count` from 1 to 12.

**Mixed** accepts combined, mobile, escort, screen, column or reserve. Blue can also choose outpost, bunker or line. A single pair starts 16 cells apart. Batches use seeded spacing from 12 to 22 cells and shuffle the placement order within each rank. Each pair holds spacing and placement constant across both starts. The output records both values. Different seeds can produce the same formation.

Encounter winners are 0 for blue, 1 for red, 2 for draw and −1 for timeout. One second equals 20 ticks. For the full encounter matrix, use `godot --headless --no-header --script tests/encounters.gd > encounters.csv`. Use `godot --headless --no-header --script tests/tournament.gd` to check the tournament schedule, win accounting, replay data and mixed defence fixtures quickly.
