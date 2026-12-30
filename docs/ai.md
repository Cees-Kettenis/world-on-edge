# Skirmish opponents

Choose a personality for the opponent’s priorities and a difficulty for the pace. Balanced is the default. All seven use the normal production queues, costs, power requirements and country bonuses. They train their national unit and aim to build their national structure alongside their faction landmark.

| Personality | What to look for |
| --- | --- |
| Balanced | Starts with power and a refinery, then develops a mixed army. |
| Defensive | Builds two early defence posts and a second bunker. Tries to keep four ground units home. |
| Aggressive | Opens with a barracks before the refinery. Sends smaller groups at two thirds of the usual interval. |
| Industrial | Adds a second refinery before operations, aims for at least three miners and reserves more army slots for vehicles. |
| Air superiority | Starts an airfield as soon as the factory allows, seeks one extra jet and can fly in the opening wave. |
| Territorial | Uses up to two engineers at once, favours oil pumps and airports and seeks up to three garrisons. |
| Adaptive | Tracks visible aircraft, vehicles and infantry. Can prioritise two Sky Guards, additional breakers or armour accordingly. |

## How much time do I have?

| Difficulty | Earliest attack | Opening group limit | Normal interval | Planning interval |
| --- | --- | --- | --- | --- |
| Relaxed | 8:00 | 4 | 2:30 | 8 seconds |
| Standard | 5:30 | 8 | 1:55 | 4 seconds |
| Hard | 3:55 | 14 | 1:30 | 2 seconds |

The clock measures game time. Aircraft and scouts count toward the same opening limit. Defensive and Industrial add 20 seconds between attacks. Relaxed skips new combat unit orders during two out of every four planning cycles. Construction, economic recruitment and jobs already underway continue.

A defender can react to a visible intruder near its base immediately. Engineers and garrison troops can contest the home half of the map before the first attack. The opponent knows public sites and the opposing start location. It uses current sight for army counts and can return to previously spotted buildings. The normal endgame reveal applies when command is lost under Buildings or Elimination rules.

## Verification

Run `godot --headless --script tests/personalities.gd` for all 21 difficulty and personality combinations, visibility checks and a simulated Industrial versus Territorial opening. Run `godot --headless --script tests/balance.gd` for mirrored openings and simulator controls.

## Attack choices

The first attack keeps the published start time and varies its size within the difficulty cap. Later attacks can take a side route, split the army, send up to three vehicles after a spotted miner, dispatch up to five fighters against exposed infrastructure or send jets alone. Every third follow-up regroups for a direct attack. Raids, infrastructure attacks and solo sorties shorten the next interval by a third. All intervals vary by up to a sixth.

Scouts must see a miner or facility before the AI chooses it for a raid. National strikes require live vision. Each live skirmish gets a seed. Replays and the simulator reuse their seed for repeatable decisions.

When splitting a force, the commander sends two groups toward separate approaches if both are reachable. Each group shares a pace, forms ranks and queues its advance from the flank. During a raid the second vehicle can wait between a visible miner and its refinery to intercept a return trip.

After the opening wave, units with at most 28% health can withdraw within 12 seconds of a hit. Vehicles head for a friendly workshop and troops seek a hospital. Without a suitable facility they regroup near home. A threat to the base overrides withdrawal. Run `bash tools/test.sh large_battle operations` to check these orders and the combat simulation.

Under Buildings or Elimination rules, once the game reveals survivors after the loss of command, the attacker concentrates on factories, barracks, airfields and refineries before chasing scattered units. Follow-up assaults are at most 24 game seconds apart while there are forces available and no immediate threat at home.
